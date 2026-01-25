#!/usr/bin/env bash

#===============================================================================
# TUNNELS MODULE
# SSH Tunneling Logic (Temp & Persistent)
#===============================================================================

quick_connect() {
    print_header "CONEXIÓN SSH AL VPS"
    print_info "Conectando a ${VPS_USER}@${VPS_IP}:${VPS_PORT}..."
    
    local ssh_cmd
    ssh_cmd=$(build_ssh_cmd)
    
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        print_info "Usando llave: ${SSH_KEY_PATH}"
    fi
    
    if is_ssh_connected; then
        print_info "Reutilizando conexión existente..."
    fi
    print_separator
    
    $ssh_cmd "${VPS_USER}@${VPS_IP}"
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        print_error "La conexión SSH falló con código de salida: $exit_code"
        return 1
    fi
    
    print_success "Sesión SSH finalizada"
}

db_tunnel_menu() {
    print_header "TÚNELES SSH A BASE DE DATOS"
    
    echo -e "${BOLD}${WHITE}  Selecciona el tipo de base de datos:${NC}"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${GREEN}  1)${NC} 🐘 PostgreSQL (${PG_LOCAL_PORT} → ${PG_REMOTE_PORT})"
    echo -e "${GREEN}  2)${NC} 🐬 MySQL (${MYSQL_LOCAL_PORT} → ${MYSQL_REMOTE_PORT})"
    echo -e "${GREEN}  3)${NC} 🔄 Abrir ambos túneles"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} ↩️  Volver al menú principal"
    echo ""
    
    echo -e -n "${YELLOW}Selecciona una opción [0-3]: ${NC}"
    read -r db_choice
    
    case $db_choice in
        1) open_pg_tunnel ;;
        2) open_mysql_tunnel ;;
        3) 
            open_pg_tunnel
            open_mysql_tunnel
            ;;
        0) return 0 ;;
        *) print_error "Opción inválida" ;;
    esac
}

create_tunnel() {
    local db_name="$1"
    local local_port="$2"
    local remote_port="$3"
    local icon="$4"
    
    # Verificar si ya existe un túnel activo
    if pgrep -f "ssh.*-L ${local_port}:localhost:${remote_port}" > /dev/null; then
        print_warning "Ya existe un túnel ${db_name} activo en el puerto local ${local_port}"
        return 0
    fi
    
    print_info "Creando túnel SSH robusto para ${db_name}..."
    print_info "  Puerto local:  ${local_port}"
    print_info "  Puerto remoto: ${remote_port}"
    
    local ssh_cmd="ssh -f -N -L ${local_port}:localhost:${remote_port} -p $VPS_PORT"
    ssh_cmd="$ssh_cmd -o ControlMaster=auto -o ControlPath=$SSH_CONTROL_PATH -o ControlPersist=$SSH_CONTROL_PERSIST"
    ssh_cmd="$ssh_cmd -o ServerAliveInterval=$SSH_KEEPALIVE_INTERVAL"
    ssh_cmd="$ssh_cmd -o ServerAliveCountMax=$SSH_KEEPALIVE_COUNT"
    ssh_cmd="$ssh_cmd -o TCPKeepAlive=yes"
    ssh_cmd="$ssh_cmd -o ExitOnForwardFailure=yes"
    
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        ssh_cmd="$ssh_cmd -i $SSH_KEY_PATH"
    fi
    
    $ssh_cmd "${VPS_USER}@${VPS_IP}"
    
    if [[ $? -eq 0 ]]; then
        sleep 1
        if nc -z localhost "$local_port" 2>/dev/null; then
            print_success "${icon} Túnel ${db_name} creado exitosamente"
        else
            print_warning "Túnel creado pero no se pudo verificar la conexión"
        fi
    else
        print_error "Error al crear el túnel ${db_name}"
        return 1
    fi
}

open_pg_tunnel() {
    echo ""
    create_tunnel "PostgreSQL" "$PG_LOCAL_PORT" "$PG_REMOTE_PORT" "🐘"
}

open_mysql_tunnel() {
    echo ""
    create_tunnel "MySQL" "$MYSQL_LOCAL_PORT" "$MYSQL_REMOTE_PORT" "🐬"
}

# Persistent Tunnels Logic
PERSISTENT_TUNNEL_PID_DIR="/tmp/vps_tunnels_pids"
PERSISTENT_TUNNEL_CHECK_INTERVAL="10"

ensure_pid_dir() {
    mkdir -p "$PERSISTENT_TUNNEL_PID_DIR" 2>/dev/null
}

