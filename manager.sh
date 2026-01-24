#!/usr/bin/env bash
#===============================================================================
#
#          FILE: manager.sh
#
#         USAGE: ./manager.sh
#
#   DESCRIPTION: Script profesional CLI para gestión de conexión y 
#                administración de servidores VPS remotos.
#
#       OPTIONS: ---
#  REQUIREMENTS: ssh, ssh-keygen, ssh-copy-id, scp, nc (netcat)
#         NOTES: Requiere archivo .env con las configuraciones
#        AUTHOR: kocofox
#       VERSION: 1.0.1
#       CREATED: 2025-12-17
#===============================================================================

set -o pipefail

#===============================================================================
# CONFIGURACIÓN DE COLORES
#===============================================================================
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly MAGENTA='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly WHITE='\033[1;37m'
readonly BOLD='\033[1m'
readonly NC='\033[0m' # No Color

#===============================================================================
# VARIABLES GLOBALES
#===============================================================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SCRIPT_DIR}/.env"
SSH_KEY_PATH="${HOME}/.ssh/id_ed25519_vps"
GIT_KEY_PATH="${HOME}/.ssh/id_ed25519_git"

# SSH Multiplexing - reutilización de conexiones
SSH_CONTROL_PATH="/tmp/vps-manager-%r@%h:%p"
SSH_CONTROL_PERSIST="4h"  # Mantener conexión activa 4 horas

# Keep-alive settings para túneles robustos
SSH_KEEPALIVE_INTERVAL="60"  # Enviar ping cada 60 segundos
SSH_KEEPALIVE_COUNT="10"     # Permitir 10 fallos (10 minutos total)

# Auto-reconexión para túneles persistentes
PERSISTENT_TUNNEL_CHECK_INTERVAL="30"  # Verificar cada 30 segundos
PERSISTENT_TUNNEL_PID_DIR="/tmp/vps-manager-tunnels"

#===============================================================================
# FUNCIONES SSH MULTIPLEXING
#===============================================================================

# Construir comando SSH base con opciones de multiplexing
build_ssh_cmd() {
    local ssh_cmd="ssh -p $VPS_PORT"
    ssh_cmd="$ssh_cmd -o ControlMaster=auto"
    ssh_cmd="$ssh_cmd -o ControlPath=$SSH_CONTROL_PATH"
    ssh_cmd="$ssh_cmd -o ControlPersist=$SSH_CONTROL_PERSIST"
    
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        ssh_cmd="$ssh_cmd -i $SSH_KEY_PATH"
    fi
    
    echo "$ssh_cmd"
}

# Construir comando SCP base con opciones de multiplexing
build_scp_cmd() {
    local scp_cmd="scp -P $VPS_PORT"
    scp_cmd="$scp_cmd -o ControlMaster=auto"
    scp_cmd="$scp_cmd -o ControlPath=$SSH_CONTROL_PATH"
    scp_cmd="$scp_cmd -o ControlPersist=$SSH_CONTROL_PERSIST"
    
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        scp_cmd="$scp_cmd -i $SSH_KEY_PATH"
    fi
    
    echo "$scp_cmd"
}

# Verificar si hay conexión SSH activa
is_ssh_connected() {
    ssh -o ControlPath="$SSH_CONTROL_PATH" -O check "${VPS_USER}@${VPS_IP}" 2>/dev/null
    return $?
}

# Mostrar estado de conexión
show_connection_status() {
    if is_ssh_connected; then
        echo -e "${GREEN}●${NC} Conexión activa"
    else
        echo -e "${YELLOW}○${NC} Sin conexión"
    fi
}

# Cerrar conexión SSH multiplexada
close_ssh_connection() {
    if is_ssh_connected; then
        ssh -o ControlPath="$SSH_CONTROL_PATH" -O exit "${VPS_USER}@${VPS_IP}" 2>/dev/null
        print_success "Conexión SSH cerrada"
    fi
}

#===============================================================================
# FUNCIONES DE UTILIDAD
#===============================================================================

# Imprime mensaje de éxito
print_success() {
    echo -e "${GREEN}✔ $1${NC}"
}

# Imprime mensaje de error
print_error() {
    echo -e "${RED}✖ ERROR: $1${NC}" >&2
}

# Imprime mensaje de advertencia
print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

# Imprime mensaje informativo
print_info() {
    echo -e "${CYAN}ℹ $1${NC}"
}

# Imprime encabezado
print_header() {
    echo -e "\n${MAGENTA}══════════════════════════════════════════════════════════════${NC}"
    echo -e "${BOLD}${WHITE}  $1${NC}"
    echo -e "${MAGENTA}══════════════════════════════════════════════════════════════${NC}\n"
}

# Imprime separador
print_separator() {
    echo -e "${BLUE}──────────────────────────────────────────────────────────────${NC}"
}

#===============================================================================
# VALIDACIÓN DE CONFIGURACIÓN
#===============================================================================

# Valida que el archivo .env existe y tiene las variables requeridas
validate_env() {
    local required_vars=("VPS_IP" "VPS_USER" "VPS_PORT" "REMOTE_UPLOAD_PATH" "LOCAL_DOWNLOAD_PATH" "PG_REMOTE_PORT" "PG_LOCAL_PORT" "MYSQL_REMOTE_PORT" "MYSQL_LOCAL_PORT")
    local missing_vars=()

    # Verificar existencia del archivo .env
    if [[ ! -f "$ENV_FILE" ]]; then
        print_error "El archivo .env no existe en: $ENV_FILE"
        print_info "Crea un archivo .env basándote en .env.example"
        exit 1
    fi

    # Cargar variables del .env
    set -a
    # shellcheck source=/dev/null
    source "$ENV_FILE"
    set +a

    # Verificar cada variable requerida
    for var in "${required_vars[@]}"; do
        if [[ -z "${!var}" ]]; then
            missing_vars+=("$var")
        fi
    done

    # Reportar variables faltantes
    if [[ ${#missing_vars[@]} -gt 0 ]]; then
        print_error "Faltan las siguientes variables en el archivo .env:"
        for var in "${missing_vars[@]}"; do
            echo -e "  ${RED}•${NC} $var"
        done
        exit 1
    fi

    print_success "Configuración .env validada correctamente"
}

#===============================================================================
# FUNCIONES DEL MENÚ
#===============================================================================

# 1. Conexión rápida SSH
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

# 2. Menú de túneles de base de datos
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

# Función genérica para crear túnel (mejorado con keep-alive)
create_tunnel() {
    local db_name="$1"
    local local_port="$2"
    local remote_port="$3"
    local icon="$4"
    
    # Verificar si ya existe un túnel activo
    if pgrep -f "ssh.*-L ${local_port}:localhost:${remote_port}" > /dev/null; then
        print_warning "Ya existe un túnel ${db_name} activo en el puerto local ${local_port}"
        echo -e "\n¿Deseas cerrar el túnel existente y crear uno nuevo? (s/n): "
        read -r response
        if [[ "$response" =~ ^[Ss]$ ]]; then
            pkill -f "ssh.*-L ${local_port}:localhost:${remote_port}"
            print_success "Túnel anterior cerrado"
            sleep 1
        else
            return 0
        fi
    fi
    
    print_info "Creando túnel SSH robusto para ${db_name}..."
    print_info "  Puerto local:  ${local_port}"
    print_info "  Puerto remoto: ${remote_port}"
    print_info "  Keep-alive:    Activo (${SSH_KEEPALIVE_INTERVAL}s)"
    
    # Construir comando SSH con keep-alive robusto
    local ssh_cmd="ssh -f -N -L ${local_port}:localhost:${remote_port} -p $VPS_PORT"
    ssh_cmd="$ssh_cmd -o ControlMaster=auto -o ControlPath=$SSH_CONTROL_PATH -o ControlPersist=$SSH_CONTROL_PERSIST"
    # Keep-alive para mantener conexión viva
    ssh_cmd="$ssh_cmd -o ServerAliveInterval=$SSH_KEEPALIVE_INTERVAL"
    ssh_cmd="$ssh_cmd -o ServerAliveCountMax=$SSH_KEEPALIVE_COUNT"
    ssh_cmd="$ssh_cmd -o TCPKeepAlive=yes"
    ssh_cmd="$ssh_cmd -o ExitOnForwardFailure=yes"
    
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        ssh_cmd="$ssh_cmd -i $SSH_KEY_PATH"
    fi
    print_separator
    
    $ssh_cmd "${VPS_USER}@${VPS_IP}"
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        sleep 1
        if nc -z localhost "$local_port" 2>/dev/null; then
            print_success "${icon} Túnel ${db_name} creado exitosamente"
            print_info "Conecta tu cliente a: localhost:${local_port}"
            print_info "Duración estimada: ~${SSH_CONTROL_PERSIST} (o hasta que se cierre el script)"
        else
            print_warning "Túnel creado pero no se pudo verificar la conexión"
        fi
    else
        print_error "Error al crear el túnel ${db_name}"
        return 1
    fi
}

# Túnel PostgreSQL
open_pg_tunnel() {
    echo ""
    create_tunnel "PostgreSQL" "$PG_LOCAL_PORT" "$PG_REMOTE_PORT" "🐘"
}

# Túnel MySQL  
open_mysql_tunnel() {
    echo ""
    create_tunnel "MySQL" "$MYSQL_LOCAL_PORT" "$MYSQL_REMOTE_PORT" "🐬"
}

#===============================================================================
# TÚNELES PERSISTENTES (CON AUTO-RECONEXIÓN)
#===============================================================================

# Crear directorio para PIDs si no existe
ensure_pid_dir() {
    mkdir -p "$PERSISTENT_TUNNEL_PID_DIR" 2>/dev/null
}

# Función para crear túnel persistente con auto-reconexión
create_persistent_tunnel() {
    local db_name="$1"
    local local_port="$2"
    local remote_port="$3"
    local icon="$4"
    
    ensure_pid_dir
    
    local monitor_pid_file="${PERSISTENT_TUNNEL_PID_DIR}/${db_name}_monitor.pid"
    local tunnel_log_file="${PERSISTENT_TUNNEL_PID_DIR}/${db_name}_tunnel.log"
    
    # Verificar si ya hay un monitor activo
    if [[ -f "$monitor_pid_file" ]]; then
        local old_pid=$(cat "$monitor_pid_file")
        if ps -p "$old_pid" > /dev/null 2>&1; then
            print_warning "Ya existe un túnel persistente ${db_name} con monitor activo (PID: ${old_pid})"
            echo -e "\n¿Deseas detenerlo y crear uno nuevo? (s/n): "
            read -r response
            if [[ "$response" =~ ^[Ss]$ ]]; then
                stop_persistent_tunnel "$db_name"
                sleep 2
            else
                return 0
            fi
        fi
    fi
    
    print_info "Creando túnel PERSISTENTE para ${db_name}..."
    print_info "  Puerto local:  ${local_port}"
    print_info "  Puerto remoto: ${remote_port}"
    print_info "  Auto-reconexión: Cada ${PERSISTENT_TUNNEL_CHECK_INTERVAL}s"
    print_separator
    
    # Crear función de monitoreo en background
    (
        while true; do
            # Verificar si el túnel está activo
            if ! pgrep -f "ssh.*-L ${local_port}:localhost:${remote_port}" > /dev/null 2>&1; then
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] Túnel caído, reconectando..." >> "$tunnel_log_file"
                
                # Construir comando SSH
                local ssh_cmd="ssh -f -N -L ${local_port}:localhost:${remote_port} -p $VPS_PORT"
                ssh_cmd="$ssh_cmd -o ControlMaster=auto -o ControlPath=$SSH_CONTROL_PATH -o ControlPersist=$SSH_CONTROL_PERSIST"
                ssh_cmd="$ssh_cmd -o ServerAliveInterval=$SSH_KEEPALIVE_INTERVAL"
                ssh_cmd="$ssh_cmd -o ServerAliveCountMax=$SSH_KEEPALIVE_COUNT"
                ssh_cmd="$ssh_cmd -o TCPKeepAlive=yes"
                ssh_cmd="$ssh_cmd -o ExitOnForwardFailure=yes"
                
                if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
                    ssh_cmd="$ssh_cmd -i $SSH_KEY_PATH"
                fi
                
                # Intentar reconectar
                $ssh_cmd "${VPS_USER}@${VPS_IP}" 2>> "$tunnel_log_file"
                
                if [[ $? -eq 0 ]]; then
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Túnel reconectado exitosamente" >> "$tunnel_log_file"
                else
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Error al reconectar" >> "$tunnel_log_file"
                fi
            fi
            
            sleep "$PERSISTENT_TUNNEL_CHECK_INTERVAL"
        done
    ) &
    
    local monitor_pid=$!
    echo "$monitor_pid" > "$monitor_pid_file"
    
    # Crear el túnel inicial
    sleep 1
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
            print_success "${icon} Túnel persistente ${db_name} creado exitosamente"
            print_info "Monitor PID: ${monitor_pid}"
            print_info "Log: ${tunnel_log_file}"
            print_info "Este túnel se reconectará automáticamente si se cae"
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] Túnel persistente iniciado" > "$tunnel_log_file"
        else
            print_warning "Túnel creado pero no se pudo verificar la conexión"
        fi
    else
        print_error "Error al crear el túnel ${db_name}"
        kill "$monitor_pid" 2>/dev/null
        rm -f "$monitor_pid_file"
        return 1
    fi
}

# Detener túnel persistente
stop_persistent_tunnel() {
    local db_name="$1"
    local monitor_pid_file="${PERSISTENT_TUNNEL_PID_DIR}/${db_name}_monitor.pid"
    
    if [[ -f "$monitor_pid_file" ]]; then
        local monitor_pid=$(cat "$monitor_pid_file")
        if ps -p "$monitor_pid" > /dev/null 2>&1; then
            kill "$monitor_pid" 2>/dev/null
            print_success "Monitor del túnel ${db_name} detenido"
        fi
        rm -f "$monitor_pid_file"
    fi
    
    # Cerrar el túnel SSH también
    local local_port
    if [[ "$db_name" == "PostgreSQL" ]]; then
        local_port="$PG_LOCAL_PORT"
    else
        local_port="$MYSQL_LOCAL_PORT"
    fi
    
    pkill -f "ssh.*-L ${local_port}:localhost:" 2>/dev/null
    print_success "Túnel ${db_name} cerrado"
}

# Menú de túneles persistentes
persistent_tunnel_menu() {
    print_header "🔄 TÚNELES PERSISTENTES (AUTO-RECONEXIÓN)"
    
    echo -e "${BOLD}${WHITE}Los túneles persistentes se reconectan automáticamente${NC}"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${GREEN}  1)${NC} 🐘 PostgreSQL persistente"
    echo -e "${GREEN}  2)${NC} 🐬 MySQL persistente"
    echo -e "${GREEN}  3)${NC} 🔄 Ambos túneles persistentes"
    echo -e "${GREEN}  4)${NC} 🛑 Detener PostgreSQL persistente"
    echo -e "${GREEN}  5)${NC} 🛑 Detener MySQL persistente"
    echo -e "${GREEN}  6)${NC} 📋 Ver logs de reconexión"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} ↩️  Volver al menú principal"
    echo ""
    
    echo -e -n "${YELLOW}Selecciona una opción [0-6]: ${NC}"
    read -r persist_choice
    
    case $persist_choice in
        1) 
            echo ""
            create_persistent_tunnel "PostgreSQL" "$PG_LOCAL_PORT" "$PG_REMOTE_PORT" "🐘"
            ;;
        2) 
            echo ""
            create_persistent_tunnel "MySQL" "$MYSQL_LOCAL_PORT" "$MYSQL_REMOTE_PORT" "🐬"
            ;;
        3)
            echo ""
            create_persistent_tunnel "PostgreSQL" "$PG_LOCAL_PORT" "$PG_REMOTE_PORT" "🐘"
            echo ""
            create_persistent_tunnel "MySQL" "$MYSQL_LOCAL_PORT" "$MYSQL_REMOTE_PORT" "🐬"
            ;;
        4)
            echo ""
            stop_persistent_tunnel "PostgreSQL"
            ;;
        5)
            echo ""
            stop_persistent_tunnel "MySQL"
            ;;
        6)
            print_header "📋 LOGS DE RECONEXIÓN"
            echo -e "\n${BOLD}${CYAN}═══ PostgreSQL ═══${NC}"
            if [[ -f "${PERSISTENT_TUNNEL_PID_DIR}/PostgreSQL_tunnel.log" ]]; then
                tail -20 "${PERSISTENT_TUNNEL_PID_DIR}/PostgreSQL_tunnel.log"
            else
                echo "No hay logs disponibles"
            fi
            echo -e "\n${BOLD}${CYAN}═══ MySQL ═══${NC}"
            if [[ -f "${PERSISTENT_TUNNEL_PID_DIR}/MySQL_tunnel.log" ]]; then
                tail -20 "${PERSISTENT_TUNNEL_PID_DIR}/MySQL_tunnel.log"
            else
                echo "No hay logs disponibles"
            fi
            ;;
        0) return 0 ;;
        *) print_error "Opción inválida" ;;
    esac
}

