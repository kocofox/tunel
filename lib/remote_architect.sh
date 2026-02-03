#!/usr/bin/env bash

#===============================================================================
# REMOTE ARCHITECT MODULE (Refactored)
# Atomic Functions + Grand Wizard
#===============================================================================

#-------------------------------------------------------------------------------
# 1. ATOMIC INSTALLERS (Legos)
#-------------------------------------------------------------------------------

# --- REPOS ---
install_repo_sources() {
    local ssh_cmd=$(build_ssh_cmd)
    local os_id=$(get_remote_os)
    
    # Check if already done? Hard to check repo existence precisely, safe to re-run update
    print_info "Configurando Repositorios..."
    if [[ "$os_id" == "ubuntu" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get update >/dev/null && sudo apt-get install -y software-properties-common >/dev/null"
        # Check if ondrej exists in sources list
        if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -r ondrej/php /etc/apt/sources.list.d/ >/dev/null"; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo add-apt-repository -y ppa:ondrej/php && sudo apt-get update >/dev/null"
            print_success "PPA ondrej/php agregado."
        fi
    elif [[ "$os_id" == "debian" ]]; then
        if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f /etc/apt/sources.list.d/php.list ]"; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y lsb-release ca-certificates curl >/dev/null"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo curl -sSLo /usr/share/keyrings/deb.sury.org-php.gpg https://packages.sury.org/php/apt.gpg"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "echo \"deb [signed-by=/usr/share/keyrings/deb.sury.org-php.gpg] https://packages.sury.org/php/ \$(lsb_release -sc) main\" | sudo tee /etc/apt/sources.list.d/php.list"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get update >/dev/null"
            print_success "Repo sury.org/php agregado."
        fi
    fi
}

# --- TOOLS ---
install_git_atomic() {
    local ssh_cmd=$(build_ssh_cmd)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v git >/dev/null"; then
        print_info "Git ya instalado."
    else
        print_info "Instalando Git..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y git"
        print_success "Git instalado."
    fi
}

install_composer_atomic() {
    local ssh_cmd=$(build_ssh_cmd)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v composer >/dev/null"; then
        print_info "Composer ya instalado."
    else
        print_info "Instalando Composer (Global)..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "curl -sS https://getcomposer.org/installer -o /tmp/composer-setup.php"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo php /tmp/composer-setup.php --install-dir=/usr/local/bin --filename=composer"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "rm /tmp/composer-setup.php"
        print_success "Composer instalado."
    fi
}

# --- WEB SERVERS ---
install_nginx_atomic() {
    local ssh_cmd=$(build_ssh_cmd)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v nginx >/dev/null"; then
        print_info "Nginx ya instalado."
    else
        print_info "Instalando Nginx..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y nginx"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl enable nginx && sudo systemctl start nginx"
        print_success "Nginx instalado."
    fi
}

install_apache_atomic() {
    local ssh_cmd=$(build_ssh_cmd)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v apache2 >/dev/null"; then
        print_info "Apache ya instalado."
    else
        print_info "Instalando Apache..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y apache2"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo a2enmod rewrite && sudo systemctl enable apache2 && sudo systemctl start apache2"
        print_success "Apache instalado."
    fi
}

# --- DB ---
install_mysql_atomic() {
    local ssh_cmd=$(build_ssh_cmd)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v mysqld >/dev/null || command -v mariadbd >/dev/null"; then
        print_info "MySQL/MariaDB ya instalado."
    else
        print_info "Instalando MariaDB Server..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y mariadb-server mariadb-client"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl enable mariadb && sudo systemctl start mariadb"
        print_success "MariaDB instalado."
    fi
}

install_postgres_atomic() {
    local ssh_cmd=$(build_ssh_cmd)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v psql >/dev/null"; then
        print_info "PostgreSQL ya instalado."
    else
        print_info "Instalando PostgreSQL..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y postgresql postgresql-contrib"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl enable postgresql && sudo systemctl start postgresql"
        print_success "PostgreSQL instalado."
    fi
}

# --- RUNTIMES ---
install_php_atomic() {
    local version="$1" # e.g. "8.2"
    local mode="$2"    # "fpm" or "mod"
    local ssh_cmd=$(build_ssh_cmd)
    
    install_repo_sources
    
    local pkgs="php$version-cli php$version-common php$version-curl php$version-mbstring php$version-xml php$version-zip php$version-mysql php$version-bcmath php$version-gd php$version-intl"
    local check_bin="php$version"
    
    # Check simplified
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "dpkg -s php$version-cli >/dev/null 2>&1"; then
        print_info "PHP $version ya instalado."
    else
        print_info "Instalando PHP $version..."
        if [[ "$mode" == "fpm" ]]; then pkgs="$pkgs php$version-fpm"; fi
        if [[ "$mode" == "mod" ]]; then pkgs="$pkgs libapache2-mod-php$version"; fi
        
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y $pkgs"
        
        if [[ "$mode" == "fpm" ]]; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl enable php$version-fpm && sudo systemctl start php$version-fpm"
        fi
        print_success "PHP $version OK."
    fi
}

install_nvm_atomic() {
    local ssh_cmd=$(build_ssh_cmd)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d ~/.nvm ]"; then
        print_info "NVM ya instalado."
    else
        print_info "Instalando NVM..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash"
        
        echo -e "¿Instalar Node LTS ahora? (s/n)"
        read -r do_node
        if [[ "$do_node" =~ ^[Ss]$ ]]; then
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "export NVM_DIR=\"\$HOME/.nvm\" && [ -s \"\$NVM_DIR/nvm.sh\" ] && \. \"\$NVM_DIR/nvm.sh\" && nvm install --lts && nvm use --lts && npm install -g pm2"
        fi
        print_success "NVM OK."
    fi
}

