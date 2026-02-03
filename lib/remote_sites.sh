#!/usr/bin/env bash

#===============================================================================
# REMOTE SITES MODULE
# Manage Applications (.env, Artisan, PM2, Logs)
#===============================================================================

#-------------------------------------------------------------------------------
# SHARED: SITE DISCOVERY
#-------------------------------------------------------------------------------

# Lists available sites based on common paths
# Returns an array of paths in a global variable detected_sites[] and selects one via menu
select_remote_site() {
    local ssh_cmd=$(build_ssh_cmd)
    
    # Paths to search
    local search_paths=(
        "/var/www"
        "/home/*/public_html"
        "/var/www/vhosts/*/httpdocs"
    )
    
    print_info "Escaneando sitios en el VPS..."
    
    # Generate find command
    # We look for directories that contain common indicators like .env, index.php, package.json
    # To keep it fast, we just list directories in the search paths
    
    local cmd_str=""
    for p in "${search_paths[@]}"; do
        # only if parent dir exists
        cmd_str+="if [ -d $p ]; then ls -d $p/*/ 2>/dev/null; fi; "
    done
    
    # Execute remote list
    local raw_list=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "$cmd_str")
    
    if [[ -z "$raw_list" ]]; then
        print_error "No se detectaron sitios en las rutas estándar."
        echo "Rutas buscadas: ${search_paths[*]}"
        return 1
    fi
    
    # Process into array
    local sites=()
    local labels=()
    while IFS= read -r line; do
        # Clean path (remove trailing slash)
        local clean="${line%/}"
        local name=$(basename "$clean")
        
        # Filter generic names
        if [[ "$name" != "html" && "$name" != "public_html" ]]; then
             sites+=("$clean")
             labels+=("$name ($clean)")
        fi
    done <<< "$raw_list"

    # Add custom manual entry
    
    if [[ ${#sites[@]} -eq 0 ]]; then
         print_warning "No se encontraron sitios específicos (sólo genéricos)."
    fi
    
    print_header "SITIOS DETECTADOS"
    local i=1
    for label in "${labels[@]}"; do
        echo -e "${GREEN} $i)${NC} $label"
        ((i++))
    done
    echo -e "${YELLOW} $i)${NC} Ingresar ruta manual"
    echo -e "${BLUE} B)${NC} Explorador Visual (Navegar)"
    
    echo -e -n "\n${BOLD}Selecciona el sitio: ${NC}"
    read -r op
    
    if [[ "$op" -eq "$i" ]]; then
        echo "Ruta absoluta del sitio:"
        read -r manual_path
        SELECTED_SITE_PATH="$manual_path"
        SELECTED_SITE_NAME=$(basename "$manual_path")
    elif [[ "$op" =~ ^[Bb]$ ]]; then
         if remote_directory_browser "/var/www"; then
             SELECTED_SITE_PATH="$REMOTE_BROWSER_RESULT"
             SELECTED_SITE_NAME=$(basename "$REMOTE_BROWSER_RESULT")
         else
             return 1
         fi
    elif [[ "$op" =~ ^[0-9]+$ ]] && [ "$op" -le "${#sites[@]}" ]; then
        SELECTED_SITE_PATH="${sites[$((op-1))]}"
        SELECTED_SITE_NAME=$(basename "$SELECTED_SITE_PATH")
    else
        return 1
    fi
    
    # Detect Type
    detect_site_type "$SELECTED_SITE_PATH"
    
    return 0
}

detect_site_type() {
    local path="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_info "Analizando $path..."
    
    # Check indicators
    local checks=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "if [ -f $path/artisan ]; then echo 'laravel'; elif [ -f $path/wp-config.php ]; then echo 'wordpress'; elif [ -f $path/package.json ]; then echo 'node'; else echo 'static'; fi")
    
    SITE_TYPE="$checks"
    echo -e "Tipo detectado: ${CYAN}${SITE_TYPE^^}${NC}"
}


#-------------------------------------------------------------------------------
# MENU PRINCIPAL
#-------------------------------------------------------------------------------

unified_web_menu() {
    print_header "🌐 WEB & SITE MANAGER"
    echo -e "${GREEN} 1)${NC} 📂 Gestor de SITIOS (.env, Artisan, PM2)"
    echo -e "${GREEN} 2)${NC} ⚙️  Gestor del SERVIDOR (Nginx, VHosts, SSL)"
    echo -e "${RED} 0)${NC} Volver"
    
    echo -e -n "\n${YELLOW}Opción: ${NC}"
    read -r op
    
    case $op in
        1) site_manager_menu ;;
        2) web_server_menu ;;
        0) return ;;
    esac
}