# 3. Gestión de llaves SSH para VPS
manage_vps_ssh_keys() {
    print_header "GESTIÓN DE LLAVES SSH (VPS)"
    
    # Verificar si ya existe la llave
    if [[ -f "$SSH_KEY_PATH" ]]; then
        print_info "Ya existe una llave SSH en: ${SSH_KEY_PATH}"
        echo -e "\n¿Deseas generar una nueva llave? (s/n): "
        read -r response
        if [[ ! "$response" =~ ^[Ss]$ ]]; then
            echo -e "\n¿Deseas copiar la llave existente al VPS? (s/n): "
            read -r copy_response
            if [[ "$copy_response" =~ ^[Ss]$ ]]; then
                copy_key_to_vps
            fi
            return 0
        fi
        
        # Hacer backup de la llave existente
        local backup_path="${SSH_KEY_PATH}.backup.$(date +%Y%m%d%H%M%S)"
        mv "$SSH_KEY_PATH" "$backup_path"
        mv "${SSH_KEY_PATH}.pub" "${backup_path}.pub" 2>/dev/null
        print_info "Backup creado en: ${backup_path}"
    fi
    
    # Generar nueva llave
    print_info "Generando nueva llave Ed25519..."
    echo -e "\nIngresa un comentario para la llave (ej: mi-laptop-vps):"
    read -r key_comment
    
    ssh-keygen -t ed25519 -f "$SSH_KEY_PATH" -C "${key_comment:-vps-key}" -N ""
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Llave generada exitosamente"
        print_info "Llave privada: ${SSH_KEY_PATH}"
        print_info "Llave pública: ${SSH_KEY_PATH}.pub"
        
        echo -e "\n¿Deseas copiar la llave al VPS ahora? (s/n): "
        read -r copy_response
        if [[ "$copy_response" =~ ^[Ss]$ ]]; then
            copy_key_to_vps
        fi
    else
        print_error "Error al generar la llave SSH"
        return 1
    fi
}