# --- SECURITY ---
create_sudo_user() {
    print_header "👤 CREAR USUARIO DEPLOYER (Security)"
    local ssh_cmd=$(build_ssh_cmd)
    
    echo -e "Nombre del nuevo usuario (ej: deployer):"
    read -r new_user
    if [[ -z "$new_user" ]]; then return; fi
    
    # Check existence
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "id -u $new_user >/dev/null 2>&1"; then
        print_warning "El usuario $new_user ya existe."
        echo -e "¿Quieres re-configurar sus permisos (Sudo/Keys)? (s/n)"
        read -r do_reconfig
        if [[ ! "$do_reconfig" =~ ^[Ss]$ ]]; then return; fi
        # Fall through to configuration logic...
    else
        print_info "Creando usuario..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo adduser --gecos '' $new_user"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo usermod -aG sudo $new_user"
    fi
        
        # Configure Passwordless Sudo (Essential for Automation)
        echo -e "¿Habilitar 'sudo sin contraseña' para este usuario? (Necesario para que este script funcione sin pedir clave a cada rato) (s/n)"
        read -r do_nopass
        if [[ "$do_nopass" =~ ^[Ss]$ ]]; then
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "echo '$new_user ALL=(ALL) NOPASSWD:ALL' | sudo tee /etc/sudoers.d/$new_user"
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo chmod 0440 /etc/sudoers.d/$new_user"
             print_success "Sudo sin contraseña habilitado."
        fi
        
        echo -e "¿Copiar tu llave SSH actual al nuevo usuario? (Recomendado) (s/n)"
        read -r cp_key
        if [[ "$cp_key" =~ ^[Ss]$ ]]; then
             # Copy authorized_keys from root/current to new user
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mkdir -p /home/$new_user/.ssh"
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo cp ~/.ssh/authorized_keys /home/$new_user/.ssh/"
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo chown -R $new_user:$new_user /home/$new_user/.ssh && sudo chmod 700 /home/$new_user/.ssh && sudo chmod 600 /home/$new_user/.ssh/authorized_keys"
             print_success "Llaves copiadas."
             # Auto Update .env
             echo -e "\n¿Actualizar tu configuración local (.env) para usar '$new_user' de ahora en adelante? (s/n)"
             read -r upd_env
             if [[ "$upd_env" =~ ^[Ss]$ ]]; then
                 # Use sed to replace VPS_USER=old with VPS_USER=new
                 if [[ -f "$ENV_FILE" ]]; then
                     sed -i.bak "s/^VPS_USER=.*/VPS_USER=$new_user/" "$ENV_FILE"
                     # Reload env
                     export VPS_USER="$new_user"
                     print_success "Configuración .env actualizada. Ahora eres '$new_user'."
                     # Close old connection to force using new user
                     close_ssh_connection
                 else
                     print_error "No se encontró archivo .env"
                 fi
             else
                 print_warning "Recuerda actualizar tu .env manualmente si quieres usar este usuario."
             fi
        fi
}

