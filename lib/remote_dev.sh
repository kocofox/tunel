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
    print_header "🚀 GIT DEPLOYER"
    local ssh_cmd=$(build_ssh_cmd)
    echo "URL Repo:"
    read -r repo
    echo "Destino:"
    read -r target
    
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d $target/.git ]"; then
        print_info "Repo existe. Haciendo Pull..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && git pull"
    else
        print_info "Clonando..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "git clone $repo $target"
    fi
    
    echo -e "Post-install:\n1) chown www-data\n2) composer install\n3) npm install\n0) Skip"
    read -r post
    case $post in
        1) $ssh_cmd "${VPS_USER}@${VPS_IP}" "chown -R www-data:www-data $target" ;;
        2) $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && composer install --no-dev" ;;
        3) $ssh_cmd "${VPS_USER}@${VPS_IP}" "cd $target && npm install" ;;
    esac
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
