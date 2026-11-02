#!/usr/bin/env bash

#===============================================================================
# CONFIG MODULE
# .env Management, SSH Key Setup, Connection Testing
#===============================================================================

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
    echo -e "${GREEN}  6)${NC} 📂 Gestionar Perfiles de VPS (Multi-Server) ${YELLOW}[NUEVO]${NC}"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} ↩️  Volver al menú principal"
    echo ""
    
    echo -e -n "${YELLOW}Selecciona una opción [0-6]: ${NC}"
    read -r config_choice
    
    case $config_choice in
        1) configure_vps_data ;;
        2) configure_ssh_key ;;
        3) detect_ssh_keys ;;
        4) test_connection ;;
        5) show_full_config ;;
        6) profile_manager ;;
        0) return 0 ;;
        *) print_error "Opción inválida" ;;
    esac
}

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
        # Check if vars exist, if not append, if yes replace
        if grep -q "^VPS_IP=" "$ENV_FILE"; then
            sed -i '' "s/^VPS_IP=.*/VPS_IP=${new_ip}/" "$ENV_FILE"
        else
            echo "VPS_IP=${new_ip}" >> "$ENV_FILE"
        fi

        if grep -q "^VPS_USER=" "$ENV_FILE"; then
            sed -i '' "s/^VPS_USER=.*/VPS_USER=${new_user}/" "$ENV_FILE"
        else
            echo "VPS_USER=${new_user}" >> "$ENV_FILE"
        fi

        if grep -q "^VPS_PORT=" "$ENV_FILE"; then
            sed -i '' "s/^VPS_PORT=.*/VPS_PORT=${new_port}/" "$ENV_FILE"
        else
            echo "VPS_PORT=${new_port}" >> "$ENV_FILE"
        fi
        
        # Recargar variables
        VPS_IP="$new_ip"
        VPS_USER="$new_user"
        VPS_PORT="$new_port"
        
        print_success "Configuración guardada correctamente"
    else
        print_warning "Cambios descartados"
    fi
}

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
                if grep -q "^SSH_KEY_PATH=" "$ENV_FILE"; then
                    sed -i '' "s|^SSH_KEY_PATH=.*|SSH_KEY_PATH=${key_path}|" "$ENV_FILE"
                else
                    echo "SSH_KEY_PATH=${key_path}" >> "$ENV_FILE"
                fi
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
                if grep -q "^SSH_KEY_PATH=" "$ENV_FILE"; then
                    sed -i '' "s|^SSH_KEY_PATH=.*|SSH_KEY_PATH=${new_key}|" "$ENV_FILE"
                else
                     echo "SSH_KEY_PATH=${new_key}" >> "$ENV_FILE"
                fi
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

detect_ssh_keys() {
    print_header "DETECTAR LLAVES SSH"
    
    local ssh_dir="${HOME}/.ssh"
    local found_keys=()
    
    print_info "Buscando llaves SSH en ${ssh_dir}...\n"
    
    if [[ ! -d "$ssh_dir" ]]; then
        print_error "Directorio .ssh no encontrado."
        return
    fi
    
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

test_connection() {
    print_header "PROBAR CONEXIÓN"
    
    print_info "Probando conexión a ${VPS_USER}@${VPS_IP}:${VPS_PORT}..."
    
    local ssh_opts="-o ConnectTimeout=10 -o BatchMode=yes"
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        ssh_opts="$ssh_opts -i $SSH_KEY_PATH"
        print_info "Usando llave: ${SSH_KEY_PATH}"
    fi
    
    print_separator
    
    local check_cmd=$(build_ssh_cmd)
    if $check_cmd "${VPS_USER}@${VPS_IP}" "echo 'Conexión exitosa'" 2>/dev/null; then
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
}

#===============================================================================
# MULTI-VPS PROFILE MANAGER (NEW FEATURE)
#===============================================================================

PROFILES_DIR="${HOME}/.tunel/profiles"

profile_manager() {
    mkdir -p "$PROFILES_DIR"
    
    while true; do
        print_header "📂 GESTOR DE PERFILES MULTI-VPS"
        
        # Mostrar el perfil activo
        local active_profile="Ninguno (usando .env global)"
        if [[ -f "${HOME}/.tunel/.active_profile" ]]; then
            active_profile=$(cat "${HOME}/.tunel/.active_profile")
        fi
        echo -e "Perfil Activo: ${CYAN}${active_profile}${NC}\n"
        
        echo -e "${GREEN} 1)${NC} 📋 Listar Perfiles Existentes"
        echo -e "${GREEN} 2)${NC} 📂 Cambiar/Activar Perfil"
        echo -e "${GREEN} 3)${NC} 🆕 Crear Nuevo Perfil"
        echo -e "${GREEN} 4)${NC} 🗑️  Eliminar Perfil"
        echo -e "${RED} 0)${NC} Volver\n"
        
        echo -e -n "${YELLOW}Selecciona una opción: ${NC}"
        read -r p_op
        
        case $p_op in
            1) list_profiles ;;
            2) switch_profile ;;
            3) create_new_profile ;;
            4) delete_profile ;;
            0) return 0 ;;
            *) print_error "Opción inválida" ;;
        esac
        
        echo -e "\n${YELLOW}Presiona ENTER para continuar...${NC}"
        read -r
    done
}