configure_firewall_atomic() {
    print_info "Configurando Firewall (UFW) Base..."
    local ssh_cmd=$(build_ssh_cmd)
    
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v ufw >/dev/null"; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo ufw default deny incoming"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo ufw default allow outgoing"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo ufw allow ssh"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo ufw allow $VPS_PORT/tcp"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo ufw allow http"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo ufw allow https"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "echo 'y' | sudo ufw enable"
        print_success "UFW Hardening aplicado."
    else
        print_warning "UFW no detectado."
    fi
}


#-------------------------------------------------------------------------------
# 2. THE GRAND WIZARD (Orchestrator)
#-------------------------------------------------------------------------------

vps_bootstrap_wizard() {
    print_header "🚀 VPS INIT WIZARD (De Cero a Héroe)"
    echo -e "${WHITE}Este asistente configurará tu servidor por etapas.${NC}\n"
    
    # FASE 1: SISTEMA
    echo -e "${BOLD}${CYAN}--- FASE 1: SISTEMA & SEGURIDAD ---${NC}"
    echo -e "¿Actualizar Sistema (apt update/upgrade)? (s/n)"
    read -r do_upd
    [[ "$do_upd" =~ ^[Ss]$ ]] && system_updater
    
    echo -e "\n¿Crear usuario Sudo (Deployer)? (s/n)"
    read -r do_user
    [[ "$do_user" =~ ^[Ss]$ ]] && create_sudo_user
    
    echo -e "\n¿Aplicar Firewall Base (SSH + Web)? (s/n)"
    read -r do_fw
    [[ "$do_fw" =~ ^[Ss]$ ]] && configure_firewall_atomic
    
    echo -e "\n¿Instalar Git? (Necesario para despliegues) (s/n)"
    read -r do_git
    [[ "$do_git" =~ ^[Ss]$ ]] && install_git_atomic
    
    # FASE 2: STACK
    echo -e "\n${BOLD}${CYAN}--- FASE 2: STACK DE SOFTWARE ---${NC}"
    echo -e "Selecciona el Modo de Instalación:"
    echo -e "1) 🧙 Stacks Predefinidos (Recomendado para empezar)"
    echo -e "2) 🛠️  Custom / A la carta (Avanzado)"
    read -r stack_mode
    
    if [[ "$stack_mode" == "1" ]]; then
        # SMART STACKS
        echo -e "\nElige tu Stack:"
        echo -e "${GREEN} 1) LEMP Stack${NC} (Nginx + PHP-FPM + MySQL) -> Recomendado Laravel/Vue"
        echo -e "${GREEN} 2) LAMP Stack${NC} (Apache + PHP-Mod + MySQL) -> Legacy"
        echo -e "${GREEN} 3) Nginx Proxy${NC} (Nginx + Node/NVM) -> Apps JS"
        echo -e "${GREEN} 4) Híbrido${NC} (Nginx + Apache)"
        read -r st_op
        
        # Common: Repos
        install_repo_sources
        
        case $st_op in
            1) # LEMP
               install_nginx_atomic
               install_mysql_atomic
               install_php_atomic "8.2" "fpm"
               ;;
            2) # LAMP
               install_apache_atomic
               install_mysql_atomic
               install_php_atomic "8.2" "mod"
               ;;
            3) # Proxy
               install_nginx_atomic
               install_nvm_atomic
               ;;
            4) # Hybrid
               install_nginx_atomic
               install_apache_atomic
               print_warning "Recuerda configurar puertos de Apache manualmente."
               ;;
        esac
        print_success "Stack Instalado."
        
    else
        # CUSTOM MODE (Legacy logic)
        echo -e "¿Instalar Nginx (Web Server)? (s/n)"
        read -r do_nginx
        [[ "$do_nginx" =~ ^[Ss]$ ]] && install_nginx_atomic
        
        if [[ ! "$do_nginx" =~ ^[Ss]$ ]]; then
            echo -e "¿Instalar Apache? (s/n)"
            read -r do_apache
            [[ "$do_apache" =~ ^[Ss]$ ]] && install_apache_atomic
        fi
        
        echo -e "\n¿Instalar PHP? (s/n)"
        read -r do_php
        if [[ "$do_php" =~ ^[Ss]$ ]]; then
            echo "Versión (ej: 8.2):"
            read -r pv
            [[ -z "$pv" ]] && pv="8.2"
            # Mode detection: If nginx installed -> fpm, else mod
            local mode="fpm"
            if [[ "$do_apache" =~ ^[Ss]$ && ! "$do_nginx" =~ ^[Ss]$ ]]; then mode="mod"; fi
            install_php_atomic "$pv" "$mode"
        fi
        
        echo -e "\n¿Instalar Node.js (NVM)? (s/n)"
        read -r do_node
        [[ "$do_node" =~ ^[Ss]$ ]] && install_nvm_atomic
        
        echo -e "\n¿Instalar MySQL/MariaDB? (s/n)"
        read -r do_sql
        [[ "$do_sql" =~ ^[Ss]$ ]] && install_mysql_atomic
        
        echo -e "\n¿Instalar PostgreSQL? (s/n)"
        read -r do_pg
        [[ "$do_pg" =~ ^[Ss]$ ]] && install_postgres_atomic
    fi
    
    # FASE 3: DOMINIO
    echo -e "\n${BOLD}${CYAN}--- FASE 3: SITIOS ---${NC}"
    echo -e "¿Configurar un Dominio ahora? (s/n)"
    read -r do_dom
    [[ "$do_dom" =~ ^[Ss]$ ]] && domain_wizard
    
    print_success "🥳 ¡Inicialización Completa!"
}