# Función auxiliar para copiar llave al VPS
copy_key_to_vps() {
    print_info "Copiando llave pública al VPS..."
    print_warning "Se te pedirá la contraseña del VPS"
    print_separator
    
    ssh-copy-id -i "${SSH_KEY_PATH}.pub" -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}"
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Llave copiada exitosamente"
        print_info "Ahora puedes conectarte sin contraseña usando:"
        echo -e "  ${WHITE}ssh -i ${SSH_KEY_PATH} -p ${VPS_PORT} ${VPS_USER}@${VPS_IP}${NC}"
    else
        print_error "Error al copiar la llave al VPS"
        return 1
    fi
}

# 4. Gestión de llaves Git
manage_git_keys() {
    print_header "GESTIÓN DE LLAVES GIT (GitHub/GitLab)"
    
    # Verificar si ya existe la llave
    if [[ -f "$GIT_KEY_PATH" ]]; then
        print_info "Ya existe una llave Git en: ${GIT_KEY_PATH}"
        echo -e "\n¿Deseas ver la llave pública existente? (s/n): "
        read -r show_response
        if [[ "$show_response" =~ ^[Ss]$ ]]; then
            print_separator
            echo -e "\n${GREEN}CLAVE PÚBLICA (copia esto en GitHub/GitLab):${NC}\n"
            cat "${GIT_KEY_PATH}.pub"
            echo ""
            print_separator
            return 0
        fi
        
        echo -e "\n¿Deseas generar una nueva llave? (s/n): "
        read -r response
        if [[ ! "$response" =~ ^[Ss]$ ]]; then
            return 0
        fi
        
        # Hacer backup
        local backup_path="${GIT_KEY_PATH}.backup.$(date +%Y%m%d%H%M%S)"
        mv "$GIT_KEY_PATH" "$backup_path"
        mv "${GIT_KEY_PATH}.pub" "${backup_path}.pub" 2>/dev/null
        print_info "Backup creado en: ${backup_path}"
    fi
    
    # Generar nueva llave
    print_info "Generando nueva llave Ed25519 para Git..."
    echo -e "\nIngresa tu email (para el comentario de la llave):"
    read -r git_email
    
    ssh-keygen -t ed25519 -f "$GIT_KEY_PATH" -C "${git_email:-git-key}" -N ""
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Llave generada exitosamente"
        
        # Agregar al ssh-agent
        eval "$(ssh-agent -s)" > /dev/null 2>&1
        ssh-add "$GIT_KEY_PATH" > /dev/null 2>&1
        
        print_separator
        echo -e "\n${GREEN}CLAVE PÚBLICA (copia esto en GitHub/GitLab):${NC}\n"
        cat "${GIT_KEY_PATH}.pub"
        echo ""
        print_separator
        
        print_info "Agrega esta configuración a tu ~/.ssh/config:"
        echo -e "
${WHITE}Host github.com
    HostName github.com
    User git
    IdentityFile ${GIT_KEY_PATH}

Host gitlab.com
    HostName gitlab.com
    User git
    IdentityFile ${GIT_KEY_PATH}${NC}
"
    else
        print_error "Error al generar la llave Git"
        return 1
    fi
}

# 5. Subir archivo al servidor
upload_file() {
    print_header "SUBIR ARCHIVO AL SERVIDOR"
    
    echo -e "Ingresa la ruta completa del archivo local a subir:"
    read -r local_file
    
    # Expandir ~ si se usa
    local_file="${local_file/#\~/$HOME}"
    
    if [[ ! -f "$local_file" ]]; then
        print_error "El archivo no existe: ${local_file}"
        return 1
    fi
    
    local filename
    filename=$(basename "$local_file")
    local remote_path="${REMOTE_UPLOAD_PATH}/${filename}"
    
    print_info "Archivo local: ${local_file}"
    print_info "Destino remoto: ${remote_path}"
    echo -e "\n¿Deseas continuar? (s/n): "
    read -r confirm
    
    if [[ ! "$confirm" =~ ^[Ss]$ ]]; then
        print_warning "Operación cancelada"
        return 0
    fi
    
    print_separator
    print_info "Subiendo archivo..."
    
    local scp_cmd
    scp_cmd=$(build_scp_cmd)
    
    $scp_cmd "$local_file" "${VPS_USER}@${VPS_IP}:${remote_path}"
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Archivo subido exitosamente a: ${remote_path}"
    else
        print_error "Error al subir el archivo (código: ${exit_code})"
        return 1
    fi
}

# 6. Descargar archivo del servidor
download_file() {
    print_header "DESCARGAR ARCHIVO DEL SERVIDOR"
    
    echo -e "Ingresa la ruta completa del archivo remoto a descargar:"
    read -r remote_file
    
    if [[ -z "$remote_file" ]]; then
        print_error "Debes especificar una ruta de archivo"
        return 1
    fi
    
    local filename
    filename=$(basename "$remote_file")
    local local_path="${LOCAL_DOWNLOAD_PATH}/${filename}"
    
    # Expandir ~ si se usa
    local_path="${local_path/#\~/$HOME}"
    
    # Crear directorio local si no existe
    mkdir -p "$(dirname "$local_path")"
    
    print_info "Archivo remoto: ${remote_file}"
    print_info "Destino local: ${local_path}"
    echo -e "\n¿Deseas continuar? (s/n): "
    read -r confirm
    
    if [[ ! "$confirm" =~ ^[Ss]$ ]]; then
        print_warning "Operación cancelada"
        return 0
    fi
    
    print_separator
    print_info "Descargando archivo..."
    
    local scp_cmd
    scp_cmd=$(build_scp_cmd)
    
    $scp_cmd "${VPS_USER}@${VPS_IP}:${remote_file}" "$local_path"
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Archivo descargado exitosamente a: ${local_path}"
    else
        print_error "Error al descargar el archivo (código: ${exit_code})"
        return 1
    fi
}