site_manager_menu() {
    # 1. Select Site First
    select_remote_site
    if [[ $? -ne 0 ]]; then return; fi
    
    while true; do
        print_header "GESTIÓN: ${SELECTED_SITE_NAME} (${SITE_TYPE})"
        echo -e "Ruta: ${SELECTED_SITE_PATH}"
        echo ""
        
        echo -e "${CYAN}--- CONFIGURACIÓN ---${NC}"
        echo -e "${GREEN} 1)${NC} 📝 Ver/Editar .env"
        echo -e "${GREEN} 2)${NC} 📤 Subir .env local"
        echo -e "${GREEN} 3)${NC} 📥 Descargar .env remoto"
        
        if [[ "$SITE_TYPE" == "laravel" ]]; then
            echo -e "\n${CYAN}--- LARAVEL ARTISAN ---${NC}"
            echo -e "${YELLOW} 4)${NC} 🛠️  SETUP WIZARD (Composer + .env + DB) [Nuevo]"
            echo -e "${GREEN} 5)${NC} 🚀 Ejecutar comando (migrate, cache...)"
            echo -e "${GREEN} 6)${NC} 📜 Ver Logs (App & Server)"
            echo -e "${GREEN} 7)${NC} 🔌 Modo Mantenimiento (Up/Down)"
            echo -e "${GREEN} 8)${NC} 🔧 Fix Permisos (Storage/Cache)"
        fi
        
        if [[ "$SITE_TYPE" == "node" ]]; then
            echo -e "\n${CYAN}--- NODE.JS / PM2 ---${NC}"
            echo -e "${GREEN} 9)${NC} ⚡ Estado PM2 (List)"
            echo -e "${GREEN} 10)${NC} 🔄 Reiniciar Proceso PM2"
            echo -e "${GREEN} 11)${NC} 📜 Ver Logs PM2"
        fi
        
        print_separator
        echo -e "${RED} 0)${NC} Volver / Seleccionar otro sitio"
        
        echo -e -n "\n${YELLOW}Opción: ${NC}"
        read -r choice
        
        case $choice in
            1) env_editor_manager "$SELECTED_SITE_PATH" ;;
            2) env_upload_manager "$SELECTED_SITE_PATH" ;;
            3) env_download_manager "$SELECTED_SITE_PATH" ;;
            4) if [[ "$SITE_TYPE" == "laravel" ]]; then remote_laravel_setup "$SELECTED_SITE_PATH"; fi ;;
            5) if [[ "$SITE_TYPE" == "laravel" ]]; then artisan_runner "$SELECTED_SITE_PATH"; fi ;;
            6) if [[ "$SITE_TYPE" == "laravel" ]]; then site_log_menu "$SELECTED_SITE_PATH"; fi ;;
            7) if [[ "$SITE_TYPE" == "laravel" ]]; then maintenance_mode_toggler "$SELECTED_SITE_PATH"; fi ;;
            8) if [[ "$SITE_TYPE" == "laravel" ]]; then fix_laravel_permissions "$SELECTED_SITE_PATH"; fi ;;
            9) if [[ "$SITE_TYPE" == "node" ]]; then pm2_list_view; fi ;;
            10) if [[ "$SITE_TYPE" == "node" ]]; then pm2_restarter; fi ;;
            11) if [[ "$SITE_TYPE" == "node" ]]; then pm2_log_viewer; fi ;;
            0) return ;;
        esac
        
        echo -e "\n${YELLOW}Presiona ENTER para continuar...${NC}"
        read -r
    done
}