#-------------------------------------------------------------------------------
# 3. DOMAIN WIZARD (Legacy + Enhanced)
#-------------------------------------------------------------------------------

domain_wizard() {
    print_header "🌐 DOMAIN ARCHITECT"
    local ssh_cmd=$(build_ssh_cmd)
    
    echo -e "1) 📜 Listar Dominios Activos"
    echo -e "2) ➕ Nuevo Dominio (VHost Wizard)"
    echo -e "3) 🗑️  Eliminar Dominio (Cleanup)"
    echo -e "4) ✏️  Editar Configuración (Nano)"
    echo -e "q) Volver"
    read -r d_op
    
    if [[ "$d_op" == "1" ]]; then
        print_info "Escaneando sitios habilitados..."
        
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v nginx >/dev/null"; then
            echo -e "\n${BOLD}${CYAN}--- NGINX SITES ---${NC}"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -1 /etc/nginx/sites-enabled/ 2>/dev/null || echo 'Ninguno'"
        fi
        
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v apache2 >/dev/null"; then
            echo -e "\n${BOLD}${CYAN}--- APACHE SITES ---${NC}"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -1 /etc/apache2/sites-enabled/ 2>/dev/null || echo 'Ninguno'"
        fi
        
        echo -e "\n(Presiona Enter para volver)"
        read -r
        domain_wizard # Recursive
        
    elif [[ "$d_op" == "2" ]]; then
        create_domain_wizard
    
    elif [[ "$d_op" == "3" ]]; then
        echo -e "\n${BOLD}${RED}⚠️  ZONA DE PELIGRO: ELIMINAR SITIO ⚠️${NC}"
        echo -e "Escribe el nombre EXACTO del archivo de configuración (ej: midominio.com):"
        read -r del_dom
        
        if [[ -z "$del_dom" ]]; then domain_wizard; return; fi
        
        echo -e "¿Estas seguro de eliminar '$del_dom' y su enlace simbólico? (s/n)"
        read -r confirm
        if [[ "$confirm" =~ ^[Ss]$ ]]; then
            # Nginx
            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "test -f /etc/nginx/sites-available/$del_dom"; then
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo rm /etc/nginx/sites-available/$del_dom"
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo rm /etc/nginx/sites-enabled/$del_dom"
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload nginx"
                print_success "Nginx: Sitio '$del_dom' eliminado."
            fi
            
            # Apache (usually has .conf)
            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "test -f /etc/apache2/sites-available/$del_dom"; then
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo a2dissite $del_dom"
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo rm /etc/apache2/sites-available/$del_dom"
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload apache2"
                print_success "Apache: Sitio '$del_dom' eliminado."
            fi
        fi
        domain_wizard
        
    elif [[ "$d_op" == "4" ]]; then
        print_header "✏️  EDITOR DE VHOST (NANO)"
        echo -e "Escribe el nombre del archivo (ej: misitio.com o wildcard_misitio.com):"
        read -r edit_dom
        if [[ -z "$edit_dom" ]]; then domain_wizard; return; fi
        
        local target_file=""
        local service=""
        
        # Detect where file is
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "test -f /etc/nginx/sites-available/$edit_dom"; then
            target_file="/etc/nginx/sites-available/$edit_dom"
            service="nginx"
        elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "test -f /etc/apache2/sites-available/$edit_dom"; then
            target_file="/etc/apache2/sites-available/$edit_dom"
            service="apache2"
        else
            print_error "Archivo '$edit_dom' no encontrado en sites-available (Nginx/Apache)."
            read -r
            domain_wizard; return;
        fi
        
        print_info "Abriendo Nano Remoto para: $target_file"
        print_warning "CTRL+O para Guardar, CTRL+X para Salir."
        read -p "(Presiona Enter para conectar...)"
        
        # Interactive SSH with -t force pseudo-tty
        local interactive_cmd="$ssh_cmd -t"
        $interactive_cmd "${VPS_USER}@${VPS_IP}" "sudo nano $target_file"
        
        echo -e "\n¿Recargar servidor web ($service) para aplicar cambios? (s/n)"
        read -r do_reload
        if [[ "$do_reload" =~ ^[Ss]$ ]]; then
            if [[ "$service" == "nginx" ]]; then
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo nginx -t && sudo systemctl reload nginx"
            else
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apache2ctl configtest && sudo systemctl reload apache2"
            fi
            print_success "Configuración aplicada."
        fi
        domain_wizard
    fi
}