# 7. Estado del servidor
server_status() {
    print_header "ESTADO DEL SERVIDOR"
    print_info "Obteniendo información del servidor..."
    
    local ssh_cmd
    ssh_cmd=$(build_ssh_cmd)
    
    if is_ssh_connected; then
        print_info "Reutilizando conexión existente..."
    fi
    print_separator
    
    echo -e "\n${BOLD}${CYAN}═══ USO DE DISCO ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "df -h"
    
    echo -e "\n${BOLD}${CYAN}═══ USO DE MEMORIA ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "free -m"
    
    echo -e "\n${BOLD}${CYAN}═══ CARGA DEL SISTEMA ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "uptime"
    
    local exit_code=$?
    
    print_separator
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Información obtenida correctamente"
    else
        print_error "Error al obtener información del servidor"
        return 1
    fi
}

# 8. Cerrar túneles activos
close_tunnels() {
    print_header "CERRAR TÚNELES SSH ACTIVOS"
    
    local tunnels
    tunnels=$(pgrep -f "ssh.*-L.*:localhost:" 2>/dev/null)
    
    if [[ -z "$tunnels" ]]; then
        print_info "No hay túneles SSH activos"
        return 0
    fi
    
    print_info "Túneles SSH activos encontrados:"
    ps aux | grep "ssh.*-L" | grep -v grep
    
    echo -e "\n¿Deseas cerrar todos los túneles? (s/n): "
    read -r confirm
    
    if [[ "$confirm" =~ ^[Ss]$ ]]; then
        pkill -f "ssh.*-L.*:localhost:"
        print_success "Todos los túneles han sido cerrados"
    else
        print_warning "Operación cancelada"
    fi
}

# 12. Verificar estado de túneles
check_tunnel_status() {
    local quiet_mode="${1:-false}"
    
    if [[ "$quiet_mode" != "true" ]]; then
        print_header "🔍 ESTADO DE TÚNELES SSH"
    fi
    
    local pg_tunnel_active=false
    local mysql_tunnel_active=false
    local pg_pid=""
    local mysql_pid=""
    local pg_uptime=""
    local mysql_uptime=""
    
    # Verificar túnel PostgreSQL
    if pgrep -f "ssh.*-L ${PG_LOCAL_PORT}:localhost:${PG_REMOTE_PORT}" > /dev/null 2>&1; then
        pg_tunnel_active=true
        pg_pid=$(pgrep -f "ssh.*-L ${PG_LOCAL_PORT}:localhost:${PG_REMOTE_PORT}")
        # Obtener tiempo de actividad del proceso
        pg_uptime=$(ps -p "$pg_pid" -o etime= 2>/dev/null | xargs)
    fi
    
    # Verificar túnel MySQL
    if pgrep -f "ssh.*-L ${MYSQL_LOCAL_PORT}:localhost:${MYSQL_REMOTE_PORT}" > /dev/null 2>&1; then
        mysql_tunnel_active=true
        mysql_pid=$(pgrep -f "ssh.*-L ${MYSQL_LOCAL_PORT}:localhost:${MYSQL_REMOTE_PORT}")
        mysql_uptime=$(ps -p "$mysql_pid" -o etime= 2>/dev/null | xargs)
    fi
    
    # Mostrar estado PostgreSQL
    echo -e "${BOLD}${CYAN}═══ PostgreSQL ═══${NC}"
    if $pg_tunnel_active; then
        echo -e "  Estado:         ${GREEN}✅ ACTIVO${NC}"
        echo -e "  Puerto local:   ${WHITE}${PG_LOCAL_PORT}${NC}"
        echo -e "  Puerto remoto:  ${WHITE}${PG_REMOTE_PORT}${NC}"
        echo -e "  PID:            ${WHITE}${pg_pid}${NC}"
        echo -e "  Tiempo activo:  ${WHITE}${pg_uptime}${NC}"
        
        # Verificar si el puerto está realmente escuchando
        if nc -z localhost "$PG_LOCAL_PORT" 2>/dev/null; then
            echo -e "  Conexión:       ${GREEN}✔ Puerto escuchando${NC}"
        else
            echo -e "  Conexión:       ${YELLOW}⚠ Proceso activo pero puerto no responde${NC}"
        fi
    else
        echo -e "  Estado:         ${RED}❌ INACTIVO${NC}"
        echo -e "  Puerto local:   ${WHITE}${PG_LOCAL_PORT}${NC}"
    fi
    
    echo ""
    
    # Mostrar estado MySQL
    echo -e "${BOLD}${CYAN}═══ MySQL ═══${NC}"
    if $mysql_tunnel_active; then
        echo -e "  Estado:         ${GREEN}✅ ACTIVO${NC}"
        echo -e "  Puerto local:   ${WHITE}${MYSQL_LOCAL_PORT}${NC}"
        echo -e "  Puerto remoto:  ${WHITE}${MYSQL_REMOTE_PORT}${NC}"
        echo -e "  PID:            ${WHITE}${mysql_pid}${NC}"
        echo -e "  Tiempo activo:  ${WHITE}${mysql_uptime}${NC}"
        
        if nc -z localhost "$MYSQL_LOCAL_PORT" 2>/dev/null; then
            echo -e "  Conexión:       ${GREEN}✔ Puerto escuchando${NC}"
        else
            echo -e "  Conexión:       ${YELLOW}⚠ Proceso activo pero puerto no responde${NC}"
        fi
    else
        echo -e "  Estado:         ${RED}❌ INACTIVO${NC}"
        echo -e "  Puerto local:   ${WHITE}${MYSQL_LOCAL_PORT}${NC}"
    fi
    
    if [[ "$quiet_mode" != "true" ]]; then
        print_separator
        
        # Resumen
        if $pg_tunnel_active || $mysql_tunnel_active; then
            local active_count=0
            $pg_tunnel_active && ((active_count++))
            $mysql_tunnel_active && ((active_count++))
            echo -e "\n${GREEN}${BOLD}✔ ${active_count} túnel(es) activo(s)${NC}"
        else
            echo -e "\n${YELLOW}ℹ No hay túneles activos${NC}"
            echo -e "${WHITE}Usa la opción 2 del menú para abrir un túnel${NC}"
        fi
    fi
}

# 11. Backup de Base de Datos
db_backup_menu() {
    print_header "💾 BACKUP DE BASE DE DATOS"
    
    echo -e "${BOLD}${WHITE}Selecciona el tipo de base de datos:${NC}\n"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${GREEN}  1)${NC} 🐘 Backup PostgreSQL"
    echo -e "${GREEN}  2)${NC} 🐬 Backup MySQL"
    echo -e "${GREEN}  3)${NC} 📋 Ver últimos backups"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} ↩️  Volver"
    echo ""
    
    echo -e -n "${YELLOW}Selecciona [0-3]: ${NC}"
    read -r backup_choice
    
    case $backup_choice in
        1) backup_postgresql ;;
        2) backup_mysql ;;
        3) list_backups ;;
        0) return 0 ;;
        *) print_error "Opción inválida" ;;
    esac
}

