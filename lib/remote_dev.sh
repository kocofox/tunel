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

git_deploy_wizard() {
    print_header "🚀 GIT DEPLOYER EXPERT"
    local ssh_cmd=$(build_ssh_cmd)
    
    echo -e "${BOLD}¿Dónde vamos a desplegar?${NC}"
    echo -e "1) Ruta personalizada (Manual)"
    echo -e "2) CWP / cPanel (/home/USER/public_html)"
    echo -e "3) Plesk (/var/www/vhosts/DOMAIN/httpdocs)"
    echo -e "4) Laravel Default (/var/www/html)"
    read -r target_type
    
    local target=""
    
    case $target_type in
        1)
            echo "Ruta absoluta:"
            read -r target
            ;;
        2)
            # CWP/cPanel logic
            # If logged as root, we need the account user. If logged as user, it's just public_html
            if [[ "$VPS_USER" == "root" ]]; then
                echo "Nombre del Usuario CWP/cPanel (propietario):"
                read -r cpanel_user
                target="/home/$cpanel_user/public_html"
            else
                target="/home/$VPS_USER/public_html"
            fi
            print_info "Destino detectado: $target"
            ;;
        3)
            # Plesk logic
            echo "Dominio (ej: miweb.com):"
            read -r plesk_domain
            target="/var/www/vhosts/$plesk_domain/httpdocs"
            ;;
        4)
            target="/var/www/html"
            ;;
        *) return ;;
    esac
    
    echo "URL del Repositorio Git:"
    read -r repo
    
    # Check if target exists
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target/.git ]"; then
        print_info "Repositorio detectado. Haciendo Pull..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git pull origin main || git pull origin master"
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target ]"; then
        print_warning "El directorio existe pero NO es un repo git."
        echo "¿Deseas vaciarlo y clonar de cero? (s/n)"
        read -r wipe_confirm
        if [[ "$wipe_confirm" =~ ^[Ss]$ ]]; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "rm -rf $target/* && rm -rf $target/.[!.]*"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "git clone $repo $target"
        else
            return
        fi
    else
        print_info "Clonando en directorio nuevo..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "git clone $repo $target"
    fi
    
    print_separator
    echo -e "${BOLD}Acciones Post-Deploy:${NC}"
    echo -e "1) Composer Install (Optimized)"
    echo -e "2) NPM Install & Build"
    echo -e "3) Corregir Permisos (chown)"
    echo -e "4) Todo lo anterior (Laravel Stack)"
    echo -e "0) Terminar"
    read -r post_op
    
    case $post_op in
        1) $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && composer install --no-dev --optimize-autoloader" ;;
        2) $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && npm install && npm run build" ;;
        3) 
           echo "Usuario propietario (ej: www-data, o user de cpanel):"
           read -r owner_user
           $ssh_cmd "${VPS_USER}@${VPS_IP}" "chown -R $owner_user:$owner_user $target" 
           ;;
        4)
           echo "Usuario propietario (para chown):"
           read -r owner_user
           $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && composer install --no-dev --optimize-autoloader"
           $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && npm install && npm run build"
           $ssh_cmd "${VPS_USER}@${VPS_IP}" "chown -R $owner_user:$owner_user $target"
           ;;
    esac
    
    print_success "Deploy finalizado en $target"
}

manage_git_keys() {
    print_header "GESTIÓN LLAVES GIT"
    if [[ -f "$GIT_KEY_PATH.pub" ]]; then
        print_info "Llave pública actual:"
        cat "$GIT_KEY_PATH.pub"
    else
        print_info "Generando llave..."
        ssh-keygen -t ed25519 -f "$GIT_KEY_PATH" -N ""
        cat "$GIT_KEY_PATH.pub"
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