create_persistent_tunnel() {
    local db_name="$1"
    local local_port="$2"
    local remote_port="$3"
    local icon="$4"
    
    ensure_pid_dir
    local monitor_pid_file="${PERSISTENT_TUNNEL_PID_DIR}/${db_name}_monitor.pid"
    local tunnel_log_file="${PERSISTENT_TUNNEL_PID_DIR}/${db_name}_tunnel.log"
    
    if [[ -f "$monitor_pid_file" ]]; then
        local old_pid=$(cat "$monitor_pid_file")
        if ps -p "$old_pid" > /dev/null 2>&1; then
            print_warning "Túnel persistente ${db_name} ya activo."
            return 0
        fi
    fi
    
    print_info "Iniciando túnel PERSISTENTE para ${db_name}..."
    
    # Background Monitor Logic
    (
        while true; do
            if ! pgrep -f "ssh.*-L ${local_port}:localhost:${remote_port}" > /dev/null 2>&1; then
                echo "[$(date)] Túnel caído, reconectando..." >> "$tunnel_log_file"
                # SSH Cmd construction (same as build but inline for subshell)
                local ssh_cmd="ssh -f -N -L ${local_port}:localhost:${remote_port} -p $VPS_PORT -o StrictHostKeyChecking=no"
                if [[ -n "$SSH_KEY_PATH" ]]; then ssh_cmd="$ssh_cmd -i $SSH_KEY_PATH"; fi
                $ssh_cmd "${VPS_USER}@${VPS_IP}" >> "$tunnel_log_file" 2>&1
            fi
            sleep "$PERSISTENT_TUNNEL_CHECK_INTERVAL"
        done
    ) &
    
    local monitor_pid=$!
    echo "$monitor_pid" > "$monitor_pid_file"
    print_success "${icon} Monitor persistente iniciado (PID: $monitor_pid)"
    
    # Trigger initial connection
    create_tunnel "$db_name" "$local_port" "$remote_port" "$icon"
}

stop_persistent_tunnel() {
    local db_name="$1"
    local monitor_pid_file="${PERSISTENT_TUNNEL_PID_DIR}/${db_name}_monitor.pid"
    
    if [[ -f "$monitor_pid_file" ]]; then
        local pid=$(cat "$monitor_pid_file")
        kill "$pid" 2>/dev/null
        rm "$monitor_pid_file"
        print_success "Monitor ${db_name} detenido."
    fi
    
    # Kill actual tunnel
    local port=$([[ "$db_name" == "PostgreSQL" ]] && echo "$PG_LOCAL_PORT" || echo "$MYSQL_LOCAL_PORT")
    pkill -f "ssh.*-L ${port}:localhost:" 2>/dev/null
}

persistent_tunnel_menu() {
    print_header "🔄 TÚNELES PERSISTENTES"
    echo -e "${GREEN}  1)${NC} 🐘 PostgreSQL persistente"
    echo -e "${GREEN}  2)${NC} 🐬 MySQL persistente"
    echo -e "${GREEN}  3)${NC} 🛑 Detener PostgreSQL"
    echo -e "${GREEN}  4)${NC} 🛑 Detener MySQL"
    echo -e "${RED}  0)${NC} Volver"
    read -r ch
    case $ch in
        1) create_persistent_tunnel "PostgreSQL" "$PG_LOCAL_PORT" "$PG_REMOTE_PORT" "🐘" ;;
        2) create_persistent_tunnel "MySQL" "$MYSQL_LOCAL_PORT" "$MYSQL_REMOTE_PORT" "🐬" ;;
        3) stop_persistent_tunnel "PostgreSQL" ;;
        4) stop_persistent_tunnel "MySQL" ;;
        0) return ;;
    esac
}

check_tunnel_status() {
    local quiet_mode="${1:-false}"
    if [[ "$quiet_mode" != "true" ]]; then
        print_header "🔍 ESTADO DE TÚNELES SSH"
    fi
    
    # Check PG
    echo -e "${BOLD}${CYAN}═══ PostgreSQL ═══${NC}"
    if pgrep -f "ssh.*-L ${PG_LOCAL_PORT}:localhost:${PG_REMOTE_PORT}" >/dev/null; then
         echo -e "  Estado: ${GREEN}✅ ACTIVO${NC} (Port ${PG_LOCAL_PORT})"
    else
         echo -e "  Estado: ${RED}✖ INACTIVO${NC}"
    fi

    # Check MySQL
    echo -e "${BOLD}${CYAN}═══ MySQL ═══${NC}"
    if pgrep -f "ssh.*-L ${MYSQL_LOCAL_PORT}:localhost:${MYSQL_REMOTE_PORT}" >/dev/null; then
         echo -e "  Estado: ${GREEN}✅ ACTIVO${NC} (Port ${MYSQL_LOCAL_PORT})"
    else
         echo -e "  Estado: ${RED}✖ INACTIVO${NC}"
    fi
}

close_tunnels() {
    print_header "CERRAR TÚNELES SSH ACTIVOS"
    if pgrep -f "ssh.*-L.*:localhost:" >/dev/null; then
        pkill -f "ssh.*-L.*:localhost:"
        print_success "Todos los túneles han sido cerrados."
    else
        print_info "No hay túneles activos."
    fi
}