#-------------------------------------------------------------------------------
# .ENV MANAGER
#-------------------------------------------------------------------------------

env_editor_manager() {
    local path="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    # Check if exists
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $path/.env ]"; then
        print_warning "No existe archivo .env en este sitio."
        echo "¿Deseas crear uno? (s/n)"
        read -r create
        if [[ "$create" =~ ^[Ss]$ ]]; then
            # Try copy from example
             if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $path/.env.example ]"; then
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "cp $path/.env.example $path/.env"
                 print_success "Creado desde .env.example"
             else
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "touch $path/.env"
                 print_success "Archivo vacío creado."
             fi
        else
            return
        fi
    fi
    
    print_info "Abriendo nano en remoto..."
    # Interactive SSH for nano
    # build_ssh_cmd usually has -o options. For interactive use we typically just want simple ssh -t
    
    local interactive_cmd="ssh -t -p ${VPS_PORT} ${VPS_USER}@${VPS_IP} 'nano $path/.env'"
    if [[ -n "$SSH_KEY_PATH" ]]; then
        interactive_cmd="ssh -t -p ${VPS_PORT} -i $SSH_KEY_PATH ${VPS_USER}@${VPS_IP} 'nano $path/.env'"
    fi
    
    eval "$interactive_cmd"
    print_success "Editor cerrado."
}

env_upload_manager() {
    local path="$1"
    echo "Ruta local del .env [.env]:"
    read -r local_path
    local_path="${local_path:-.env}"
    
    if [[ ! -f "$local_path" ]]; then
        print_error "Archivo local no encontrado."
        return
    fi
    
    local scp_cmd=$(build_scp_cmd)
    $scp_cmd "$local_path" "${VPS_USER}@${VPS_IP}:$path/.env"
    print_success "Subido exitosamente."
}

env_download_manager() {
    local path="$1"
    local scp_cmd=$(build_scp_cmd)
    
    echo "Nombre guardado local [.env.remote]:"
    read -r local_name
    local_name="${local_name:-.env.remote}"
    
    $scp_cmd "${VPS_USER}@${VPS_IP}:$path/.env" "./$local_name"
    print_success "Descargado como $local_name"
}

#-------------------------------------------------------------------------------
# REMOTE SETUP WIZARD (Parity with Local)
#-------------------------------------------------------------------------------