# Backup PostgreSQL
backup_postgresql() {
    print_header "🐘 BACKUP POSTGRESQL"
    
    # Verificar configuración
    if [[ -z "$PG_DATABASE" || "$PG_DATABASE" == "nombre_base_datos" || "$PG_DATABASE" == "mydb" ]]; then
        echo -e "Nombre de la base de datos PostgreSQL [${PG_DATABASE}]: "
        read -r input_db
        PG_DATABASE="${input_db:-$PG_DATABASE}"
    fi
    
    if [[ -z "$PG_USER" ]]; then
        echo -e "Usuario PostgreSQL [postgres]: "
        read -r input_user
        PG_USER="${input_user:-postgres}"
    fi
    
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_filename="pg_${PG_DATABASE}_${timestamp}.sql.gz"
    local remote_backup="${BACKUP_REMOTE_PATH:-/tmp}/${backup_filename}"
    local local_backup_dir="${BACKUP_LOCAL_PATH:-$HOME/backups/vps}"
    local local_backup="${local_backup_dir}/${backup_filename}"
    
    # Crear directorio local si no existe
    mkdir -p "$local_backup_dir"
    
    print_info "Base de datos: ${PG_DATABASE}"
    print_info "Usuario: ${PG_USER}"
    print_info "Archivo: ${backup_filename}"
    print_separator
    
    echo -e "\n¿Iniciar backup? (s/n): "
    read -r confirm
    
    if [[ ! "$confirm" =~ ^[Ss]$ ]]; then
        print_warning "Operación cancelada"
        return 0
    fi
    
    local ssh_cmd
    ssh_cmd=$(build_ssh_cmd)
    
    print_info "Ejecutando pg_dump en el servidor..."
    
    # Ejecutar backup remoto
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "pg_dump -U ${PG_USER} ${PG_DATABASE} | gzip > ${remote_backup}"; then
        print_success "Backup creado en el servidor"
        
        # Obtener tamaño del backup
        local size
        size=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -lh ${remote_backup} | awk '{print \$5}'")
        print_info "Tamaño del backup: ${size}"
        
        # Descargar backup
        print_info "Descargando backup..."
        local scp_cmd
        scp_cmd=$(build_scp_cmd)
        
        if $scp_cmd "${VPS_USER}@${VPS_IP}:${remote_backup}" "$local_backup"; then
            print_success "Backup descargado: ${local_backup}"
            
            # Limpiar archivo remoto
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "rm -f ${remote_backup}"
            print_info "Archivo temporal del servidor eliminado"
        else
            print_error "Error al descargar el backup"
            return 1
        fi
    else
        print_error "Error al crear el backup en el servidor"
        print_warning "Verifica las credenciales y que pg_dump esté disponible"
        return 1
    fi
    
    print_separator
    print_success "¡Backup PostgreSQL completado!"
    echo -e "Archivo: ${GREEN}${local_backup}${NC}"
}

# Backup MySQL
backup_mysql() {
    print_header "🐬 BACKUP MYSQL"
    
    # Verificar configuración
    if [[ -z "$MYSQL_DATABASE" || "$MYSQL_DATABASE" == "nombre_base_datos" || "$MYSQL_DATABASE" == "mydb" ]]; then
        echo -e "Nombre de la base de datos MySQL [${MYSQL_DATABASE}]: "
        read -r input_db
        MYSQL_DATABASE="${input_db:-$MYSQL_DATABASE}"
    fi
    
    if [[ -z "$MYSQL_USER" ]]; then
        echo -e "Usuario MySQL [root]: "
        read -r input_user
        MYSQL_USER="${input_user:-root}"
    fi
    
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_filename="mysql_${MYSQL_DATABASE}_${timestamp}.sql.gz"
    local remote_backup="${BACKUP_REMOTE_PATH:-/tmp}/${backup_filename}"
    local local_backup_dir="${BACKUP_LOCAL_PATH:-$HOME/backups/vps}"
    local local_backup="${local_backup_dir}/${backup_filename}"
    
    # Crear directorio local si no existe
    mkdir -p "$local_backup_dir"
    
    print_info "Base de datos: ${MYSQL_DATABASE}"
    print_info "Usuario: ${MYSQL_USER}"
    print_info "Archivo: ${backup_filename}"
    print_separator
    
    echo -e "\n¿Iniciar backup? (s/n): "
    read -r confirm
    
    if [[ ! "$confirm" =~ ^[Ss]$ ]]; then
        print_warning "Operación cancelada"
        return 0
    fi
    
    local ssh_cmd
    ssh_cmd=$(build_ssh_cmd)
    
    print_info "Ejecutando mysqldump en el servidor..."
    
    # Ejecutar backup remoto (usa .my.cnf para password o pedirá interactivamente)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "mysqldump -u ${MYSQL_USER} ${MYSQL_DATABASE} | gzip > ${remote_backup}"; then
        print_success "Backup creado en el servidor"
        
        # Obtener tamaño del backup
        local size
        size=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -lh ${remote_backup} | awk '{print \$5}'")
        print_info "Tamaño del backup: ${size}"
        
        # Descargar backup
        print_info "Descargando backup..."
        local scp_cmd
        scp_cmd=$(build_scp_cmd)
        
        if $scp_cmd "${VPS_USER}@${VPS_IP}:${remote_backup}" "$local_backup"; then
            print_success "Backup descargado: ${local_backup}"
            
            # Limpiar archivo remoto
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "rm -f ${remote_backup}"
            print_info "Archivo temporal del servidor eliminado"
        else
            print_error "Error al descargar el backup"
            return 1
        fi
    else
        print_error "Error al crear el backup en el servidor"
        print_warning "Verifica las credenciales y que mysqldump esté disponible"
        return 1
    fi
    
    print_separator
    print_success "¡Backup MySQL completado!"
    echo -e "Archivo: ${GREEN}${local_backup}${NC}"
}

# Listar backups locales
list_backups() {
    print_header "📋 BACKUPS LOCALES"
    
    local backup_dir="${BACKUP_LOCAL_PATH:-$HOME/backups/vps}"
    
    if [[ ! -d "$backup_dir" ]]; then
        print_warning "No existe el directorio de backups: ${backup_dir}"
        return 0
    fi
    
    print_info "Directorio: ${backup_dir}\n"
    
    echo -e "${BOLD}${CYAN}═══ PostgreSQL ═══${NC}"
    ls -lh "$backup_dir"/pg_*.sql.gz 2>/dev/null | tail -10 || echo "  No hay backups de PostgreSQL"
    
    echo -e "\n${BOLD}${CYAN}═══ MySQL ═══${NC}"
    ls -lh "$backup_dir"/mysql_*.sql.gz 2>/dev/null | tail -10 || echo "  No hay backups de MySQL"
    
    # Mostrar espacio total
    echo ""
    print_separator
    local total_size
    total_size=$(du -sh "$backup_dir" 2>/dev/null | cut -f1)
    print_info "Espacio total usado: ${total_size:-0}"
}

# 10. Auditoría de Seguridad
security_audit() {
    print_header "🛡️  AUDITORÍA DE SEGURIDAD DEL VPS"
    
    echo -e "${BOLD}${WHITE}Este análisis buscará signos de compromiso en el servidor${NC}\n"
    
    local ssh_cmd
    ssh_cmd=$(build_ssh_cmd)
    
    if is_ssh_connected; then
        print_info "Reutilizando conexión existente..."
    fi
    
    echo -e "${BOLD}${WHITE}¿Qué análisis deseas ejecutar?${NC}"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${GREEN}  1)${NC} 🔍 Análisis rápido (recomendado)"
    echo -e "${GREEN}  2)${NC} 🔬 Análisis completo (más lento)"
    echo -e "${GREEN}  3)${NC} 👤 Solo verificar usuarios y SSH"
    echo -e "${GREEN}  4)${NC} 🌐 Solo verificar conexiones de red"
    echo -e "${GREEN}  5)${NC} 📁 Solo buscar archivos sospechosos"
    echo -e "${GREEN}  6)${NC} ⏰ Solo verificar crontabs"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} ↩️  Volver"
    echo ""
    
    echo -e -n "${YELLOW}Selecciona [0-6]: ${NC}"
    read -r audit_choice
    
    case $audit_choice in
        1) run_quick_audit "$ssh_cmd" ;;
        2) run_full_audit "$ssh_cmd" ;;
        3) check_users_ssh "$ssh_cmd" ;;
        4) check_network "$ssh_cmd" ;;
        5) check_suspicious_files "$ssh_cmd" ;;
        6) check_crontabs "$ssh_cmd" ;;
        0) return 0 ;;
        *) print_error "Opción inválida" ;;
    esac
}

