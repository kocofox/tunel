#!/usr/bin/env bash

#===============================================================================
# REMOTE DEV MODULE
# Databases, Git, File Transfer
#===============================================================================

create_db_wizard() {
    print_header "🧙‍♂️ WIZARD: CREAR BASE DE DATOS"
    local ssh_cmd=$(build_ssh_cmd)
    
    echo -e "Motor de BD:\n1) MySQL / MariaDB\n2) PostgreSQL"
    read -r engine_choice
    local engine="mysql"
    [[ "$engine_choice" == "2" ]] && engine="pgsql"
    
    echo "Nombre BD:"
    read -r db_name
    echo "Usuario:"
    read -r db_user
    # Generate random password
    local db_pass=$(openssl rand -base64 12)
    
    print_info "Creando BD $db_name (User: $db_user)..."
    if [[ "$engine" == "mysql" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "mysql -e \"CREATE DATABASE ${db_name}; CREATE USER '${db_user}'@'localhost' IDENTIFIED BY '${db_pass}'; GRANT ALL PRIVILEGES ON ${db_name}.* TO '${db_user}'@'localhost'; FLUSH PRIVILEGES;\""
    else
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo -u postgres psql -c \"CREATE USER ${db_user} WITH PASSWORD '${db_pass}'; CREATE DATABASE ${db_name} OWNER ${db_user};\""
    fi
    
    print_success "Base de datos creada."
    print_info "Pass: $db_pass"
}

db_backup_menu() {
    print_header "💾 BACKUP DE BASE DE DATOS"
    echo -e "1) Backup PostgreSQL\n2) Backup MySQL\n3) Ver backups\n0) Volver"
    read -r op
    case $op in
        1) backup_postgresql ;;
        2) backup_mysql ;;
        3) list_backups ;;
        0) return ;;
    esac
}

backup_postgresql() {
    print_header "🐘 BACKUP POSTGRESQL"
    echo "Nombre BD [${PG_DATABASE}]:"
    read -r input_db
    local db="${input_db:-$PG_DATABASE}"
    local file="pg_${db}_$(date +%Y%m%d).sql.gz"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_info "Respaldando..."
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "pg_dump -U postgres $db | gzip > /tmp/$file"
    
    local scp_cmd=$(build_scp_cmd)
    mkdir -p "$BACKUP_LOCAL_PATH"
    $scp_cmd "${VPS_USER}@${VPS_IP}:/tmp/$file" "$BACKUP_LOCAL_PATH/$file"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "rm /tmp/$file"
    print_success "Backup descargado a $BACKUP_LOCAL_PATH/$file"
}

backup_mysql() {
    print_header "🐬 BACKUP MYSQL"
    echo "Nombre BD [${MYSQL_DATABASE}]:"
    read -r input_db
    local db="${input_db:-$MYSQL_DATABASE}"
    local file="mysql_${db}_$(date +%Y%m%d).sql.gz"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_info "Respaldando..."
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "mysqldump $db | gzip > /tmp/$file"
    
    local scp_cmd=$(build_scp_cmd)
    mkdir -p "$BACKUP_LOCAL_PATH"
    $scp_cmd "${VPS_USER}@${VPS_IP}:/tmp/$file" "$BACKUP_LOCAL_PATH/$file"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "rm /tmp/$file"
    print_success "Backup descargado a $BACKUP_LOCAL_PATH/$file"
}

list_backups() {
    print_header "📋 BACKUPS LOCALES"
    ls -lh "$BACKUP_LOCAL_PATH"
}

run_pre_flight_checks() {
    local target="$1"
    local repo="$2"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "🔍 VERIFICACIONES PREVIAS"
    echo ""
    
    local checks_passed=0
    local checks_total=4
    local warnings=0
    
    # 1. Check Write Permissions
    echo -n "Verificando permisos de escritura... "
    local check_path="$target"
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target ]"; then
        check_path=$(dirname "$target")
    fi
    
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -w $check_path ]"; then
        print_error "✗ Sin permisos"
        echo -e "  ${YELLOW}Usuario: $VPS_USER${NC}"
        echo -e "  ${YELLOW}Ruta: $check_path${NC}"
        echo -e "\n¿Intentar corregir con sudo/chown? (s/n)"
        read -r fix_perm
        if [[ "$fix_perm" =~ ^[Ss]$ ]]; then
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo chown $VPS_USER $check_path || echo 'Fallo sudo'"
             if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -w $check_path ]"; then
                 print_error "No se pudo obtener permisos. Abortando."
                 return 1
             fi
             print_success "✓ Permisos corregidos"
             ((checks_passed++))
        else
            return 1
        fi
    else
        print_success "✓ Escritura permitida"
        ((checks_passed++))
    fi
    
    # 2. Check Disk Space
    echo -n "Verificando espacio en disco... "
    local free_space=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "df -m $check_path | tail -1 | awk '{print \$4}'")
    if [[ "$free_space" -lt 500 ]]; then
        print_warning "⚠ Solo ${free_space}MB disponibles"
        echo -e "  ${DIM}Se recomienda al menos 500 MB${NC}"
        ((warnings++))
        ((checks_passed++))
    else
        print_success "✓ ${free_space}MB disponibles"
        ((checks_passed++))
    fi
    
    # 3. Check SSH Keys Existence
    echo -n "Verificando llaves SSH... "
    local key_path=""
    
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f ~/.ssh/id_ed25519.pub ]"; then
        key_path="~/.ssh/id_ed25519.pub"
        print_success "✓ Ed25519 encontrada"
        ((checks_passed++))
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f ~/.ssh/id_rsa.pub ]"; then
        key_path="~/.ssh/id_rsa.pub"
        print_success "✓ RSA encontrada"
        ((checks_passed++))
    else
        print_warning "⚠ No encontrada"
        echo -e "  ${CYAN}Se generará una nueva${NC}"
        echo -e "\n¿Generar llave SSH (ed25519)? (s/n)"
        read -r gen_key
        if [[ "$gen_key" =~ ^[Ss]$ ]]; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ''" >/dev/null 2>&1
            key_path="~/.ssh/id_ed25519.pub"
            print_success "  ✓ Llave generada"
            ((checks_passed++))
        else
            print_error "Se requiere una llave SSH"
            return 1
        fi
    fi
    
    # AUTO-FIX: Known Hosts
    local repo_domain=$(echo "$repo" | sed -E 's/.*@([^:]+):.*/\1/' | sed -E 's/https?:\/\/([^\/]+).*/\1/')
    if [[ "$repo_domain" == *"."* ]]; then
         $ssh_cmd "${VPS_USER}@${VPS_IP}" "ssh-keyscan -H $repo_domain >> ~/.ssh/known_hosts 2>/dev/null"
    fi
    
    # 4. Check Git Connectivity
    echo -n "Verificando conectividad Git... "
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "git ls-remote $repo HEAD" >/dev/null 2>&1; then
        print_success "✓ Acceso confirmado"
        ((checks_passed++))
    else
        print_error "✗ Acceso denegado"
        echo -e "\n${RED}${BOLD}ERROR DE ACCESO${NC}"
        echo -e "${YELLOW}El VPS no tiene permisos para clonar este repositorio.${NC}"
        echo -e "\n${CYAN}La llave del servidor es:${NC}"
        print_separator
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "cat $key_path"
        print_separator
        
        local provider_url=""
        if [[ "$repo" == *"github.com"* ]]; then
             provider_url="GitHub → Repo Settings → Deploy Keys"
        elif [[ "$repo" == *"gitlab.com"* ]]; then
             provider_url="GitLab → Repo Settings → Deploy Keys"
        fi
        
        echo -e "\n${BOLD}Pasos:${NC}"
        echo -e "1. Copia la llave de arriba"
        echo -e "2. Ve a: ${CYAN}$provider_url${NC}"
        echo -e "3. Agrégala y marca 'Allow write access' si vas a hacer push"
        echo -e "\nPresiona ENTER cuando esté lista..."
        read -r
        
        # Retry
        echo -n "Reintentando... "
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "git ls-remote $repo HEAD" >/dev/null 2>&1; then
            print_success "✓ Acceso recuperado"
            ((checks_passed++))
        else
            print_error "✗ Sigue fallando"
            return 1
        fi
    fi
    
    # Summary
    echo ""
    print_separator
    if [[ $checks_passed -eq $checks_total ]]; then
        print_success "✅ Todas las verificaciones pasaron ($checks_passed/$checks_total)"
        if [[ $warnings -gt 0 ]]; then
            print_warning "⚠️  $warnings advertencia(s) detectada(s)"
        fi
    else
        print_error "Verificaciones incompletas: $checks_passed/$checks_total"
        return 1
    fi
    print_separator
    echo ""
    
    return 0
}