remote_laravel_setup() {
    local path="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "☁️  REMOTE LARAVEL WIZARD"
    echo -e "Este asistente configurará el proyecto en el VPS (Composer, .env, Migrations).\n"

    # 0. Check Remote Prerequisites (PHP, Composer)
    print_info "Verificando entorno remoto..."
    local check_cmd="php -v | head -n 1 && composer --version | head -n 1"
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "$check_cmd"; then
        print_error "Fallo al verificar PHP/Composer en el remoto."
        return 1
    fi
    
    # 1. .env & DB Wizard
    print_info "Verificando .env..."
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $path/.env ]"; then
        echo -e "¿Crear .env remoto desde .env.example? (s/n)"
        read -r op
        if [[ "$op" =~ ^[Ss]$ ]]; then
             if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $path/.env.example ]"; then
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "cp $path/.env.example $path/.env"
                 print_success "Archivo .env creado."
                 
                 # --- REMOTE DB CONFIG ---
                 echo -e "\n${BOLD}🗄️  CONFIGURACIÓN DE BASE DE DATOS (VPS)${NC}"
                 echo -e "¿Configurar credenciales AHORA? (s/n)"
                 read -r db_conf
                 if [[ "$db_conf" =~ ^[Ss]$ ]]; then
                     
                     echo "Selecciona el Motor de Base de Datos:"
                     echo -e "${GREEN} 1)${NC} MySQL / MariaDB"
                     echo -e "${GREEN} 2)${NC} SQLite"
                     echo -e "${GREEN} 3)${NC} PostgreSQL"
                     echo -e "${GREEN} 4)${NC} SQL Server"
                     
                     read -r db_ch
                     local db_conn="mysql"
                     case $db_ch in
                         1) db_conn="mysql" ;;
                         2) db_conn="sqlite" ;;
                         3) db_conn="pgsql" ;;
                         4) db_conn="sqlsrv" ;;
                         *) db_conn="mysql" ;;
                     esac
                     
                     echo "DB_HOST [127.0.0.1]:"
                     read -r db_host; db_host="${db_host:-127.0.0.1}"
                     
                     echo "DB_PORT [3306]:"
                     read -r db_port; db_port="${db_port:-3306}"
                     
                     echo "DB_DATABASE [laravel_db]:"
                     read -r db_name; db_name="${db_name:-laravel_db}"
                     
                     echo "DB_USERNAME [root]:"
                     read -r db_user; db_user="${db_user:-root}"
                     
                     echo "DB_PASSWORD [secret]:"
                     read -r db_pass; db_pass="${db_pass:-secret}"
                     
                     # Construct Sed commands
                     # We use slightly different approach for remote sed to handle escaping
                     # Single quotes for outer remote command, but we need to pass variables.
                     # Safest is to construct the command string locally.
                     
                     local sed_cmds=""
                     sed_cmds+="sed -i 's/^DB_CONNECTION=.*/DB_CONNECTION=$db_conn/' $path/.env; "
                     sed_cmds+="sed -i 's/^DB_HOST=.*/DB_HOST=$db_host/' $path/.env; "
                     sed_cmds+="sed -i 's/^DB_PORT=.*/DB_PORT=$db_port/' $path/.env; "
                     sed_cmds+="sed -i 's/^DB_DATABASE=.*/DB_DATABASE=$db_name/' $path/.env; "
                     sed_cmds+="sed -i 's/^DB_USERNAME=.*/DB_USERNAME=$db_user/' $path/.env; "
                     # Passoword needs care with special chars. 
                     # For basic interactive usage we assume normal-ish passwords.
                     sed_cmds+="sed -i 's/^DB_PASSWORD=.*/DB_PASSWORD=$db_pass/' $path/.env; "
                     
                     $ssh_cmd "${VPS_USER}@${VPS_IP}" "$sed_cmds"
                     print_success "Credenciales aplicadas en el remoto."
                 fi
             else
                 print_error "No existe .env.example remoto."
             fi
        fi
    else
        print_info "El .env ya existe. Saltando creación."
    fi
    
    # 2. Composer Install
    # Check if vendor exists
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $path/vendor ]"; then
        echo -e "¿Ejecutar 'composer install' en remoto? (s/n)"
        read -r op
        if [[ "$op" =~ ^[Ss]$ ]]; then
            print_info "Ejecutando composer install (puede tardar)..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $path && composer install --no-dev --optimize-autoloader"
        fi
    fi
    
    # 3. Key Generate
    echo -e "¿Ejecutar 'key:generate'? (s/n)"
    read -r k
    [[ "$k" =~ ^[Ss]$ ]] && $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $path && php artisan key:generate"

    # 4. Storage Link
    echo -e "¿Ejecutar 'storage:link'? (s/n)"
    read -r k
    [[ "$k" =~ ^[Ss]$ ]] && $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $path && php artisan storage:link"
    
    # 5. Migrations
    echo -e "¿Ejecutar migraciones (migrate)? (s/n)"
    read -r k
    [[ "$k" =~ ^[Ss]$ ]] && $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $path && php artisan migrate --force"
    
    print_success "Wizard Remoto Finalizado."
}

#-------------------------------------------------------------------------------
# LARAVEL TOOLS
#-------------------------------------------------------------------------------