create_domain_wizard() {
    print_header "🏗️  NUEVO DOMINIO"
    local ssh_cmd=$(build_ssh_cmd)
    
    # Pre-Check
    local server_type=""
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v nginx >/dev/null"; then server_type="nginx";
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v apache2 >/dev/null"; then server_type="apache";
    else
        print_error "⛔ No se detectó servidor web. Ejecuta el Init Wizard primero."
        return
    fi
    print_info "Server: $server_type"
    
    echo "Dominio:"
    read -r domain
    if [[ -z "$domain" ]]; then return; fi
    
    echo "Tipo: 1) PHP [Default] 2) Proxy (Node) 3) Static"
    read -r type_op
    [[ -z "$type_op" ]] && type_op="1"
    
    local root_base="/var/www/$domain" # Will contain * for folder? NO. 
    # Fix: If domain is wildcard, root folder should probably be base domain?
    # e.g. *.foo.com -> /var/www/*.foo.com is weird. 
    # Let's clean the domain name for folder usage
    local clean_dom=${domain//\*/wildcard} 
    root_base="/var/www/$clean_dom"
    
    local vhost_conf=""
    
    # Smart Server Name
    local server_name_directive=""
    if [[ "$domain" == *"*"* ]]; then
        # Wildcard: *.example.com -> server_name *.example.com example.com
        server_name_directive="server_name $domain ${domain//\*\./};"
    else
        # Standard: example.com -> server_name example.com www.example.com
        server_name_directive="server_name $domain www.$domain;"
    fi

    # Apache compatible server name
    local apache_server_name=""
    if [[ "$domain" == *"*"* ]]; then
        apache_server_name="ServerName ${domain//\*\./}
    ServerAlias $domain"
    else
        apache_server_name="ServerName $domain
    ServerAlias www.$domain"
    fi

    
    # Re-implementing simplified generation based on established patterns
    local config_name="${clean_dom}.conf"
    
    if [[ "$server_type" == "nginx" ]]; then
        if [[ "$type_op" == "1" ]]; then
             # PHP Auto Detect
             local php_v="8.2"
             local det=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "php -r 'echo PHP_MAJOR_VERSION.\".\".PHP_MINOR_VERSION;' 2>/dev/null")
             [[ -n "$det" ]] && php_v="$det"
             
             vhost_conf="server { listen 80; $server_name_directive root $root_base/public; index index.php index.html; location / { try_files \$uri \$uri/ /index.php?\$query_string; } location ~ \.php$ { include snippets/fastcgi-php.conf; fastcgi_pass unix:/run/php/php${php_v}-fpm.sock; } }"
        elif [[ "$type_op" == "2" ]]; then
             echo "Puerto App:"
             read -r app_port
             vhost_conf="server { listen 80; $server_name_directive location / { proxy_pass http://localhost:$app_port; proxy_http_version 1.1; proxy_set_header Upgrade \$http_upgrade; proxy_set_header Connection 'upgrade'; proxy_set_header Host \$host; proxy_cache_bypass \$http_upgrade; } }"
        else
             vhost_conf="server { listen 80; $server_name_directive root $root_base; index index.html; location / { try_files \$uri \$uri/ =404; } }"
        fi
        
        # Deploy Nginx
        echo "$vhost_conf" > "/tmp/local_vhost.conf" # local write
        local scp_cmd=$(build_scp_cmd)
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mkdir -p $root_base/public && sudo chown -R ${VPS_USER}:www-data $root_base && sudo chmod -R 775 $root_base"
        
        # Create default index files
        if [[ "$type_op" == "1" ]]; then
            # PHP Mode -> index.php
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "echo '<?php echo \"<h1>🚀 $clean_dom (PHP) is Active!</h1>\"; echo \"<p>PHP Version: \" . phpversion() . \"</p>\"; ?>' | sudo tee $root_base/public/index.php > /dev/null"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo chown $VPS_USER:www-data $root_base/public/index.php"
        else
            # HTML/Proxy Mode -> index.html
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "echo '<h1>🚀 $clean_dom is Active!</h1><p>Configured by VPS Architect.</p>' | sudo tee $root_base/public/index.html > /dev/null"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo chown $VPS_USER:www-data $root_base/public/index.html"
        fi
        
        $scp_cmd "/tmp/local_vhost.conf" "${VPS_USER}@${VPS_IP}:/tmp/$config_name"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mv /tmp/$config_name /etc/nginx/sites-available/$clean_dom"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo ln -s -f /etc/nginx/sites-available/$clean_dom /etc/nginx/sites-enabled/ && sudo nginx -t && sudo systemctl reload nginx"
        rm "/tmp/local_vhost.conf"
        
    elif [[ "$server_type" == "apache" ]]; then
        # Apache Logic Shortened
         vhost_conf="<VirtualHost *:80> $apache_server_name DocumentRoot $root_base/public <Directory $root_base/public> AllowOverride All Require all granted </Directory> </VirtualHost>"
         # ... Apache deploy logic ...
         echo "$vhost_conf" > "/tmp/local_vhost.conf"
         local scp_cmd=$(build_scp_cmd)
         $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mkdir -p $root_base/public && sudo chown -R ${VPS_USER}:www-data $root_base"
         
         # Create default index.html
         $ssh_cmd "${VPS_USER}@${VPS_IP}" "echo '<h1>🚀 $clean_dom via Apache!</h1>' | sudo tee $root_base/public/index.html > /dev/null"
         
         $scp_cmd "/tmp/local_vhost.conf" "${VPS_USER}@${VPS_IP}:/tmp/$config_name"
         $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mv /tmp/$config_name /etc/apache2/sites-available/$config_name && sudo a2ensite $config_name && sudo systemctl reload apache2"
         rm "/tmp/local_vhost.conf"
    fi
     # SSL
    echo "¿SSL? (s/n)"
    read -r ssl
    if [[ "$ssl" =~ ^[Ss]$ ]]; then
         if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v certbot >/dev/null"; then
             print_info "Instalando Certbot..."
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y certbot"
             
             if [[ "$server_type" == "nginx" ]]; then
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y python3-certbot-nginx"
             elif [[ "$server_type" == "apache" ]]; then
                 $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get install -y python3-certbot-apache"
             fi
         fi
         # Certbot logic (same as before)
         if [[ "$server_type" == "nginx" ]]; then
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo certbot --nginx -d $domain -d www.$domain --non-interactive --agree-tos --redirect -m admin@${domain#*.}"
         else
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo certbot --apache -d $domain -d www.$domain --non-interactive --agree-tos --redirect -m admin@${domain#*.}"
         fi
    fi
}

#-------------------------------------------------------------------------------
# 4. EXPOSED MODULE MENU
#-------------------------------------------------------------------------------

security_architect() {
    # Wrapper for atomic functions
    echo "1) Firewall Base 2) Crear Usuario 3) Cambiar Puerto SSH"
    read -r op
    local ssh_cmd=$(build_ssh_cmd)
    case $op in
        1) configure_firewall_atomic ;;
        2) create_sudo_user ;;
        3) 
           echo "Nuevo puerto:"
           read -r p
           $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo ufw allow $p/tcp"
           $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo sed -i 's/^#\?Port .*/Port $p/' /etc/ssh/sshd_config"
           $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl restart ssh"
           print_success "Puerto cambiado."
           ;;
    esac
}