# Análisis rápido
run_quick_audit() {
    local ssh_cmd="$1"
    print_header "🔍 ANÁLISIS RÁPIDO DE SEGURIDAD"
    
    local issues_found=0
    
    # 1. Procesos sospechosos
    echo -e "\n${BOLD}${CYAN}═══ PROCESOS SOSPECHOSOS ═══${NC}\n"
    local suspicious_procs
    suspicious_procs=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "ps aux | grep -iE 'xmrig|minerd|kdevtmpfsi|kinsing|.hide|cryptonight|stratum|pool\.' | grep -v grep" 2>/dev/null)
    
    if [[ -n "$suspicious_procs" ]]; then
        echo -e "${RED}⚠️  ALERTA: Procesos sospechosos detectados:${NC}"
        echo "$suspicious_procs"
        ((issues_found++))
    else
        echo -e "${GREEN}✔ No se detectaron procesos de minería/malware conocidos${NC}"
    fi
    
    # 2. Usuarios con UID 0
    echo -e "\n${BOLD}${CYAN}═══ USUARIOS CON PRIVILEGIOS ROOT ═══${NC}\n"
    local root_users
    root_users=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "awk -F: '\$3==0 {print \$1}' /etc/passwd" 2>/dev/null)
    
    if [[ "$root_users" != "root" ]]; then
        echo -e "${RED}⚠️  ALERTA: Usuarios adicionales con UID 0:${NC}"
        echo "$root_users"
        ((issues_found++))
    else
        echo -e "${GREEN}✔ Solo 'root' tiene UID 0${NC}"
    fi
    
    # 3. Intentos de login fallidos recientes
    echo -e "\n${BOLD}${CYAN}═══ INTENTOS DE LOGIN FALLIDOS (últimos 10) ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep 'Failed password' /var/log/auth.log 2>/dev/null | tail -10 || grep 'Failed password' /var/log/secure 2>/dev/null | tail -10 || echo 'No se pudo acceder a logs de auth'"
    
    # 4. Últimos logins
    echo -e "\n${BOLD}${CYAN}═══ ÚLTIMOS LOGINS ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "last -10 2>/dev/null || echo 'No disponible'"
    
    # 5. Puertos escuchando
    echo -e "\n${BOLD}${CYAN}═══ PUERTOS EN ESCUCHA ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ss -tlnp 2>/dev/null || netstat -tlnp 2>/dev/null"
    
    # Resumen
    print_separator
    if [[ $issues_found -gt 0 ]]; then
        echo -e "\n${RED}${BOLD}⚠️  SE ENCONTRARON $issues_found POSIBLES PROBLEMAS${NC}"
        echo -e "${YELLOW}Ejecuta un análisis completo para más detalles${NC}"
    else
        echo -e "\n${GREEN}${BOLD}✔ ANÁLISIS RÁPIDO COMPLETADO - Sin problemas evidentes${NC}"
    fi
}

# Análisis completo
run_full_audit() {
    local ssh_cmd="$1"
    print_header "🔬 ANÁLISIS COMPLETO DE SEGURIDAD"
    print_warning "Este análisis puede tomar varios minutos..."
    print_separator
    
    local issues_found=0
    
    # 1. Todos los checks del análisis rápido
    run_quick_audit "$ssh_cmd"
    
    # 2. Archivos SUID/SGID sospechosos
    echo -e "\n${BOLD}${CYAN}═══ ARCHIVOS SUID/SGID INUSUALES ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "find /usr -perm -4000 -type f 2>/dev/null | head -20"
    
    # 3. Archivos modificados recientemente en /etc
    echo -e "\n${BOLD}${CYAN}═══ ARCHIVOS MODIFICADOS EN /etc (últimas 24h) ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "find /etc -mtime -1 -type f 2>/dev/null | head -20"
    
    # 4. Verificar rootkits si está disponible
    echo -e "\n${BOLD}${CYAN}═══ VERIFICACIÓN DE ROOTKITS ═══${NC}\n"
    local rkhunter_check
    rkhunter_check=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "which rkhunter 2>/dev/null")
    
    if [[ -n "$rkhunter_check" ]]; then
        echo -e "${GREEN}rkhunter disponible. Ejecutando verificación...${NC}"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "rkhunter --check --skip-keypress --report-warnings-only 2>/dev/null | head -30"
    else
        local chkrootkit_check
        chkrootkit_check=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "which chkrootkit 2>/dev/null")
        if [[ -n "$chkrootkit_check" ]]; then
            echo -e "${GREEN}chkrootkit disponible. Ejecutando verificación...${NC}"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "chkrootkit 2>/dev/null | grep -i 'infected\|warning' | head -20"
        else
            echo -e "${YELLOW}⚠️  No hay herramientas de detección de rootkits instaladas${NC}"
            echo -e "Instala con: ${WHITE}apt install rkhunter chkrootkit${NC}"
        fi
    fi
    
    # 5. Conexiones establecidas a IPs externas
    echo -e "\n${BOLD}${CYAN}═══ CONEXIONES SALIENTES ACTIVAS ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ss -tnp state established '( dport != :22 and dport != :80 and dport != :443 )' 2>/dev/null | head -15"
    
    # 6. Procesos consumiendo más CPU
    echo -e "\n${BOLD}${CYAN}═══ TOP 10 PROCESOS POR CPU ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ps aux --sort=-%cpu | head -11"
    
    print_separator
    echo -e "\n${GREEN}${BOLD}✔ ANÁLISIS COMPLETO FINALIZADO${NC}"
}

# Verificar usuarios y SSH
check_users_ssh() {
    local ssh_cmd="$1"
    print_header "👤 VERIFICACIÓN DE USUARIOS Y SSH"
    
    echo -e "\n${BOLD}${CYAN}═══ USUARIOS DEL SISTEMA ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "cat /etc/passwd | grep -E ':/bin/(ba)?sh' | cut -d: -f1,3,6"
    
    echo -e "\n${BOLD}${CYAN}═══ LLAVES SSH AUTORIZADAS (root) ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "cat /root/.ssh/authorized_keys 2>/dev/null || echo 'No hay llaves o no hay acceso'"
    
    echo -e "\n${BOLD}${CYAN}═══ USUARIOS CON SUDO SIN PASSWORD ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -r 'NOPASSWD' /etc/sudoers /etc/sudoers.d/ 2>/dev/null || echo 'Ninguno encontrado'"
    
    echo -e "\n${BOLD}${CYAN}═══ LOGINS ACTIVOS ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "who"
    
    print_separator
    echo -e "\n${GREEN}✔ Verificación de usuarios completada${NC}"
}

# Verificar red
check_network() {
    local ssh_cmd="$1"
    print_header "🌐 VERIFICACIÓN DE RED"
    
    echo -e "\n${BOLD}${CYAN}═══ PUERTOS EN ESCUCHA ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ss -tlnp 2>/dev/null || netstat -tlnp 2>/dev/null"
    
    echo -e "\n${BOLD}${CYAN}═══ CONEXIONES ESTABLECIDAS ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ss -tnp state established 2>/dev/null | head -20"
    
    echo -e "\n${BOLD}${CYAN}═══ INTERFACES DE RED ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ip addr 2>/dev/null || ifconfig"
    
    echo -e "\n${BOLD}${CYAN}═══ REGLAS DE FIREWALL (iptables) ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "iptables -L -n 2>/dev/null | head -30 || echo 'No hay acceso a iptables'"
    
    print_separator
    echo -e "\n${GREEN}✔ Verificación de red completada${NC}"
}

# Buscar archivos sospechosos
check_suspicious_files() {
    local ssh_cmd="$1"
    print_header "📁 BÚSQUEDA DE ARCHIVOS SOSPECHOSOS"
    
    echo -e "\n${BOLD}${CYAN}═══ ARCHIVOS OCULTOS EN /tmp ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -la /tmp/.[!.]* 2>/dev/null | head -10 || echo 'No hay archivos ocultos'"
    
    echo -e "\n${BOLD}${CYAN}═══ ARCHIVOS OCULTOS EN /var/tmp ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -la /var/tmp/.[!.]* 2>/dev/null | head -10 || echo 'No hay archivos ocultos'"
    
    echo -e "\n${BOLD}${CYAN}═══ ARCHIVOS EN /dev/shm ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -la /dev/shm/ 2>/dev/null"
    
    echo -e "\n${BOLD}${CYAN}═══ SCRIPTS EJECUTABLES EN /tmp ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "find /tmp -type f -executable 2>/dev/null | head -10 || echo 'Ninguno encontrado'"
    
    echo -e "\n${BOLD}${CYAN}═══ ARCHIVOS GRANDES SOSPECHOSOS (>100MB en /tmp) ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "find /tmp -type f -size +100M 2>/dev/null || echo 'Ninguno encontrado'"
    
    print_separator
    echo -e "\n${GREEN}✔ Búsqueda de archivos completada${NC}"
}