artisan_runner() {
    local path="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "ARTISAN COMMANDER"
    echo -e "${GREEN} 1)${NC} migrate (Run Migrations)"

    echo -e "${GREEN} 2)${NC} tenants:migrate (Multi-Tenant)"
    echo -e "${GREEN} 3)${NC} cache:clear / config:clear"
    echo -e "${GREEN} 4)${NC} storage:link"
    echo -e "${GREEN} 5)${NC} queue:restart"
    echo -e "${GREEN} 6)${NC} about (Info)"
    echo -e "${YELLOW} 7)${NC} Comando Personalizado"
    echo -e "0) Cancelar"
    
    read -r op
    local cmd=""
    
    case $op in
        1) cmd="migrate --force" ;;
        2) cmd="tenants:migrate --force" ;;
        3) cmd="optimize:clear" ;;
        4) cmd="storage:link" ;;
        5) cmd="queue:restart" ;;
        6) cmd="about" ;;
        7) 
           echo "Escribe el comando (sin 'php artisan'):"
           read -r custom
           cmd="$custom"
           ;;
        *) return ;;
    esac
    
    print_info "Ejecutando: php artisan $cmd"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $path && php artisan $cmd"
}

maintenance_mode_toggler() {
    local path="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    echo -e "1) Poner en Mantenimiento (Down)\n2) Sacar de Mantenimiento (Up)"
    read -r op
    if [[ "$op" == "1" ]]; then
        echo "Secret (opcional):"
        read -r secret
        local args=""
        if [[ -n "$secret" ]]; then args="--secret=\"$secret\""; fi
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $path && php artisan down $args"
    elif [[ "$op" == "2" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $path && php artisan up"
    fi
}

site_log_menu() {
    local path="$1"
    
    print_header "VISOR DE LOGS"
    echo -e "${GREEN} 1)${NC} 📝 Laravel Log (Debug/App Errors)"
    echo -e "${GREEN} 2)${NC} 🚨 Nginx Error Log (Server 500s/Config)"
    echo -e "${GREEN} 3)${NC} 🌐 Nginx Access Log (Traffic)"
    echo -e "0) Volver"
    
    read -r op
    case $op in
        1) remote_log_viewer "$path/storage/logs/laravel.log" ;;
        2) remote_log_viewer "/var/log/nginx/error.log" ;;
        3) remote_log_viewer "/var/log/nginx/access.log" ;;
    esac
}

remote_log_viewer() {
    local logfile="$1"
    
    # Detect if we need sudo (System logs usually need it)
    local use_sudo=false
    if [[ "$logfile" == "/var/log"* ]]; then
        use_sudo=true
    fi
    
    print_info "Haciendo tail -f a $logfile (Ctrl+C para salir)..."
    if [[ "$use_sudo" == "true" ]]; then
        print_warning "Este archivo requiere permisos de administrador. Es posible que te pida contraseña 'sudo'."
    fi
    
    # Construct interactive command 
    # We use -t to force TTY (needed for sudo password prompt if user is not root)
    local ssh_base="ssh -t -p ${VPS_PORT} -o StrictHostKeyChecking=no"
    
    # Add Key if exists
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        ssh_base="$ssh_base -i $SSH_KEY_PATH"
    fi
    
    local remote_cmd="tail -f $logfile"
    if [[ "$use_sudo" == "true" ]]; then
        remote_cmd="sudo tail -f $logfile"
    fi
    
    # Execute
    $ssh_base "${VPS_USER}@${VPS_IP}" "$remote_cmd"
}

fix_laravel_permissions() {
    local path="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_info "Ajustando permisos en storage y bootstrap/cache..."
    
    # Intenta ajustar permisos y dueño
    # Usa sudo si es posible para chown, sino solo chmod
    # Asume que el servidor web corre como www-data
    
    local cmds="
        chmod -R 775 $path/storage $path/bootstrap/cache;
        sudo chown -R \$USER:www-data $path/storage $path/bootstrap/cache 2>/dev/null || true;
    "
    
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "$cmds"
    
    print_success "Permisos aplicados (775) en carpetas clave."
    print_info "Si falló el cambio de dueño (chown), ajusta manualmente si es necesario."
}