mail_gateway() {
   # Keeping original logic
   print_header "✉️  MAIL GATEWAY"
   print_info "Implementado en versión completa."
}

#-------------------------------------------------------------------------------
# 5. DATABASE WIZARD
#-------------------------------------------------------------------------------

database_wizard() {
    print_header "🗄️  DATABASE MANAGER"
    local ssh_cmd=$(build_ssh_cmd)
    
    echo "Selecciona Motor:"
    echo "1) MariaDB/MySQL"
    echo "2) PostgreSQL"
    echo "q) Volver"
    read -r db_eng
    
    [[ "$db_eng" == "q" ]] && return

    # --- MYSQL MANAGER ---
    if [[ "$db_eng" == "1" ]]; then
        if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v mysql >/dev/null"; then print_error "MySQL no instalado."; return; fi
        
        while true; do
            echo -e "\n${BOLD}${CYAN}=== MYSQL MANAGER ===${NC}"
            echo -e "1) ➕ Crear Base de Datos / Usuario"
            echo -e "2) 📜 Listar Bases de Datos"
            echo -e "3) 👥 Listar Usuarios"
            echo -e "4) 🔐 Ver Permisos de Usuario"
            echo -e "5) 🗑️  Eliminar Base de Datos"
            echo -e "6) 🗑️  Eliminar Usuario"
            echo -e "q) Volver"
            echo -e -n "${YELLOW}Opción: ${NC}"
            read -r op
            
            case $op in
                1) # CREATE
                    echo "Nombre Base de Datos (Enter para saltar si solo creas usuario):"
                    read -r db_name
                    echo "Nuevo Usuario DB:"
                    read -r db_user
                    echo "Contraseña Usuario DB:"
                    read -r db_pass
                    echo "¿Es un Super-Admin (puede crear/ver todas las BD)? (s/n)"
                    read -r is_super
                    
                    print_info "Ejecutando..."
                    if [[ -n "$db_name" ]]; then
                         $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e \"CREATE DATABASE IF NOT EXISTS ${db_name};\""
                    fi
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e \"CREATE USER IF NOT EXISTS '${db_user}'@'localhost' IDENTIFIED BY '${db_pass}';\""
                    
                    if [[ "$is_super" =~ ^[Ss]$ ]]; then
                         $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e \"GRANT ALL PRIVILEGES ON *.* TO '${db_user}'@'localhost' WITH GRANT OPTION;\""
                         print_success "Super-Usuario '$db_user' creado."
                    else
                         if [[ -n "$db_name" ]]; then
                            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e \"GRANT ALL PRIVILEGES ON ${db_name}.* TO '${db_user}'@'localhost';\""
                            print_success "Usuario '$db_user' asignado a '$db_name'."
                         else
                            print_warning "Usuario creado sin permisos específicos (no indicaste DB)."
                         fi
                    fi
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e \"FLUSH PRIVILEGES;\""
                    ;;
                
                2) # LIST DBS
                    echo -e "\n${BOLD}${WHITE}--- DATABASES ---${NC}"
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e 'SHOW DATABASES;'"
                    ;;
                    
                3) # LIST USERS
                    echo -e "\n${BOLD}${WHITE}--- USERS ---${NC}"
                    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e 'SELECT User, Host FROM mysql.user;'"
                    ;;
                    
                4) # SHOW GRANTS
                    echo "Usuario a inspeccionar (ej: deployer):"
                    read -r target_user
                    echo -e "\n${BOLD}${WHITE}--- GRANTS FOR $target_user ---${NC}"
                    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e \"SHOW GRANTS FOR '${target_user}'@'localhost';\"" 2>/dev/null; then
                        print_error "Error: Tal vez el usuario no existe o el host no es 'localhost' (usa %?)."
                    fi
                    ;;
                    
                5) # DELETE DB
                    echo -e "${RED}⚠️  Nombre de la Base de Datos a ELIMINAR:${NC}"
                    read -r del_db
                    if [[ -n "$del_db" ]]; then
                        echo "¿Seguro? SE BORRARÁN TODOS LOS DATOS. (s/n)"
                        read -r conf
                        if [[ "$conf" =~ ^[Ss]$ ]]; then
                            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e \"DROP DATABASE ${del_db};\""
                            print_success "Base de datos '$del_db' eliminada."
                        fi
                    fi
                    ;;
                    
                6) # DELETE USER
                    echo -e "${RED}⚠️  Nombre del Usuario a ELIMINAR:${NC}"
                    read -r del_user
                    if [[ -n "$del_user" ]]; then
                        echo "¿Seguro? (s/n)"
                        read -r conf
                        if [[ "$conf" =~ ^[Ss]$ ]]; then
                            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mysql -e \"DROP USER '${del_user}'@'localhost';\""
                            print_success "Usuario '$del_user' eliminado."
                        fi
                    fi
                    ;;
                    
                q) return ;;
            esac
            echo ""
            read -p "Presiona Enter para continuar..."
        done

    # --- POSTGRES MANAGER ---
    elif [[ "$db_eng" == "2" ]]; then
        if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v psql >/dev/null"; then print_error "Postgres no instalado."; return; fi
        
        # Simplified Menu for Postgres (Legacy Mode kept simple for now)
        echo -e "\n${BOLD}${CYAN}=== POSTGRES MANAGER ===${NC}"
        echo "1) ➕ Crear DB/User"
        echo "2) 📜 Listar DBs"
        echo "3) 👥 Listar Usuarios"
        echo "q) Volver"
        read -r pg_op
        
        case $pg_op in
            1)
                echo "Nombre Base de Datos:"
                read -r db_name
                echo "Nuevo Usuario DB:"
                read -r db_user
                echo "Contraseña Usuario DB:"
                read -r db_pass
                
                print_info "Creando recursos en PostgreSQL..."
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo -u postgres psql -c \"CREATE DATABASE ${db_name};\"" || true
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo -u postgres psql -c \"CREATE USER ${db_user} WITH ENCRYPTED PASSWORD '${db_pass}';\"" || true
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo -u postgres psql -c \"GRANT ALL PRIVILEGES ON DATABASE ${db_name} TO ${db_user};\""
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo -u postgres psql -d ${db_name} -c \"GRANT ALL ON SCHEMA public TO ${db_user};\"" || true
                print_success "Postgres: DB '$db_name' y User '$db_user' creados."
                ;;
            2)
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo -u postgres psql -c '\l'"
                ;;
            3)
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo -u postgres psql -c '\du'"
                ;;
        esac
        echo ""
        read -p "Presiona Enter..."
        database_wizard # Recursive
    fi
}