# Verificar crontabs
check_crontabs() {
    local ssh_cmd="$1"
    print_header "⏰ VERIFICACIÓN DE CRONTABS"
    
    echo -e "\n${BOLD}${CYAN}═══ CRONTAB DE ROOT ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "crontab -l 2>/dev/null || echo 'No hay crontab para root'"
    
    echo -e "\n${BOLD}${CYAN}═══ ARCHIVOS EN /etc/cron.d/ ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -la /etc/cron.d/ 2>/dev/null"
    
    echo -e "\n${BOLD}${CYAN}═══ CONTENIDO DE /etc/crontab ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "cat /etc/crontab 2>/dev/null"
    
    echo -e "\n${BOLD}${CYAN}═══ CRON DIARIO ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -la /etc/cron.daily/ 2>/dev/null"
    
    echo -e "\n${BOLD}${CYAN}═══ SERVICIOS DE SYSTEMD SOSPECHOSOS ═══${NC}\n"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "systemctl list-units --type=service --state=running 2>/dev/null | grep -vE 'ssh|cron|systemd|network|dbus|rsyslog|udev' | head -15"
    
    print_separator
    echo -e "\n${GREEN}✔ Verificación de tareas programadas completada${NC}"
}

# 9. Configuración interactiva
run_configuration() {
    print_header "⚙️  ASISTENTE DE CONFIGURACIÓN"
    
    echo -e "${BOLD}${WHITE}Este asistente te ayudará a configurar el VPS Manager${NC}\n"
    
    # Mostrar configuración actual
    echo -e "${CYAN}═══ CONFIGURACIÓN ACTUAL ═══${NC}\n"
    echo -e "  IP del VPS:     ${GREEN}${VPS_IP:-No configurada}${NC}"
    echo -e "  Usuario:        ${GREEN}${VPS_USER:-No configurado}${NC}"
    echo -e "  Puerto SSH:     ${GREEN}${VPS_PORT:-22}${NC}"
    echo -e "  Llave SSH:      ${GREEN}${SSH_KEY_PATH:-No configurada (usa contraseña)}${NC}"
    print_separator
    
    echo -e "\n${BOLD}${WHITE}¿Qué deseas hacer?${NC}"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${GREEN}  1)${NC} 📝 Configurar datos del VPS (IP, usuario, puerto)"
    echo -e "${GREEN}  2)${NC} 🔑 Configurar llave SSH para autenticación"
    echo -e "${GREEN}  3)${NC} 🔍 Detectar llaves SSH existentes"
    echo -e "${GREEN}  4)${NC} 🧪 Probar conexión al VPS"
    echo -e "${GREEN}  5)${NC} 📊 Ver configuración completa"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} ↩️  Volver al menú principal"
    echo ""
    
    echo -e -n "${YELLOW}Selecciona una opción [0-5]: ${NC}"
    read -r config_choice
    
    case $config_choice in
        1) configure_vps_data ;;
        2) configure_ssh_key ;;
        3) detect_ssh_keys ;;
        4) test_connection ;;
        5) show_full_config ;;
        0) return 0 ;;
        *) print_error "Opción inválida" ;;
    esac
}

# Configurar datos del VPS
configure_vps_data() {
    print_header "CONFIGURAR DATOS DEL VPS"
    
    echo -e "Ingresa la IP o hostname del VPS [${VPS_IP}]: "
    read -r new_ip
    new_ip="${new_ip:-$VPS_IP}"
    
    echo -e "Ingresa el usuario SSH [${VPS_USER}]: "
    read -r new_user
    new_user="${new_user:-$VPS_USER}"
    
    echo -e "Ingresa el puerto SSH [${VPS_PORT}]: "
    read -r new_port
    new_port="${new_port:-$VPS_PORT}"
    
    print_separator
    echo -e "\n${BOLD}Nueva configuración:${NC}"
    echo -e "  IP:     ${GREEN}${new_ip}${NC}"
    echo -e "  Usuario: ${GREEN}${new_user}${NC}"
    echo -e "  Puerto:  ${GREEN}${new_port}${NC}"
    
    echo -e "\n¿Guardar estos cambios? (s/n): "
    read -r confirm
    
    if [[ "$confirm" =~ ^[Ss]$ ]]; then
        # Actualizar el archivo .env
        sed -i '' "s/^VPS_IP=.*/VPS_IP=${new_ip}/" "$ENV_FILE"
        sed -i '' "s/^VPS_USER=.*/VPS_USER=${new_user}/" "$ENV_FILE"
        sed -i '' "s/^VPS_PORT=.*/VPS_PORT=${new_port}/" "$ENV_FILE"
        
        # Recargar variables
        VPS_IP="$new_ip"
        VPS_USER="$new_user"
        VPS_PORT="$new_port"
        
        print_success "Configuración guardada correctamente"
    else
        print_warning "Cambios descartados"
    fi
}

# Configurar llave SSH
configure_ssh_key() {
    print_header "CONFIGURAR LLAVE SSH"
    
    echo -e "${BOLD}Opciones de autenticación:${NC}\n"
    echo -e "${GREEN}  1)${NC} Usar llave existente"
    echo -e "${GREEN}  2)${NC} Generar nueva llave Ed25519"
    echo -e "${GREEN}  3)${NC} Desactivar autenticación por llave (usar contraseña)"
    echo ""
    
    echo -e -n "${YELLOW}Selecciona [1-3]: ${NC}"
    read -r key_choice
    
    case $key_choice in
        1)
            echo -e "\nIngresa la ruta completa de la llave privada:"
            echo -e "(ej: ~/.ssh/id_ed25519 o ~/.ssh/mi_llave.pem)"
            read -r key_path
            key_path="${key_path/#\~/$HOME}"
            
            if [[ -f "$key_path" ]]; then
                sed -i '' "s|^SSH_KEY_PATH=.*|SSH_KEY_PATH=${key_path}|" "$ENV_FILE"
                SSH_KEY_PATH="$key_path"
                print_success "Llave configurada: ${key_path}"
            else
                print_error "El archivo no existe: ${key_path}"
            fi
            ;;
        2)
            local new_key="${HOME}/.ssh/id_ed25519_vps_$(date +%Y%m%d)"
            echo -e "\nGenerando nueva llave en: ${new_key}"
            
            ssh-keygen -t ed25519 -f "$new_key" -C "vps-key-$(date +%Y%m%d)" -N ""
            
            if [[ $? -eq 0 ]]; then
                sed -i '' "s|^SSH_KEY_PATH=.*|SSH_KEY_PATH=${new_key}|" "$ENV_FILE"
                SSH_KEY_PATH="$new_key"
                print_success "Llave generada y configurada"
                
                echo -e "\n¿Deseas copiar la llave al VPS ahora? (s/n): "
                read -r copy_now
                if [[ "$copy_now" =~ ^[Ss]$ ]]; then
                    ssh-copy-id -i "${new_key}.pub" -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}"
                fi
            fi
            ;;
        3)
            sed -i '' "s|^SSH_KEY_PATH=.*|SSH_KEY_PATH=|" "$ENV_FILE"
            SSH_KEY_PATH=""
            print_success "Autenticación por llave desactivada"
            ;;
    esac
}