#-------------------------------------------------------------------------------
# NODE / PM2 TOOLS
#-------------------------------------------------------------------------------

pm2_check() {
    local ssh_cmd=$(build_ssh_cmd)
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v pm2 >/dev/null"; then
        print_error "PM2 no está instalado en el VPS."
        echo "¿Instalar globalmente? (npm install -g pm2) (s/n)"
        read -r ins
        if [[ "$ins" =~ ^[Ss]$ ]]; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "npm install -g pm2"
        else
            return 1
        fi
    fi
    return 0
}

pm2_list_view() {
    pm2_check || return
    local ssh_cmd=$(build_ssh_cmd)
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "pm2 list"
}

pm2_restarter() {
    pm2_check || return
    local ssh_cmd=$(build_ssh_cmd)
    
    echo "ID o Nombre del proceso a reiniciar (all para todos):"
    read -r proc
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "pm2 restart $proc"
}

pm2_log_viewer() {
    pm2_check || return
    local ssh_cmd=$(build_ssh_cmd)
    echo "ID del proceso (o dejar vacío para todos):"
    read -r proc
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "pm2 logs $proc"
}

#-------------------------------------------------------------------------------
# REMOTE FILE EXPLORER
#-------------------------------------------------------------------------------

remote_directory_browser() {
    local start_dir="${1:-/var/www}"
    local current_dir="$start_dir"
    local ssh_cmd=$(build_ssh_cmd)

    while true; do
        clear
        print_header "☁️  EXPLORADOR REMOTO: $current_dir"
        
        # Array for selection
        local dirs=()
        local i=1
        
        # Option to go up
        echo -e "${YELLOW} 0)${NC} [..] SUBIR NIVEL"
        
        # Option to select current
        echo -e "${GREEN} S)${NC} ✅ SELECCIONAR: ${BOLD}$current_dir${NC}"
        echo ""
        
        # List directories remotely
        # We use a robust command to just get directory names
        # 'find . -maxdepth 1 -type d' inside the path
        # But we need to handle permissions. `ls -d */` is simpler for read-only checks
        
        local raw_dirs=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $current_dir && ls -d */ 2>/dev/null")
        
        if [[ -z "$raw_dirs" ]]; then
             echo -e "${CYAN}   (Carpeta vacía de directorios)${NC}"
        fi
        
        while IFS= read -r d; do
            local dirname="${d%/}"
            if [[ -n "$dirname" ]]; then
                dirs+=("$dirname")
                echo -e " ${CYAN}$i)${NC} 📁 $dirname"
                ((i++))
            fi
        done <<< "$raw_dirs"
        
        echo -e "${RED} C)${NC} Cancelar"
        
        echo -e -n "\n${BOLD}Navegar (número) o Seleccionar (S): ${NC}"
        read -r op
        
        case $op in
            0) 
               # Go up one level safely
               if [[ "$current_dir" != "/" ]]; then
                   current_dir=$(dirname "$current_dir")
               fi
               ;;
            [Ss]*) 
               REMOTE_BROWSER_RESULT="$current_dir"
               return 0 
               ;;
            [Cc]*) 
               return 1 
               ;;
            *)
               if [[ "$op" =~ ^[0-9]+$ ]] && [ "$op" -le "${#dirs[@]}" ] && [ "$op" -gt 0 ]; then
                   local selected="${dirs[$((op-1))]}"
                   if [[ "$current_dir" == "/" ]]; then
                        current_dir="/$selected"
                   else
                        current_dir="$current_dir/$selected"
                   fi
               else
                   echo "Opción inválida..."
                   sleep 1
               fi
               ;;
        esac
    done
}
