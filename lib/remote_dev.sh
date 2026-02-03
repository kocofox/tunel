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
    
    print_header "✈️  PRE-FLIGHT CHECKS (Verificaciones Previas)"
    
    # 1. Check Write Permissions
    print_info "1. Verificando permisos de escritura..."
    # Check parent dir if target doesn't exist
    local check_path="$target"
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target ]"; then
        check_path=$(dirname "$target")
    fi
    
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -w $check_path ]"; then
        print_error "NO tienes permisos de escritura en: $check_path"
        print_info "Usuario actual: $VPS_USER"
        echo -e "¿Intentar corregir con sudo/chown? (s/n)"
        read -r fix_perm
        if [[ "$fix_perm" =~ ^[Ss]$ ]]; then
             # Try to chown the parent folder to the current user (bold move, but asked for)
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo chown $VPS_USER $check_path || echo 'Fallo sudo'"
             # Re-check
             if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -w $check_path ]"; then
                 print_error "No se pudo obtener permisos. Abortando."
                 return 1
             fi
             print_success "Permisos corregidos."
        else
            return 1
        fi
    else
        print_success "Permisos OK."
    fi
    
    # 2. Check Disk Space
    print_info "2. Verificando espacio en disco..."
    local free_space=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "df -m $check_path | tail -1 | awk '{print \$4}'")
    if [[ "$free_space" -lt 500 ]]; then
        print_warning "Espacio bajo en disco: ${free_space}MB disponibles. (Recomendado: >500MB)"
        echo -e "¿Continuar de todos modos? (s/n)"
        read -r cont
        [[ ! "$cont" =~ ^[Ss]$ ]] && return 1
    else
        print_success "Espacio OK (${free_space}MB libres)."
    fi
    
    # 3. Git Connectivity
    print_info "3. Verificando acceso a Git (SSH Keys)..."
    


    # helper to find key
    local pub_key=""
    local key_type=""
    
    # Try to find existing pub key
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f ~/.ssh/id_ed25519.pub ]"; then
        key_path="~/.ssh/id_ed25519.pub"
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f ~/.ssh/id_rsa.pub ]"; then
        key_path="~/.ssh/id_rsa.pub"
    else
        # ... generation logic unchanged ...
        print_warning "No se encontró ninguna llave SSH pública en el VPS."
        echo -e "¿Deseas generar una nueva llave de despliegue ahora? (s/n)"
        read -r gen_key
        if [[ "$gen_key" =~ ^[Ss]$ ]]; then
            print_info "Generando llave SSH (ed25519)..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ''"
            key_path="~/.ssh/id_ed25519.pub"
        else
            print_error "Se requiere una llave SSH para clonar repositorios privados."
            return 1
        fi
    fi
    
    # AUTO-FIX: Known Hosts (The "yes/no" prompt killer)
    # Extract domain from repo url (git@github.com:user/repo or https://github.com/...)
    local repo_domain=$(echo "$repo" | sed -E 's/.*@([^:]+):.*/\1/' | sed -E 's/https?:\/\/([^\/]+).*/\1/')
    
    # Run keyscan if domain is valid (simple check)
    if [[ "$repo_domain" == *"."* ]]; then
         # We silence errors in case keyscan fails or is missing, but it usually fixes the 'Host verification' stall
         $ssh_cmd "${VPS_USER}@${VPS_IP}" "ssh-keyscan -H $repo_domain >> ~/.ssh/known_hosts 2>/dev/null"
    fi

    # Try ls-remote logic
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "git ls-remote $repo HEAD" >/dev/null 2>&1; then
        print_success "Acceso al repositorio OK."
    else
        echo -e "\n${RED}${BOLD}🛑 ERROR DE ACCESO GIT DESDE EL SERVIDOR${NC}"
        echo -e "${YELLOW}El VPS (${VPS_IP}) intentó clonar, pero GitHub/GitLab lo rechazó.${NC}"
        echo -e "Esto es normal si es la primera vez que este servidor accede al repo."
        echo -e "\n${CYAN}IMPORTANTE: La llave de abajo es del SERVIDOR, NO es tu llave local.${NC}"
        echo -e "Aunque tú tengas acceso desde tu PC, ${BOLD}el VPS necesita su propio permiso.${BOLD}"
        
        # Determine provider for better help
        local provider_url=""
        if [[ "$repo" == *"github.com"* ]]; then
             provider_url="GitHub -> Repo Settings -> Deploy Keys -> Add Deploy Key"
        elif [[ "$repo" == *"gitlab.com"* ]]; then
             provider_url="GitLab -> Repo Settings -> Repository -> Deploy Keys"
        fi
        
        echo -e "\n${BOLD}ACCIÓN REQUERIDA:${NC}"
        echo -e "1. Copia ESTA llave (enterita):"
        print_separator
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "cat $key_path"
        print_separator
        
        echo -e "2. Ve a: $provider_url"
        echo -e "3. Pégala y guarda (título sugerido: VPS Producción)."
        
        echo -e "\nPresiona ENTER cuando lo hayas hecho para reintentar (o Ctrl+C para salir)..."
        read -r
        
        # Retry once
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "git ls-remote $repo HEAD" >/dev/null 2>&1; then
            print_success "Acceso recuperado."
        else
            print_error "Sigue fallando. Verifica manualmente."
            return 1
        fi
    fi
    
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
    echo -e "${BOLD}¿Dónde vamos a desplegar?${NC}"
    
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
    
    # Manual Presets (Restored by Request)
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

    
    if [[ "$path_op" == "0" ]]; then return; fi
    
    # Logic to handle choice
    if [[ "$path_op" =~ ^[0-9]+$ ]] && [ "$path_op" -le "${#detected_paths[@]}" ]; then
        # Chosen Smart Path or Token
        local selection="${detected_paths[$((path_op-1))]}"
        
        if [[ "$selection" == "CPANEL_USE_USER" ]]; then
            echo "Ingresa el USUARIO dueño de la cuenta:"
            read -r cp_user
            target="/home/$cp_user/public_html"
            
        elif [[ "$selection" == "PLESK_USE_DOMAIN" ]]; then
            echo "Ingresa el DOMINIO del sitio:"
            read -r pl_domain
            target="/var/www/vhosts/$pl_domain/httpdocs"
            
        elif [[ "$selection" == "CYBER_USE_DOMAIN" ]]; then
            echo "Ingresa el DOMINIO (ej: site.com):"
            read -r cy_domain
            target="/home/$cy_domain/public_html"
            
        else
            target="$selection"
        fi
        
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
    fi # Close the "if -z target" block from line 318
    
    if [[ -z "$target" ]]; then return; fi
    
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
    
    # --- STEP 3: SYNC (Clone/Pull) ---
    print_header "📦 SINCRONIZANDO CÓDIGO"
    
     # Maintenance mode check (Laravel)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/artisan ] && [ -f $target/vendor/autoload.php ]" < /dev/null; then
        print_info "Poniendo en modo mantenimiento..."
        # Force clear config to ensure .env is read correctly (Fixes SQLite phantom error)
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "php $target/artisan config:clear >/dev/null 2>&1 || true" < /dev/null
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "php $target/artisan down --retry=5 || true" < /dev/null
    fi
    
    # FIX: Git Dubious Ownership (When deploying as root/different user)
    # We allow the specific target directory to be safe
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "git config --global --add safe.directory $target 2>/dev/null || true"
    
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target/.git ]"; then
        print_info "Actualizando (Git Pull)..."
        if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git pull origin main || git pull origin master"; then
             print_error "Git Pull falló. Revisa conflictos o permisos."
             return 1
        fi
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target ]"; then
        # Dir exists empty or non-git
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -z \"\$(ls -A $target)\" ]"; then
             print_info "Directorio vacío. Clonando..."
             if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "git clone $repo $target"; then
                 print_error "Git Clone falló. Verifica que la llave SSH esté en GitHub/GitLab."
                 return 1
             fi
        else
             print_warning "El directorio NO está vacío y NO es un repo."
             echo "¿Borrar contenido y clonar? (s/n)"
             read -r wipe
             if [[ "$wipe" =~ ^[Ss]$ ]]; then
                 print_info "Limpiando directorio..."
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo rm -rf $target/* $target/.[!.]*"
                 if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "git clone $repo $target"; then
                     print_error "Git Clone falló tras limpiar."
                     return 1
                 fi
                 # Fix ownership after clone
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo chown -R ${VPS_USER}:www-data $target"
             else
                 print_error "No se puede desplegar en un directorio no vacío."
                 return 1
             fi
        fi
    else
        print_info "Clonando nuevo..."
        if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "git clone $repo $target"; then
             print_error "Git Clone falló. Verifica la URL y las Llaves SSH."
             return 1
        fi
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
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && composer install --no-dev --optimize-autoloader"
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
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan migrate --force"
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && $php_bin artisan config:cache && $php_bin artisan route:cache && $php_bin artisan view:cache"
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
        echo -e "¿Ejecutar 'npm install' y 'npm run build'? (s/n)"
        read -r run_npm
        if [[ "$run_npm" =~ ^[Ss]$ ]]; then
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
            print_info "Ejecutando NPM Install & Build..."
            # We chain the load_nvm command before the actual npm commands
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "$load_nvm && chmod -R +x $target/node_modules/.bin 2>/dev/null || true"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "$load_nvm && cd $target && npm install && npm run build"
        fi
    fi
    
    # Bring Back Up
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f $target/artisan ] && php $target/artisan up || true"
    
    log_activity "Despliegue interactivo exitoso: $target"
    print_success "🚀 Despliegue completado."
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