list_profiles() {
    print_header "📋 PERFILES DISPONIBLES"
    local profiles=($(ls -1 "$PROFILES_DIR" 2>/dev/null))
    
    if [[ ${#profiles[@]} -eq 0 ]]; then
        print_warning "No hay perfiles guardados."
        return 0
    fi
    
    for p in "${profiles[@]}"; do
        local ip=$(grep '^VPS_IP=' "$PROFILES_DIR/$p" | cut -d= -f2)
        local user=$(grep '^VPS_USER=' "$PROFILES_DIR/$p" | cut -d= -f2)
        echo -e "  • ${BOLD}$p${NC} (${CYAN}${user}@${ip}${NC})"
    done
}

switch_profile() {
    print_header "📂 ACTIVAR PERFIL"
    local profiles=($(ls -1 "$PROFILES_DIR" 2>/dev/null))
    
    if [[ ${#profiles[@]} -eq 0 ]]; then
        print_warning "No hay perfiles disponibles."
        return 0
    fi
    
    local i=1
    for p in "${profiles[@]}"; do
        local ip=$(grep '^VPS_IP=' "$PROFILES_DIR/$p" | cut -d= -f2)
        local user=$(grep '^VPS_USER=' "$PROFILES_DIR/$p" | cut -d= -f2)
        echo -e "  ${GREEN}$i)${NC} ${BOLD}$p${NC} (${CYAN}${user}@${ip}${NC})"
        ((i++))
    done
    echo -e "  ${RED}0)${NC} Cancelar\n"
    
    echo -e -n "${YELLOW}Selecciona el perfil a activar: ${NC}"
    read -r choice
    
    if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#profiles[@]}" ]; then
        local selected_profile="${profiles[$((choice-1))]}"
        cp "$PROFILES_DIR/$selected_profile" "$ENV_FILE"
        mkdir -p "${HOME}/.tunel"
        echo "$selected_profile" > "${HOME}/.tunel/.active_profile"
        print_success "✓ Perfil '$selected_profile' activado exitosamente."
        load_env
    fi
}

create_new_profile() {
    print_header "🆕 CREAR NUEVO PERFIL"
    
    echo "Nombre del perfil (ej: staging, production, cliente-a):"
    read -r profile_name
    profile_name=$(echo "$profile_name" | sed 's/[^a-zA-Z0-9_-]/_/g')
    
    if [[ -z "$profile_name" ]]; then
        print_error "Nombre requerido."
        return 1
    fi
    
    local profile_path="$PROFILES_DIR/$profile_name"
    
    echo "Ingresa la IP o hostname del VPS:"
    read -r new_ip
    echo "Ingresa el usuario SSH [root]:"
    read -r new_user; new_user="${new_user:-root}"
    echo "Ingresa el puerto SSH [22]:"
    read -r new_port; new_port="${new_port:-22}"
    echo "Ingresa la ruta completa de la llave SSH (dejar vacío si no usas llave):"
    read -r new_key_path
    
    # Escribir perfil
    cat > "$profile_path" << EOF
VPS_IP=$new_ip
VPS_USER=$new_user
VPS_PORT=$new_port
SSH_KEY_PATH=$new_key_path
EOF
    
    print_success "Perfil '$profile_name' creado en $profile_path"
    
    echo -e "\n¿Deseas activar este perfil ahora mismo? (s/n):"
    read -r act
    if [[ "$act" =~ ^[Ss]$ ]]; then
        cp "$profile_path" "$ENV_FILE"
        mkdir -p "${HOME}/.tunel"
        echo "$profile_name" > "${HOME}/.tunel/.active_profile"
        print_success "✓ Perfil '$profile_name' activado."
        load_env
    fi
}

delete_profile() {
    print_header "🗑️  ELIMINAR PERFIL"
    local profiles=($(ls -1 "$PROFILES_DIR" 2>/dev/null))
    
    if [[ ${#profiles[@]} -eq 0 ]]; then
        print_warning "No hay perfiles disponibles para eliminar."
        return 0
    fi
    
    local i=1
    for p in "${profiles[@]}"; do
        echo -e "  ${GREEN}$i)${NC} ${BOLD}$p${NC}"
        ((i++))
    done
    echo -e "  ${RED}0)${NC} Cancelar\n"
    
    echo -e -n "${YELLOW}Selecciona el perfil a eliminar: ${NC}"
    read -r choice
    
    if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#profiles[@]}" ]; then
        local selected_profile="${profiles[$((choice-1))]}"
        rm "$PROFILES_DIR/$selected_profile"
        print_success "✓ Perfil '$selected_profile' eliminado."
        
        # Si era el activo, borrar indicador
        if [[ -f "${HOME}/.tunel/.active_profile" ]] && [[ "$(cat "${HOME}/.tunel/.active_profile")" == "$selected_profile" ]]; then
            rm "${HOME}/.tunel/.active_profile"
        fi
    fi
}