check_env_health() {
    local target="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_info "Verificando salud del entorno (.env & DB)..."
    
    # Check .env
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/.env ]" < /dev/null; then
        print_warning "No se encontró archivo config (.env)."
        echo -e "Acciones:\n1) Subir mi .env local\n2) Crear desde .env.example remoto (Recomendado)\n3) Crear archivo vacío\n4) Omitir"
        read -r env_op
        
        local env_created=false
        
        case $env_op in
            1) 
                local local_env="./.env"
                if [[ -f "$local_env" ]]; then
                    local scp_cmd=$(build_scp_cmd)
                    $scp_cmd "$local_env" "${VPS_USER}@${VPS_IP}:$target/.env"
                    print_success ".env local subido."
                    env_created=true
                else
                    print_error "No tienes .env local."
                fi
                ;;
            2)
                # Check if example exists first
                if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/.env.example ]" < /dev/null; then
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "cp $target/.env.example $target/.env" < /dev/null
                    print_success ".env creado desde ejemplo."
                    env_created=true
                else
                    print_error "No existe .env.example en el remoto."
                    echo -e "¿Quieres subir tu .env.example LOCAL como .env remoto? (s/n)"
                    read -r up_ex
                    if [[ "$up_ex" =~ ^[Ss]$ ]] && [[ -f "./.env.example" ]]; then
                        local scp_cmd=$(build_scp_cmd)
                        $scp_cmd "./.env.example" "${VPS_USER}@${VPS_IP}:$target/.env"
                        print_success ".env creado usando tu ejemplo local."
                        env_created=true
                    fi
                fi
                ;;
            3)
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "touch $target/.env" < /dev/null
                print_success ".env vacío creado."
                env_created=true
                ;;
        esac
        
        # --- INTERACTIVE CONFIGURATION WIZARD ---
        if [[ "$env_created" == "true" ]]; then
            print_header "🔧 CONFIGURACIÓN INTERACTIVA (.env)"
            echo -e "Vamos a llenar los datos importantes ahora mismo.\n"
            
            # Helper to set remote env var
            set_remote_var() {
                local key="$1"
                local val="$2"
                
                # ESCAPE FOR LOCAL SHELL EXPANSION (The "double check" fix)
                # We need to pass literal $ characters through the double-quoted SSH command string.
                # Only way is to backslash them in the local string first.
                local safe_val="${val//\\/\\\\}"   # Escape backslashes first
                safe_val="${safe_val//\$/\\\$}"    # Escape dollar signs (Keep them literal)
                safe_val="${safe_val//\"/\\\"}"    # Escape double quotes
                safe_val="${safe_val//\`/\\\`}"    # Escape backticks
                
                # Escape slashes for sed specifically (remote side)
                local sed_val=$(echo "$safe_val" | sed 's/\//\\\//g')
                
                # Check if key exists
                if $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -q '^${key}=' $target/.env" < /dev/null; then
                    # Replace (using sed with the doubled-escaped value)
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sed -i 's/^${key}=.*/${key}=${sed_val}/' $target/.env" < /dev/null
                else
                    # Append (using echo with the escaped value)
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "echo '${key}=${safe_val}' >> $target/.env" < /dev/null
                fi
            }
            
            # 1. APP URL
            echo -e -n "${YELLOW}Ingresa APP_URL (ej: https://misitio.com): ${NC}"
            read -r input_url
            if [[ -n "$input_url" ]]; then set_remote_var "APP_URL" "$input_url"; fi
            
            # 2. APP ENV
            echo -e -n "${YELLOW}Ingresa APP_ENV (production/local) [production]: ${NC}"
            read -r input_env
            set_remote_var "APP_ENV" "${input_env:-production}"
            set_remote_var "APP_DEBUG" "false"
            
            # 3. DATABASE
            echo -e "\n${BOLD}--- BASE DE DATOS ---${NC}"
            echo -e -n "${YELLOW}DB_HOST [127.0.0.1]: ${NC}"
            read -r db_host
            set_remote_var "DB_HOST" "${db_host:-127.0.0.1}"
            
            echo -e -n "${YELLOW}DB_DATABASE: ${NC}"
            read -r db_name
            if [[ -n "$db_name" ]]; then set_remote_var "DB_DATABASE" "$db_name"; fi
            
            echo -e -n "${YELLOW}DB_USERNAME: ${NC}"
            read -r db_user
            if [[ -n "$db_user" ]]; then set_remote_var "DB_USERNAME" "$db_user"; fi
            
            echo -e -n "${YELLOW}DB_PASSWORD: ${NC}"
            read -s db_pass
            echo ""
            if [[ -n "$db_pass" ]]; then set_remote_var "DB_PASSWORD" "$db_pass"; fi
            

            
            print_success "Configuración .env actualizada."
        fi
    fi
    
    # Check DB Connection (Laravel specific mostly, but useful generic)
    # We try to grab DB_HOST etc from the remote .env
    print_info "Probando conexión a Base de Datos (desde el VPS)..."
    
    # Extract vars remotely
    local db_check_script="
        if [ -f $target/.env ]; then
            # Use strict scoping to avoid polluting the shell, though this runs in a subshell via SSH anyway
            set -a
            # Source carefully, ignoring errors from comments/invalid lines if possible, 
            # but standard source is better than grep|xargs for quoted values
            . $target/.env >/dev/null 2>&1
            set +a
            
            # SQLite Check
            if [ \"\$DB_CONNECTION\" = \"sqlite\" ]; then
                # If DB_DATABASE is just a filename, assume database/filename
                DB_FILE=\"\$DB_DATABASE\"
                if [[ \"\$DB_FILE\" != /* ]]; then
                    DB_FILE=\"$target/database/\$DB_FILE\"
                fi
                
                if [ -f \"\$DB_FILE\" ]; then
                    exit 0
                else
                    echo \"SQLite file not found at: \$DB_FILE\" >&2
                    exit 5 # SQLite Missing
                fi
            fi
            
            # MySQL / PgSQL Check
            if [ -n \"\$DB_HOST\" ] && [ -n \"\$DB_USERNAME\" ]; then
                if command -v mysql >/dev/null; then
                     mysql -h \"\$DB_HOST\" -u \"\$DB_USERNAME\" -p\"\$DB_PASSWORD\" -e 'status' >/dev/null 2>&1
                elif command -v psql >/dev/null; then
                     PGPASSWORD=\"\$DB_PASSWORD\" psql -h \"\$DB_HOST\" -U \"\$DB_USERNAME\" -c '\l' >/dev/null 2>&1
                else
                     exit 2 # No client installed
                fi
            else
                exit 3 # No vars
            fi
        else
            exit 4 # No env
        fi
    "
    
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "$db_check_script"
    local db_status=$?
    
    if [[ $db_status -eq 0 ]]; then
        print_success "Conexión a BD exitosa."
    elif [[ $db_status -eq 2 ]]; then
        print_warning "No hay cliente MySQL/PgSQL instalado en el VPS, no se pudo probar."
    elif [[ $db_status -eq 3 ]]; then
        print_info "Variables de BD no encontradas en .env (Tal vez no usa BD)."
    elif [[ $db_status -eq 4 ]]; then
        print_info "Sin .env, saltando check de BD."
    elif [[ $db_status -eq 4 ]]; then
        print_info "Sin .env, saltando check de BD."
    elif [[ $db_status -eq 5 ]]; then
        print_error "Base de Datos SQLite no encontrada."
        print_info "Asegúrate de que 'DB_DATABASE' en .env apunte a un archivo válido (ruta absoluta o en database/)."
    else
        print_error "Falló la conexión a la Base de Datos definidia en .env"
        echo "¿Deseas lanzar el Asistente de Creación de BD? (s/n)"
        read -r create_db
        if [[ "$create_db" =~ ^[Ss]$ ]]; then
            create_db_wizard
        fi
    fi
}


detect_remote_target_interactive() {
    local ssh_cmd=$(build_ssh_cmd)
    DETECTED_TARGET=""

    echo -e "${BOLD}Selecciona el directorio del proyecto:${NC}"
    
    local target=""
    
    # 1. FAST TRACK: Panel Detection
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d /usr/local/cpanel ] || [ -d /usr/local/cwpsrv ]"; then
        print_info "✅ PANEL DETECTADO: cPanel / CWP"
        echo -e -n "${YELLOW}Ingresa el USUARIO de la cuenta (o ENTER para ver más opciones): ${NC}"
        read -r fast_user
        if [[ -n "$fast_user" ]]; then
            target="/home/$fast_user/public_html"
            print_success "Ruta seleccionada: $target"
        fi
        
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d /usr/local/psa ]"; then
        print_info "✅ PANEL DETECTADO: Plesk"
        echo -e -n "${YELLOW}Ingresa el DOMINIO del sitio (o ENTER para ver más opciones): ${NC}"
        read -r fast_domain
        if [[ -n "$fast_domain" ]]; then
             target="/var/www/vhosts/$fast_domain/httpdocs"
             print_success "Ruta seleccionada: $target"
        fi
    fi
    
    # If Fast Track worked, skip the menu
    if [[ -z "$target" ]]; then
        # ... Fallback to Menu ...
        local detected_paths=()
        local path_labels=()
        
        # Check default Laravel/Web
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d /var/www/html ]"; then
            detected_paths+=("/var/www/html")
            path_labels+=("Default Web Root (/var/www/html)")
        fi
        
        # SCAN FOR CUSTOM DOMAINS (Created by Architect)
        # We list directories in /var/www/ but exclude 'html' which is already added
        local raw_sites=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -1d /var/www/*/ 2>/dev/null")
        if [[ -n "$raw_sites" ]]; then
            while IFS= read -r site_path; do
                # Trim trailing slash
                site_path=${site_path%/}
                local site_name=$(basename "$site_path")
                
                # Skip html (already added) and generic system folders if any
                if [[ "$site_name" != "html" ]]; then
                    detected_paths+=("$site_path")
                    path_labels+=("Sitio: $site_name ($site_path)")
                fi
            done <<< "$raw_sites"
        fi

        # Check current user home
        local home_public="/home/$VPS_USER/public_html"
        if [[ "$VPS_USER" != "root" ]] && $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $home_public ]"; then
            detected_paths+=("$home_public")
            path_labels+=("Mi Home ($home_public)")
        fi
        
        local i=1
        for p in "${detected_paths[@]}"; do
            echo -e "${GREEN} $i)${NC} ${path_labels[$((i-1))]}"
            ((i++))
        done
        
        # Manual Presets
        echo -e "${YELLOW} $((i))) ${NC} Ruta Personalizada / Manual"
        local opt_manual=$i
        ((i++))
        
        echo -e "${YELLOW} $((i))) ${NC} Preset: CWP / cPanel (/home/USUARIO/public_html)"
        local opt_cpanel=$i
        ((i++))
        
        echo -e "${YELLOW} $((i))) ${NC} Preset: Plesk (/var/www/vhosts/DOMINIO/httpdocs)"
        local opt_plesk=$i
        
        echo -e "${RED} 0)${NC} Cancelar"
        
        read -r path_op

        if [[ "$path_op" == "0" ]]; then return 1; fi
        
        # Logic to handle choice
        if [[ "$path_op" =~ ^[0-9]+$ ]] && [ "$path_op" -le "${#detected_paths[@]}" ]; then
            # Chosen Smart Path or Token
            target="${detected_paths[$((path_op-1))]}"
        elif [[ "$path_op" == "$opt_manual" ]]; then
            echo "Ingresa la ruta absoluta en el servidor:"
            read -r target
        elif [[ "$path_op" == "$opt_cpanel" ]]; then
            echo "Usuario dueño de la cuenta (Owner):"
            read -r cp_user
            target="/home/$cp_user/public_html"
            print_info "Ruta construida: $target"
        elif [[ "$path_op" == "$opt_plesk" ]]; then
            echo "Dominio (ej: misitio.com):"
            read -r pl_domain
            target="/var/www/vhosts/$pl_domain/httpdocs"
            print_info "Ruta construida: $target"
        fi
    fi
    
    if [[ -z "$target" ]]; then return 1; fi
    
    DETECTED_TARGET="$target"
    return 0
}

git_deploy_wizard() {
    print_header "🚀 GIT DEPLOYER EXPERT (Smart Mode)"
    local ssh_cmd=$(build_ssh_cmd)
    
    # --- STEP 0: GIT PREREQUISITE CHECK ---
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v git >/dev/null"; then
        print_error "⚠️  Git no está instalado en el VPS."
        echo -e "${YELLOW}El despliegue requiere Git para clonar repositorios.${NC}"
        echo -e "¿Deseas instalar Git ahora? (s/n)"
        read -r install_git
        if [[ "$install_git" =~ ^[Ss]$ ]]; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get update >/dev/null && sudo apt-get install -y git"
            print_success "Git instalado correctamente."
        else
            print_error "No se puede continuar sin Git. Abortando despliegue."
            return 1
        fi
    fi
    
    # --- STEP 1: SMART TARGET DETECTION ---
    if ! detect_remote_target_interactive; then
        return
    fi
    
    local target="$DETECTED_TARGET"
    print_info "Destino: $target"
    
    # --- SMART REPO DETECTION ---
    local detected_repo=""
    
    # Check if target is already a git repo
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target/.git ]"; then
        # Fetch origin URL
        detected_repo=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "git -C $target remote get-url origin 2>/dev/null")
    fi
    
    if [[ -n "$detected_repo" ]]; then
        print_success "Repositorio detectado: $detected_repo"
        repo="$detected_repo"
        # Skip prompt but allow override if empty (rare)
    else
        echo "URL del Repositorio Git:"
        read -r repo
    fi
    
    # --- PROTOCOL CHECK (HTTPS vs SSH) ---
    if [[ "$repo" =~ ^https:// ]]; then
        print_warning "Detecté una URL HTTPS ($repo)."
        echo -e "${YELLOW}Las llaves SSH que configuramos NO funcionan con URLs HTTPS.${NC}"
        echo -e "¿Deseas convertirla al formato SSH (recomendado)? (s/n)"
        read -r conv_ssh
        if [[ "$conv_ssh" =~ ^[Ss]$ ]]; then
            # Convert https://github.com/user/repo.git -> git@github.com:user/repo.git
            local clean_url=${repo#https://}
            local domain=$(echo "$clean_url" | cut -d/ -f1)
            local path=$(echo "$clean_url" | cut -d/ -f2-)
            repo="git@${domain}:${path}"
            print_success "URL convertida a: $repo"
        else
            print_info "Continuando con HTTPS (Puede requerir Token/Password)..."
        fi
    fi
    
    # --- STEP 2: PRE-FLIGHT (Permisos, Espacio, SSH Keys) ---
    if ! run_pre_flight_checks "$target" "$repo"; then
        print_error "Pre-flight checks fallaron."
        return
    fi
    
    # --- SELECT MODE ---
    echo -e "${BOLD}Elige el Modo de Despliegue:${NC}"
    echo -e "${GREEN} 1)${NC} Sincronización Estándar (git pull directo en producción)"
    echo -e "${GREEN} 2)${NC} Despliegue Zero-Downtime (Releases con enlace simbólico) ${YELLOW}[PREMIUM]${NC}"
    echo -e -n "\n${YELLOW}Opción [1-2, default: 1]: ${NC}"
    read -r deploy_mode
    deploy_mode="${deploy_mode:-1}"
    
    if [[ "$deploy_mode" == "2" ]]; then
        deploy_zero_downtime "$target" "$repo"
        return $?
    fi
    
    # --- STEP 3: SYNC (Clone/Pull) ---
    print_header "📦 SINCRONIZANDO CÓDIGO"
    
    # Deployment tracking variables
    local deployment_start=$(date +%s)
    local ran_composer=false
    local ran_migrations=false
    local ran_npm=false
    local cleared_cache=false
    local current_branch=""
    
     # Maintenance mode check (Laravel)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/artisan ] && [ -f $target/vendor/autoload.php ]" < /dev/null; then
        print_info "Poniendo en modo mantenimiento..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "php $target/artisan config:clear > /dev/null 2>&1 || true" < /dev/null
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "php $target/artisan down --retry=5 || true" < /dev/null
    fi
    
    # FIX: Git Dubious Ownership
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "git config --global --add safe.directory $target 2>/dev/null || true"
    
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target/.git ]"; then
        # BRANCH SELECTION
        current_branch=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git branch --show-current 2>/dev/null")
        echo -e "${BOLD}Branch actual:${NC} ${CYAN}$current_branch${NC}"
        
        # List available branches
        local available_branches=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git branch -r 2>/dev/null | grep -v HEAD | sed 's/origin\///; s/^[[:space:]]*//'") 
        if [[ -n "$available_branches" ]]; then
            echo -e "\n${DIM}Branches disponibles:${NC}"
            local branch_array=()
            while IFS= read -r branch; do
                branch_array+=("$branch")
            done <<< "$available_branches"
            
            for i in "${!branch_array[@]}"; do
                echo "  $((i+1)). ${branch_array[$i]}"
            done
            
            echo -e "\n¿Cambiar de branch? (número, nombre o Enter para mantener $current_branch)"
            read -r new_branch
            
            if [[ -n "$new_branch" ]]; then
                # Check if input is a number
                if [[ "$new_branch" =~ ^[0-9]+$ ]]; then
                    local index=$((new_branch - 1))
                    if [[ $index -ge 0 && $index -lt ${#branch_array[@]} ]]; then
                        new_branch="${branch_array[$index]}"
                    fi
                fi
                
                # Only checkout if different from current
                if [[ "$new_branch" != "$current_branch" ]]; then
                    print_info "Cambiando a branch: $new_branch"
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git checkout $new_branch 2>/dev/null"
                    current_branch="$new_branch"
                else
                    print_info "Ya estás en branch: $current_branch"
                fi
            fi
        fi
        
        echo -e "\n${CYAN}Actualizando código...${NC}"
        
        # Capture full git pull output
        local pull_output=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git pull origin $current_branch 2>&1")
        local pull_status=$?
        
        if [[ $pull_status -eq 0 ]]; then
            echo "$pull_output" | grep -E 'file changed|Fast-forward|Already up to date|Updating' || echo "$pull_output"
            print_success "✓ Código actualizado"
        else
            # Git pull failed - show error and options
            print_error "✖ Git Pull falló"
            
            print_separator
            print_header "🔍 ERROR DETECTADO"
            echo -e "${DIM}$pull_output${NC}\n"
            
            # Analyze error type
            local error_type=""
            if echo "$pull_output" | grep -qE "would be overwritten|would be deleted"; then
                error_type="conflicts"
            elif echo "$pull_output" | grep -qE "Your local changes"; then
                error_type="uncommitted"
            elif echo "$pull_output" | grep -qE "Permission denied|Could not read"; then
                error_type="permission"
            elif echo "$pull_output" | grep -qE "Could not resolve host|Connection"; then
                error_type="connection"
            else
                error_type="unknown"
            fi
            
            print_separator
            print_header "🛠️  OPCIONES DE RECUPERACIÓN"
            
            case $error_type in
                conflicts|uncommitted)
                    echo -e "${BOLD}Tienes cambios locales que bloquean el pull.${NC}\n"
                    echo -e "${GREEN} 1)${NC} 🗑️  Descartar cambios locales ${DIM}(git reset --hard)${NC}"
                    echo -e "${GREEN} 2)${NC} 📦 Guardar cambios temporalmente ${DIM}(git stash)${NC}"
                    echo -e "${GREEN} 3)${NC} 🖥️  Ir a consola remota para resolver manualmente"
                    echo -e "${YELLOW} 0)${NC} ❌ Cancelar deploy\n"
                    ;;
                permission)
                    echo -e "${BOLD}Problema de permisos o SSH.${NC}\n"
                    echo -e "${GREEN} 1)${NC} 🔧 Reparar permisos del directorio"
                    echo -e "${GREEN} 2)${NC} 🖥️  Ir a consola remota para revisar"
                    echo -e "${YELLOW} 0)${NC} ❌ Cancelar deploy\n"
                    ;;
                connection)
                    echo -e "${BOLD}Problema de conexión a GitHub/GitLab.${NC}\n"
                    echo -e "${GREEN} 1)${NC} 🔄 Reintentar pull"
                    echo -e "${GREEN} 2)${NC} 🔑 Verificar llaves SSH (Opción 22)"
                    echo -e "${YELLOW} 0)${NC} ❌ Cancelar deploy\n"
                    ;;
                *)
                    echo -e "${GREEN} 1)${NC} 🔄 Reintentar pull"
                    echo -e "${GREEN} 2)${NC} 🖥️  Ir a consola remota para resolver manualmente"
                    echo -e "${YELLOW} 0)${NC} ❌ Cancelar deploy\n"
                    ;;
            esac
            
            echo -n "Opción: "
            read -r recovery_opt
            
            case $error_type in
                conflicts|uncommitted)
                    case $recovery_opt in
                        1)
                            print_info "Descartando cambios locales..."
                            $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git reset --hard origin/$current_branch"
                            print_info "Reintentando pull..."
                            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git pull origin $current_branch 2>&1"; then
                                print_success "✓ Pull exitoso tras reset"
                            else
                                print_error "Pull falló nuevamente"
                                return 1
                            fi
                            ;;
                        2)
                            print_info "Guardando cambios en stash..."
                            $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git stash"
                            print_info "Reintentando pull..."
                            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git pull origin $current_branch 2>&1"; then
                                print_success "✓ Pull exitoso. Cambios guardados en stash."
                                echo -e "${DIM}Recupera con: git stash pop${NC}"
                            else
                                print_error "Pull falló nuevamente"
                                return 1
                            fi
                            ;;
                        3)
                            print_info "Abriendo consola remota..."
                            echo -e "${CYAN}Resuelve el conflicto y escribe 'exit' cuando termines.${NC}"
                            $ssh_cmd -t "${VPS_USER}@${VPS_IP}" "cd $target && bash"
                            
                            echo -e "\n¿Continuar con el deploy? (s/n)"
                            read -r continue_deploy
                            [[ ! "$continue_deploy" =~ ^[Ss]$ ]] && return 1
                            ;;
                        0|*)
                            print_warning "Deploy cancelado"
                            return 1
                            ;;
                    esac
                    ;;
                permission)
                    case $recovery_opt in
                        1)
                            print_info "Reparando permisos..."
                            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo chown -R ${VPS_USER}:${VPS_USER} $target"
                            print_info "Reintentando..."
                            $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git pull origin $current_branch 2>&1" && print_success "✓ Pull exitoso" || return 1
                            ;;
                        2)
                            $ssh_cmd -t "${VPS_USER}@${VPS_IP}" "cd $target && bash"
                            ;;
                        0|*)
                            return 1
                            ;;
                    esac
                    ;;
                connection)
                    case $recovery_opt in
                        1)
                            print_info "Reintentando..."
                            sleep 2
                            $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git pull origin $current_branch 2>&1" && print_success "✓ Pull exitoso" || return 1
                            ;;
                        2)
                            print_info "Ejecuta: ${CYAN}./manager.sh${NC} → Opción 22"
                            return 1
                            ;;
                        0|*)
                            return 1
                            ;;
                    esac
                    ;;
                *)
                    case $recovery_opt in
                        1)
                            $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git pull origin $current_branch 2>&1" && print_success "✓ Pull exitoso" || return 1
                            ;;
                        2)
                            $ssh_cmd -t "${VPS_USER}@${VPS_IP}" "cd $target && bash"
                            ;;
                        0|*)
                            return 1
                            ;;
                    esac
                    ;;
            esac
        fi
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target ]"; then
        # Dir exists empty or non-git
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -z \"\$(ls -A $target)\" ]"; then
             echo -e "\n${CYAN}Clonando repositorio...${NC}"
             if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "git clone --progress $repo $target 2>&1 | grep -E 'Cloning|Receiving objects|Resolving deltas'"; then
                 print_error "Git Clone falló. Verifica que la llave SSH esté en GitHub/GitLab."
                 return 1
             fi
             print_success "✓ Repositorio clonado"
             current_branch="main"
        else
             print_warning "El directorio NO está vacío y NO es un repo."
             echo "¿Borrar contenido y clonar? (s/n)"
             read -r wipe
             if [[ "$wipe" =~ ^[Ss]$ ]]; then
                 print_info "Limpiando directorio..."
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo rm -rf $target/* $target/.[!.]*"
                 echo -e "\n${CYAN}Clonando repositorio...${NC}"
                 if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "git clone --progress $repo $target 2>&1 | grep -E 'Cloning|Receiving|Resolving'"; then
                     print_error "Git Clone falló tras limpiar."
                     return 1
                 fi
                 print_success "✓ Repositorio clonado"
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo chown -R ${VPS_USER}:www-data $target"
                 current_branch="main"
             else
                 print_error "No se puede desplegar en un directorio no vacío."
                 return 1
             fi
        fi
    else
        echo -e "\n${CYAN}Clonando repositorio...${NC}"
        if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "git clone --progress $repo $target 2>&1 | grep -E 'Cloning|Receiving objects|Resolving deltas'"; then
             print_error "Git Clone falló. Verifica la URL y las Llaves SSH."
             return 1
        fi
        print_success "✓ Repositorio clonado"
        current_branch="main"
    fi
    
    # Verify Content
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -z \"\$(ls -A $target)\" ]"; then
        print_error "🚨 ALERTA CRÍTICA: La carpeta sigue vacía tras el clonado."
        print_info "Esto suele pasar si Git falló silenciosamente o no se bajaron archivos."
        return 1
    fi
    
    # --- STEP 4: HEALTH (.env) ---
    check_env_health "$target"
    
    # --- STEP 5: BUILD & OPTIMIZE (Detect & Confirm) ---
    print_header "🏗️  CONSTRUCCIÓN Y OPTIMIZACIÓN"
    
    # Composer / Laravel
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/composer.json ]"; then
        print_info "📦 Se detectó un proyecto PHP/Composer."
        
        # --- SMART PHP DETECTION ---
        # Detect highest available PHP version (prefer 8.3 -> 8.2 -> 8.1 -> 8.0)
        local php_bin="php"
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v php8.3 >/dev/null"; then php_bin="php8.3";
        elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v php8.2 >/dev/null"; then php_bin="php8.2";
        elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v php8.1 >/dev/null"; then php_bin="php8.1";
        fi
        
        print_info "Usando PHP Binary: $php_bin"
        
        echo -e "¿Ejecutar 'composer install' y optimizaciones? (s/n)"
        read -r run_composer
        
        if [[ "$run_composer" =~ ^[Ss]$ ]]; then
            # 1. Check if Composer exists
            if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v composer >/dev/null"; then
                print_warning "Composer no está instalado."
                echo -e "¿Instalar Composer globalmente ahora? (s/n)"
                read -r inst_comp
                if [[ "$inst_comp" =~ ^[Ss]$ ]]; then
                     install_composer_atomic
                else
                     print_error "Se requiere Composer para continuar."
                     return 1
                fi
            fi
            
            # 2. Run Install (Simplified)
            # We use 'composer' directly which uses the default CLI PHP.
            # If explicit PHP version is needed, it's safer to configure it via update-alternatives or similar,
            # rather than forcing "php8.2 /usr/bin/composer" which fails if composer is a wrapper script.
            print_info "Ejecutando Composer Install..."
            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && composer install --no-dev --optimize-autoloader 2>&1 | tail -10"; then
                ran_composer=true
                print_success "✓ Dependencias instaladas"
            else
                print_error "Composer install falló"
                echo "¿Continuar de todos modos? (s/n)"
                read -r cont
                [[ ! "$cont" =~ ^[Ss]$ ]] && return 1
            fi
        fi
    fi

    # Laravel Migrations & Cache (Independent of Composer Install)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/artisan ]"; then
         # Check if APP_KEY is empty in .env before asking
         if $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -q '^APP_KEY=$' $target/.env || ! grep -q '^APP_KEY=' $target/.env"; then
             print_info "APP_KEY no detectada o vacía."
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan key:generate"
             print_success "Key generada."
         fi
         
         echo -e "🟢 Laravel detectado."
         echo -e "¿Ejecutar migraciones y optimización? [Y/n] (Enter = Sí)"
         read -r run_laravel
         
         # Default to Yes if empty
         if [[ -z "$run_laravel" ]]; then run_laravel="Y"; fi
         
         if [[ "$run_laravel" =~ ^[YySs]$ ]]; then
             if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan migrate --force"; then
                 print_warning "⚠️  Las migraciones fallaron. Esto puede ocurrir si la base de datos no existe en el VPS."
                 echo -e "¿Deseas ejecutar el asistente para crear la Base de Datos y su Usuario ahora mismo? (s/n)"
                 read -r db_now
                 if [[ "$db_now" =~ ^[Ss]$ ]]; then
                     create_db_wizard
                     print_info "Reintentando las migraciones..."
                     if $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan migrate --force"; then
                         print_success "✓ Migraciones completadas exitosamente tras crear la base de datos."
                     else
                         print_error "Las migraciones volvieron a fallar."
                     fi
                 fi
             fi
             ran_migrations=true
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan config:cache && $php_bin artisan route:cache && $php_bin artisan view:cache"
             cleared_cache=true
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "chmod -R 775 $target/storage 2>/dev/null || true"
         else
             print_info "Saltando migraciones."
         fi
         
         # Seeding (Optional)
         echo -e "¿Ejecutar Seeds? (php artisan db:seed) [y/N]"
         read -r run_seeds
         if [[ "$run_seeds" =~ ^[YySs]$ ]]; then
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan db:seed --force"
             print_success "Seeds ejecutados."
         fi
    fi
    
    # Node / NPM
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/package.json ]"; then
        print_info "🟢 Se detectó un proyecto Node.js."
        
        # Check if 'build' script exists by reading package.json directly
        local has_build=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -c '\"build\"' $target/package.json" 2>/dev/null || echo "0")
        has_build=${has_build//[^0-9]/}  # Remove non-numeric chars
        
        local npm_question="¿Ejecutar 'npm install'?"
        if [[ "$has_build" -gt 0 ]]; then
            npm_question="¿Ejecutar 'npm install' y 'npm run build'? (s/n)"
        else
            npm_question="¿Ejecutar 'npm install'? (s/n) ${DIM}[No hay script 'build']${NC}"
        fi
        
        echo -e "$npm_question"
        read -r run_npm_answer
        if [[ "$run_npm_answer" =~ ^[Ss]$ ]]; then
            # 1. Prepare Environment (Load NVM if exists)
            # NVM isn't loaded in non-interactive shells by default, so we force-load it.
            local load_nvm="export NVM_DIR=\"\$HOME/.nvm\" && [ -s \"\$NVM_DIR/nvm.sh\" ] && \. \"\$NVM_DIR/nvm.sh\""
            
            # 2. Check NPM Availability
            if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "$load_nvm && command -v npm >/dev/null"; then
                 print_warning "NPM no encontrado."
                 echo -e "¿Instalar NVM + Node LTS ahora? (s/n)"
                 read -r inst_node
                 if [[ "$inst_node" =~ ^[Ss]$ ]]; then
                      install_nvm_atomic
                 else
                      print_error "Se requiere Node/NPM para continuar."
                      # Non-fatal return, maybe they want to skip build
                 fi
            fi
            
            # 3. Execute Build (With NVM Loaded)
            print_info "Instalando dependencias NPM..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "$load_nvm && chmod -R +x $target/node_modules/.bin 2>/dev/null || true"
            
            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "$load_nvm && cd $target && npm install 2>&1 | tail -5"; then
                ran_npm=true
                
                if [[ "$has_build" -gt 0 ]]; then
                    print_info "Ejecutando build..."
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "$load_nvm && cd $target && npm run build 2>&1 | tail -5"
                fi
            else
                print_warning "npm install tuvo problemas"
            fi
        fi
    fi
    
    # Bring Back Up
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/artisan ] && php $target/artisan up || true"
    
    # Calculate deployment time
    local deployment_end=$(date +%s)
    local deployment_time=$((deployment_end - deployment_start))
    
    # --- POST-DEPLOY SUMMARY ---
    print_separator
    print_header "📊 RESUMEN DEL DESPLIEGUE"
    
    echo -e "${BOLD}Repositorio:${NC} ${DIM}$(basename "$repo" .git)${NC}"
    echo -e "${BOLD}Branch:${NC} ${CYAN}${current_branch:-main}${NC}"
    echo -e "${BOLD}Destino:${NC} ${DIM}$target${NC}"
    echo -e "${BOLD}Tiempo:${NC} ${deployment_time}s"
    
    echo -e "\n${BOLD}Acciones ejecutadas:${NC}"
    [[ "$ran_composer" == "true" ]] && echo -e "  ${GREEN}✓${NC} Composer install"
    [[ "$ran_migrations" == "true" ]] && echo -e "  ${GREEN}✓${NC} Migraciones de BD"
    [[ "$cleared_cache" == "true" ]] && echo -e "  ${GREEN}✓${NC} Cache limpiado"
    [[ "$ran_npm" == "true" ]] && echo -e "  ${GREEN}✓${NC} NPM install/build"
    
    # Try to detect site URL from VHost configs
    local site_url=""
    local domain_name=$(basename "$target")
    
    # Check nginx
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f /etc/nginx/sites-available/$domain_name ]"; then
        site_url=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -m1 'server_name' /etc/nginx/sites-available/$domain_name | awk '{for(i=2;i<=NF;i++){if(\$i!=\";\" && \$i!=\"_\"){print \$i; break}}}' | tr -d ';'")
    # Check apache
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f /etc/apache2/sites-available/$domain_name.conf ]"; then
        site_url=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -m1 'ServerName' /etc/apache2/sites-available/$domain_name.conf | awk '{print \$2}' | tr -d ';'")
    fi
    
    # Clean up placeholder patterns
    if [[ "$site_url" =~ \{|\} ]] || [[ "$site_url" == "_" ]] || [[ -z "$site_url" ]]; then
        # Could not detect valid URL, show domain name from path
        echo -e "\n🌐 ${BOLD}Sitio:${NC} ${CYAN}$domain_name${NC} ${DIM}(verifica tu config de nginx/apache)${NC}"
    else
        echo -e "\n🌐 ${BOLD}Sitio:${NC} ${CYAN}https://$site_url${NC}"
    fi
    
    print_separator
    
    # Next steps
    show_next_steps \
        "Verificar el sitio${site_url:+ en: ${CYAN}https://$site_url${NC}}" \
        "Ver logs: ${DIM}tail -f $target/storage/logs/laravel.log${NC}" \
        "Gestionar sitio: Menú → Opción 10"
    
    log_activity "Despliegue exitoso: $target ($current_branch)"
}

# Reusable helper used by both Workspace Setup (Local) and Git Menu (Remote)
ensure_git_ssh_access() {
    local key_path="$1"
    local context="$2" # "local" or "remote"
    
    # 1. Check Connectivity First
    if ssh -T git@github.com 2>&1 | grep -q "successfully authenticated"; then
        print_success "Conexión SSH con GitHub verificada ($context). ✅"
        return 0
    fi
 
    print_warning "No se detectó acceso SSH a GitHub en este entorno ($context)."
    
    # 2. Key Discovery
    local pub_file=""
    local priv_file=""
    
    if [[ -f "${key_path}.pub" ]]; then
        pub_file="${key_path}.pub"
        priv_file="${key_path}"
    elif [[ -f "$HOME/.ssh/id_rsa.pub" ]]; then
        pub_file="$HOME/.ssh/id_rsa.pub"
        priv_file="$HOME/.ssh/id_rsa"
    elif [[ -f "$HOME/.ssh/id_ed25519.pub" ]]; then
         pub_file="$HOME/.ssh/id_ed25519.pub"
         priv_file="$HOME/.ssh/id_ed25519"
    fi
    
    # 3. Generate if missing
    if [[ -z "$pub_file" ]]; then
         echo -e "¿Generar nueva llave SSH (Ed25519)? (s/n)"
         read -r gen_op
         if [[ "$gen_op" =~ ^[Ss]$ ]]; then
             ssh-keygen -t ed25519 -f "$key_path" -N "" >/dev/null 2>&1
             pub_file="${key_path}.pub"
             priv_file="${key_path}"
             print_success "Llave generada."
         else
             return 1
         fi
    fi
    
    # 4. SSH AGENT MAGIC (The requested feature)
    if [[ -z "$SSH_AUTH_SOCK" ]]; then
        print_info "Iniciando SSH Agent..."
        eval "$(ssh-agent -s)" >/dev/null
    fi
    
    # Check if key is already added
    if ! ssh-add -l | grep -q "$(ssh-keygen -lf "$pub_file" | awk '{print $2}')"; then
        print_info "Añadiendo llave al SSH Agent..."
        if [[ "$(get_local_os)" == "mac" ]]; then
             ssh-add --apple-use-keychain "$priv_file" 2>/dev/null || ssh-add "$priv_file"
        else
             ssh-add "$priv_file"
        fi
    fi
    
    # 5. Show Instructions (Copy to GitHub)
    print_separator
    echo -e "${BOLD}ACCIÓN REQUERIDA (Pegar en GitHub):${NC}"
    echo -e "${CYAN}----------------------------------------------------------------${NC}"
    cat "$pub_file"
    echo -e "${CYAN}----------------------------------------------------------------${NC}"
    
    if [[ "$(get_local_os)" == "mac" ]] && command -v pbcopy >/dev/null; then
        pbcopy < "$pub_file"
        print_success "¡Copiada al portapapeles! (Cmd+V)"
    elif [[ "$(get_local_os)" == "win" ]]; then
        cat "$pub_file" | clip
        print_success "¡Copiada al portapapeles! (Windows Clip)"
    elif [[ "$(get_local_os)" == "linux" ]]; then
        if command -v xclip >/dev/null; then
            xclip -selection clipboard < "$pub_file"
            print_success "¡Copiada al portapapeles! (xclip)"
        elif command -v xsel >/dev/null; then
            xsel --clipboard < "$pub_file"
            print_success "¡Copiada al portapapeles! (xsel)"
        else
            print_warning "No se encontró 'xclip' o 'xsel'. Por favor selecciona y copia manualmente."
        fi
    fi
    
    echo -e "\n1. Ve a https://github.com/settings/ssh/new (Usuario) o Settings -> Deploy Keys (Repo)"
    echo -e "2. Pega la llave y guarda."
    
    echo -e "\n${YELLOW}${BOLD}¿Te dice 'Key is already in use'?${NC}"
    echo -e "${CYAN}¡Eso es BUENO! Significa que esta llave ya está registrada en tu cuenta o en otro repo."
    echo -e "No necesitas agregarla de nuevo. Solo presiona ENTER para verificar.${NC}"
    
    echo -e "\n3. Presiona ENTER aquí para verificar..."
    read -r
    
    # 5. Retry Verification
    if ssh -T git@github.com 2>&1 | grep -q "successfully authenticated"; then
        print_success "¡Conexión Exitosa!"
    else
        print_warning "Aún no se detecta acceso. Verifica manualmente."
    fi
}

manage_git_keys() {
    print_header "🔑 GESTIÓN DE LLAVES VPS ➡️ GITHUB"
    echo -e "Esta herramienta configura la identidad del SERVIDOR REMOTO."
    echo -e "Esto permite que el VPS (${VPS_IP}) clone tus repositorios.\n"
    
    local ssh_cmd=$(build_ssh_cmd)
    
    # 0. ENSURE KNOWN HOSTS (Critical for first connection)
    print_info "Actualizando known_hosts (evita error de verificación)..."
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ssh-keyscan -H github.com >> ~/.ssh/known_hosts 2>/dev/null"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ssh-keyscan -H gitlab.com >> ~/.ssh/known_hosts 2>/dev/null"
    
    # 1. Check Connectivity From VPS
    print_info "Probando acceso actual desde el VPS..."
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "ssh -T git@github.com" 2>&1 | grep -q "successfully authenticated"; then
        print_success "✅ El VPS ya tiene acceso autorizado a GitHub."
        echo -e "¿Deseas ver la llave pública de todos modos? (s/n)"
        read -r show_anyway
        if [[ ! "$show_anyway" =~ ^[Ss]$ ]]; then
            return
        fi
    else
        print_warning "El VPS aún NO tiene acceso a GitHub."
    fi
    
    # 2. Check/Generate Keys on VPS
    local remote_key="~/.ssh/id_ed25519"
    local remote_pub="~/.ssh/id_ed25519.pub"
    
    # Check if exists
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $remote_pub ]"; then
        # Check RSA fallback
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f ~/.ssh/id_rsa.pub ]"; then
            remote_key="~/.ssh/id_rsa"
            remote_pub="~/.ssh/id_rsa.pub"
            print_info "Se encontró llave RSA antigua."
        else
            echo -e "No se encontraron llaves en el VPS. ¿Generar nueva llave Ed25519? (s/n)"
            read -r gen_chk
            if [[ "$gen_chk" =~ ^[Ss]$ ]]; then
                print_info "Generando..."
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ''"
                print_success "Llave generada en el VPS."
            else
                return
            fi
        fi
    fi
    
    # 3. Display Key
    print_separator
    echo -e "${BOLD}ACCIÓN REQUERIDA:${NC}"
    echo -e "Copia ESTA llave y agrégala a tus Deploy Keys en GitHub/GitLab:"
    echo -e "${CYAN}----------------------------------------------------------------${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "cat $remote_pub"
    echo -e "${CYAN}----------------------------------------------------------------${NC}"
    
    # 4. Verify loop
    echo -e "\n1. Pégala en GitHub (Settings -> Deploy Keys)."
    echo -e "2. Presiona ENTER para probar conexión general..."
    read -r
    
    # 4. Auth Check (General)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "ssh -T git@github.com" 2>&1 | grep -q "successfully authenticated"; then
         print_success "🎉 ¡Autenticación Exitosa! GitHub reconoce tu llave."
    else
         print_error "GitHub no autenticó la llave. Verifica que la hayas copiado completa."
    fi

    # 5. Repo Specific Check (The "10.2" Request)
    print_separator
    echo -e "${BOLD}¿Deseas verificar acceso a un repositorio específico? (s/n)${NC}"
    echo -e "(Útil para chequear permisos de lectura en credenciales nuevas)"
    read -r check_repo
    
    if [[ "$check_repo" =~ ^[Ss]$ ]]; then
        echo -e "Ingresa la URL del repositorio:"
        read -r repo
        
        # --- PROTOCOL CHECK (HTTPS vs SSH) ---
        if [[ "$repo" =~ ^https:// ]]; then
            print_warning "Detecté una URL HTTPS ($repo)."
            echo -e "${YELLOW}Las llaves SSH no funcionan con HTTPS.${NC}"
            echo -e "¿Convertir a SSH (recomendado)? (s/n)"
            read -r conv_ssh
            if [[ "$conv_ssh" =~ ^[Ss]$ ]]; then
                 local clean_url=${repo#https://}
                 local domain=$(echo "$clean_url" | cut -d/ -f1)
                 local path=$(echo "$clean_url" | cut -d/ -f2-)
                 repo="git@${domain}:${path}"
                 print_success "Usando: $repo"
            fi
        fi
        
        print_info "Verificando acceso a $repo..."
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "git ls-remote $repo HEAD" >/dev/null 2>&1; then
            print_success "✅ ¡Acceso CONFIRMADO al repositorio!"
        else
            print_error "❌ Acceso DENEGADO al repositorio."
            echo -e "Asegúrate de haber agregado la llave al repo (Deploy Keys) o a tu cuenta."
        fi
    fi
}

upload_file() {
    print_header "SUBIR ARCHIVO"
    echo "Ruta local:"
    read -r local_file
    echo "Ruta remota:"
    read -r remote_path
    
    local scp_cmd=$(build_scp_cmd)
    $scp_cmd "$local_file" "${VPS_USER}@${VPS_IP}:$remote_path"
    print_success "Subido."
}

download_file() {
    print_header "DESCARGAR ARCHIVO"
    echo "Ruta remota:"
    read -r remote_file
    local filename=$(basename "$remote_file")
    local scp_cmd=$(build_scp_cmd)
    $scp_cmd "${VPS_USER}@${VPS_IP}:$remote_file" "${LOCAL_DOWNLOAD_PATH}/$filename"
    print_success "Descargado a ${LOCAL_DOWNLOAD_PATH}/$filename"
}

remote_console_wizard() {
    print_header "🎮 REMOTE CONSOLE & ARTISAN"
    local ssh_cmd=$(build_ssh_cmd)
    
    # 1. Target Detection (Reused)
    if ! detect_remote_target_interactive; then
        return
    fi
    local target="$DETECTED_TARGET"
    print_info "Directorio de trabajo: $target"
    
    # 2. Project Detection
    local project_type="generic"
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/artisan ]"; then
        project_type="laravel"
        print_success "Proyecto Laravel detectado."
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/package.json ]"; then
        project_type="node"
        print_success "Proyecto Node.js detectado."
    fi
    
    while true; do
        echo -e "\n${BOLD}--- MENÚ DE COMANDOS ---${NC}"
        
        if [[ "$project_type" == "laravel" ]]; then
            echo -e "${GREEN} 1)${NC} 🌱 Run Seeds (db:seed)"
            echo -e "${GREEN} 2)${NC} 🔄 Migrate (migrate --force)"
            echo -e "${GREEN} 3)${NC} 🧹 Optimize Clear (Cache/Config/Route)"
            echo -e "${GREEN} 4)${NC} 🏃 Queue Restart"
            echo -e "${GREEN} 5)${NC} 💡 Custom Artisan Command"
            echo -e "${GREEN} 6)${NC} 🐚 Custom Shell Command"
            echo -e "${CYAN} 99)${NC} 📝 Ver/Editar .env"
        elif [[ "$project_type" == "node" ]]; then
            echo -e "${GREEN} 1)${NC} 📦 NPM Install"
            echo -e "${GREEN} 2)${NC} 🏗️  NPM Build"
            echo -e "${GREEN} 3)${NC} 🐚 Custom Shell Command"
            echo -e "${CYAN} 99)${NC} 📝 Ver/Editar .env"
        else
            echo -e "${GREEN} 1)${NC} 🐚 Run Shell Command"
            echo -e "${CYAN} 99)${NC} 📝 Ver/Editar .env"
        fi
        
        echo -e "${RED} 0)${NC} Salir"
        
        echo -e -n "${YELLOW}Opción: ${NC}"
        read -r op
        
        if [[ "$op" == "0" ]]; then return; fi
        
        # Shared Options
        if [[ "$op" == "99" ]]; then
            env_editor_manager "$target"
            echo -e "\n${BOLD}[Enter para continuar]${NC}"
            read -r
            continue
        fi
        
        # PHP Binary Helper for Laravel
        local php_bin="php"
        if [[ "$project_type" == "laravel" ]]; then
            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v php8.3 >/dev/null"; then php_bin="php8.3";
            elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v php8.2 >/dev/null"; then php_bin="php8.2";
            elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v php8.1 >/dev/null"; then php_bin="php8.1";
            fi
        fi
        
        if [[ "$project_type" == "laravel" ]]; then
            case $op in
                1) 
                    print_info "Verificando configuración de BD (.env):"
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -E '^DB_(HOST|DATABASE|USERNAME)' $target/.env"
                    echo -e "\n¿Ejecutar seeds? (Esto insertará datos) (s/n)"
                    read -r conf
                    [[ "$conf" =~ ^[Ss]$ ]] && $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan db:seed --force -v"
                    ;;
                2) $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan migrate --force";;
                3) $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan optimize:clear";;
                4) $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan queue:restart";;
                5) 
                   echo "Comando (sin 'php artisan', ej: route:list):"
                   read -r cmd
                   $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan $cmd"
                   ;;
                6)
                   echo "Comando Shell:"
                   read -r cmd
                   $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $cmd"
                   ;;
            esac
        elif [[ "$project_type" == "node" ]]; then
             case $op in
                1) $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && npm install";;
                2) $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && npm run build";;
                3)
                   echo "Comando Shell:"
                   read -r cmd
                   $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $cmd"
                   ;;
            esac
        else
             case $op in
                1)
                   echo "Comando Shell:"
                   read -r cmd
                   $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $cmd"
                   ;;
            esac
        fi
        
        echo -e "\n${BOLD}[Enter para continuar]${NC}"
        read -r
    done
}

#===============================================================================
# ZERO-DOWNTIME DEPLOYMENT (NEW FEATURE)
#===============================================================================
deploy_zero_downtime() {
    local target="$1"
    local repo="$2"
    
    print_header "🚀 DEPLOY ZERO-DOWNTIME (Symlink Pattern)"
    
    local release_name=$(date +%Y%m%d_%H%M%S)
    local release_path="$target/releases/$release_name"
    local shared_path="$target/shared"
    
    print_info "Preparando nuevo release en: $release_path"
    
    # Crear carpetas base remotas si no existen
    remote_exec "mkdir -p $target/releases $shared_path"
    
    # Clonar repositorio directo en el directorio del release nuevo
    print_info "Clonando repositorio..."
    if ! remote_exec "git clone --depth 1 $repo $release_path"; then
        print_error "Fallo al clonar repositorio."
        return 1
    fi
    
    # Enlazar archivos persistentes (.env & storage)
    print_info "Enlazando recursos compartidos persistentes..."
    # Si no existe .env en el shared, crear un template básico
    remote_exec "if [ ! -f $target/.env ]; then touch $target/.env; fi"
    
    # Vincular .env al release
    remote_exec "ln -sf $target/.env $release_path/.env"
    
    # Vincular almacenamiento persistente si es Laravel
    if remote_exec "[ -f $release_path/artisan ]" "false" "true"; then
        print_info "Estructura Laravel detectada. Configurando shared storage..."
        remote_exec "mkdir -p $shared_path/storage/app/public $shared_path/storage/framework/cache $shared_path/storage/framework/sessions $shared_path/storage/framework/views $shared_path/storage/logs"
        remote_exec "rm -rf $release_path/storage && ln -sf $shared_path/storage $release_path/storage"
    fi
    
    # Instalar dependencias Composer
    if remote_exec "[ -f $release_path/composer.json ]" "false" "true"; then
        print_info "Instalando dependencias de Composer..."
        remote_exec "cd $release_path && composer install --no-dev --optimize-autoloader"
    fi
    
    # Compilar assets frontend (Node/Vue)
    if remote_exec "[ -f $release_path/package.json ]" "false" "true"; then
        print_info "Instalando dependencias NPM y compilando assets frontend..."
        remote_exec "cd $release_path && npm install && npm run build"
    fi
    
    # Correr migraciones si es Laravel
    if remote_exec "[ -f $release_path/artisan ]" "false" "true"; then
        print_info "Corriendo migraciones en base de datos..."
        if ! remote_exec "cd $release_path && php artisan migrate --force"; then
            print_warning "⚠️  Las migraciones fallaron. Esto puede ocurrir si la base de datos no existe en el VPS."
            echo -e "¿Deseas ejecutar el asistente para crear la Base de Datos y su Usuario ahora mismo? (s/n)"
            read -r db_now
            if [[ "$db_now" =~ ^[Ss]$ ]]; then
                create_db_wizard
                print_info "Reintentando las migraciones..."
                if remote_exec "cd $release_path && php artisan migrate --force"; then
                    print_success "✓ Migraciones completadas exitosamente tras crear la base de datos."
                else
                    print_error "Las migraciones volvieron a fallar."
                fi
            fi
        fi
    fi
    
    # Intercambio atómico
    print_info "Activando nuevo release (Intercambio Atómico)..."
    remote_exec "ln -sfn $release_path $target/current"
    
    # Limpieza de versiones antiguas (Mantener solo las últimas 5)
    print_info "Limpiando releases antiguos (manteniendo los últimos 5)..."
    remote_exec "cd $target/releases && ls -t | tail -n +6 | xargs rm -rf 2>/dev/null || true"
    
    print_success "✓ Despliegue Zero-Downtime completado exitosamente!"
    
    show_next_steps \
        "Asegúrate de que tu servidor web (Nginx/Apache) apunte a: $target/current (o $target/current/public para Laravel/Symfony)" \
        "Tus archivos subidos por usuarios residen en: $shared_path/storage" \
        "El .env maestro reside en: $target/.env"
}