# Detectar llaves SSH existentes
detect_ssh_keys() {
    print_header "DETECTAR LLAVES SSH"
    
    local ssh_dir="${HOME}/.ssh"
    local found_keys=()
    
    print_info "Buscando llaves SSH en ${ssh_dir}...\n"
    
    # Buscar diferentes tipos de llaves
    for key in "${ssh_dir}"/id_* "${ssh_dir}"/*.pem; do
        if [[ -f "$key" && ! "$key" == *.pub ]]; then
            found_keys+=("$key")
        fi
    done
    
    if [[ ${#found_keys[@]} -eq 0 ]]; then
        print_warning "No se encontraron llaves SSH"
        echo -e "\n¿Deseas generar una nueva llave? (s/n): "
        read -r gen_new
        if [[ "$gen_new" =~ ^[Ss]$ ]]; then
            configure_ssh_key
        fi
        return
    fi
    
    echo -e "${BOLD}Llaves encontradas:${NC}\n"
    local i=1
    for key in "${found_keys[@]}"; do
        echo -e "  ${GREEN}${i})${NC} ${key}"
        ((i++))
    done
    
    echo -e "\n¿Deseas usar alguna de estas llaves? Ingresa el número (0 para cancelar): "
    read -r key_num
    
    if [[ "$key_num" =~ ^[1-9][0-9]*$ ]] && [[ $key_num -le ${#found_keys[@]} ]]; then
        local selected_key="${found_keys[$((key_num-1))]}"
        sed -i '' "s|^SSH_KEY_PATH=.*|SSH_KEY_PATH=${selected_key}|" "$ENV_FILE"
        SSH_KEY_PATH="$selected_key"
        print_success "Llave configurada: ${selected_key}"
    fi
}

# Probar conexión al VPS
test_connection() {
    print_header "PROBAR CONEXIÓN"
    
    print_info "Probando conexión a ${VPS_USER}@${VPS_IP}:${VPS_PORT}..."
    
    local ssh_opts="-o ConnectTimeout=10 -o BatchMode=yes"
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        ssh_opts="$ssh_opts -i $SSH_KEY_PATH"
        print_info "Usando llave: ${SSH_KEY_PATH}"
    fi
    
    print_separator
    
    if ssh $ssh_opts -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}" "echo 'Conexión exitosa'" 2>/dev/null; then
        print_success "¡Conexión exitosa al VPS!"
    else
        print_error "No se pudo conectar al VPS"
        echo -e "\nPosibles causas:"
        echo -e "  • IP o puerto incorrectos"
        echo -e "  • Llave SSH no autorizada en el servidor"
        echo -e "  • Firewall bloqueando la conexión"
        
        if [[ -z "$SSH_KEY_PATH" ]]; then
            echo -e "\n${YELLOW}Nota: No tienes una llave SSH configurada.${NC}"
            echo -e "La conexión por contraseña no funciona en modo automático."
        fi
    fi
}

# Mostrar configuración completa
show_full_config() {
    print_header "CONFIGURACIÓN COMPLETA"
    
    echo -e "${BOLD}${CYAN}═══ SERVIDOR VPS ═══${NC}\n"
    echo -e "  IP/Host:        ${WHITE}${VPS_IP}${NC}"
    echo -e "  Usuario:        ${WHITE}${VPS_USER}${NC}"
    echo -e "  Puerto SSH:     ${WHITE}${VPS_PORT}${NC}"
    
    echo -e "\n${BOLD}${CYAN}═══ AUTENTICACIÓN ═══${NC}\n"
    if [[ -n "$SSH_KEY_PATH" ]]; then
        echo -e "  Método:         ${GREEN}Llave SSH${NC}"
        echo -e "  Ruta llave:     ${WHITE}${SSH_KEY_PATH}${NC}"
        if [[ -f "$SSH_KEY_PATH" ]]; then
            echo -e "  Estado:         ${GREEN}✔ Archivo existe${NC}"
        else
            echo -e "  Estado:         ${RED}✖ Archivo no encontrado${NC}"
        fi
    else
        echo -e "  Método:         ${YELLOW}Contraseña (manual)${NC}"
    fi
    
    echo -e "\n${BOLD}${CYAN}═══ BASE DE DATOS ═══${NC}\n"
    echo -e "  PostgreSQL:     ${WHITE}localhost:${PG_LOCAL_PORT} → VPS:${PG_REMOTE_PORT}${NC}"
    echo -e "  MySQL:          ${WHITE}localhost:${MYSQL_LOCAL_PORT} → VPS:${MYSQL_REMOTE_PORT}${NC}"
    
    echo -e "\n${BOLD}${CYAN}═══ TRANSFERENCIAS ═══${NC}\n"
    echo -e "  Subida a:       ${WHITE}${REMOTE_UPLOAD_PATH}${NC}"
    echo -e "  Descarga a:     ${WHITE}${LOCAL_DOWNLOAD_PATH}${NC}"
}

#===============================================================================
# MENÚ PRINCIPAL
#===============================================================================

show_menu() {
    clear
    echo -e "${BLUE}"
    echo "                      █████                                    ████"
    echo "                      █   ████                              ████   █"
    echo "                      █      ████                        ████      █"
    echo "                      █         ████                  ████         █"
    echo "                      █            ████            ████            █"
    echo "                      █               ████      ████               █"
    echo "                      █                  ████████                  █"
    echo "                      ██                    ██                    ██"
    echo "                        ███                 ██                 ███"
    echo "                           ██               ██               ██"
    echo "                           █  ███           ██           ███  █"
    echo "                           █      ██        ██        ██      █"
    echo "                           █        ██      ██      ██        █"
    echo "                           █          █     ██     █          █"
    echo "                           █          █     ██     █          █"
    echo "                           ███        █     ██     █        ███"
    echo "                              ███     █     ██     █     ███"
    echo "                                 ████ █     ██     █ ████"
    echo "                                     ██     ██     ██"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                       ██   ██   ██"
    echo "                                         ███  ███"
    echo "                                           ████"
    echo "                                            ██"
    echo -e "${NC}"
    echo -e "${WHITE}                  VPS Connection Manager v1.0${NC}"
    echo -e "${MAGENTA}                         by kocofox${NC}"
    echo ""
    echo -e -n "${WHITE}Servidor: ${GREEN}${VPS_USER}@${VPS_IP}:${VPS_PORT}${NC}  "
    show_connection_status
    echo ""
    
    echo -e "${BOLD}${WHITE}  MENÚ PRINCIPAL${NC}"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${GREEN}  1)${NC} 🔗 Conexión rápida SSH"
    echo -e "${GREEN}  2)${NC} 🔒 Abrir túnel a base de datos"
    echo -e "${GREEN}  3)${NC} 🔑 Gestión de llaves SSH (VPS)"
    echo -e "${GREEN}  4)${NC} 🐙 Gestión de llaves Git"
    echo -e "${GREEN}  5)${NC} ⬆️  Subir archivo al servidor"
    echo -e "${GREEN}  6)${NC} ⬇️  Descargar archivo del servidor"
    echo -e "${GREEN}  7)${NC} 📊 Estado del servidor"
    echo -e "${GREEN}  8)${NC} ❌ Cerrar túneles activos"
    echo -e "${GREEN}  9)${NC} ⚙️  Configuración"
    echo -e "${GREEN} 10)${NC} 🛡️  Auditoría de Seguridad"
    echo -e "${GREEN} 11)${NC} 💾 Backup de Base de Datos"
    echo -e "${GREEN} 12)${NC} 🔍 Verificar túneles activos"
    echo -e "${GREEN} 13)${NC} 🔄 Túneles persistentes (auto-reconexión)"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} 🚪 Salir"
    echo ""
}

#===============================================================================
# MAIN
#===============================================================================

main() {
    # Validar configuración al inicio
    validate_env
    
    # Soportar argumentos de línea de comando
    if [[ $# -gt 0 ]]; then
        case "$1" in
            status|st)
                print_header "🔍 ESTADO RÁPIDO DE TÚNELES"
                check_tunnel_status
                echo ""
                exit 0
                ;;
            help|--help|-h)
                echo -e "${BOLD}${WHITE}VPS Manager - Uso${NC}\n"
                echo -e "${GREEN}Modo interactivo:${NC}"
                echo -e "  ./manager.sh\n"
                echo -e "${GREEN}Comandos rápidos:${NC}"
                echo -e "  ./manager.sh status    - Ver estado de túneles"
                echo -e "  ./manager.sh st        - Alias de status"
                echo -e "  ./manager.sh help      - Mostrar esta ayuda"
                echo ""
                exit 0
                ;;
            *)
                print_error "Comando desconocido: $1"
                echo -e "${WHITE}Usa './manager.sh help' para ver comandos disponibles${NC}"
                exit 1
                ;;
        esac
    fi
    
    # Modo interactivo
    while true; do
        show_menu
        echo -e -n "${YELLOW}Selecciona una opción [0-13]: ${NC}"
        read -r choice
        
        case $choice in
            1) quick_connect ;;
            2) db_tunnel_menu ;;
            3) manage_vps_ssh_keys ;;
            4) manage_git_keys ;;
            5) upload_file ;;
            6) download_file ;;
            7) server_status ;;
            8) close_tunnels ;;
            9) run_configuration ;;
            10) security_audit ;;
            11) db_backup_menu ;;
            12) check_tunnel_status ;;
            13) persistent_tunnel_menu ;;
            0)
                echo ""
                print_success "¡Hasta luego! 👋"
                exit 0
                ;;
            *)
                print_error "Opción inválida. Por favor selecciona 0-13"
                ;;
        esac
        
        echo ""
        echo -e "${YELLOW}Presiona ENTER para continuar...${NC}"
        read -r
    done
}

# Ejecutar script principal
main "$@"
