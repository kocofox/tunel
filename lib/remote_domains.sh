#!/usr/bin/env bash

#===============================================================================
# REMOTE DOMAINS MODULE
# Domain Management, VHosts, SSL, Domain Parking
#===============================================================================

#-------------------------------------------------------------------------------
# HELPER: Detect Web Server Type
#-------------------------------------------------------------------------------

detect_webserver() {
    local ssh_cmd=$(build_ssh_cmd)
    
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "systemctl is-active --quiet nginx 2>/dev/null"; then
        echo "nginx"
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "systemctl is-active --quiet apache2 2>/dev/null || systemctl is-active --quiet httpd 2>/dev/null"; then
        echo "apache"
    else
        echo "none"
    fi
}

#-------------------------------------------------------------------------------
# OPTION 13: DOMINIOS & VHOSTS (Main Menu)
#-------------------------------------------------------------------------------

domain_vhost_manager() {
    print_header "🏗️  GESTOR DE DOMINIOS & VHOSTS"
    
    local webserver=$(detect_webserver)
    
    if [[ "$webserver" == "none" ]]; then
        print_error "No se detectó servidor web activo (Nginx/Apache)."
        echo -e "\n¿Deseas instalar uno ahora?"
        echo -e "${GREEN} 1)${NC} Nginx (Recomendado)"
        echo -e "${GREEN} 2)${NC} Apache"
        echo -e "${RED} 0)${NC} Cancelar"
        read -r install_ch
        
        case $install_ch in
            1) install_nginx_quick && webserver="nginx" ;;
            2) install_apache_quick && webserver="apache" ;;
            *) return ;;
        esac
    fi
    
    echo -e "Servidor detectado: ${CYAN}${webserver^^}${NC}\n"
    
    while true; do
        print_separator
        echo -e "${CYAN}=== GESTIÓN DE DOMINIOS ===${NC}\n"
        echo -e "${GREEN} 1)${NC} 📋 Listar Todos los Dominios/Sitios"
        echo -e "${GREEN} 2)${NC} ➕ Crear Nuevo VHost"
        echo -e "${GREEN} 3)${NC} 🅿️  Gestionar Parking (Alias de Dominios) ${YELLOW}[NUEVO]${NC}"
        echo -e "${GREEN} 4)${NC} ✏️  Editar VHost Existente"
        echo -e "${GREEN} 5)${NC} 🗑️  Eliminar VHost"
        echo -e "${RED} 0)${NC} Volver\n"
        
        echo -e -n "${YELLOW}Selecciona una opción: ${NC}"
        read -r op
        
        case $op in
            1) list_all_domains "$webserver" ;;
            2) create_new_vhost "$webserver" ;;
            3) domain_parking_manager "$webserver" ;;
            4) edit_vhost "$webserver" ;;
            5) delete_vhost "$webserver" ;;
            0) return ;;
            *) print_error "Opción inválida" ;;
        esac
        
        echo -e "\n${YELLOW}Presiona ENTER para continuar...${NC}"
        read -r
    done
}

#-------------------------------------------------------------------------------
# LIST ALL DOMAINS
#-------------------------------------------------------------------------------

list_all_domains() {
    local webserver="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "📋 DOMINIOS CONFIGURADOS"
    
    if [[ "$webserver" == "nginx" ]]; then
        echo -e "${BOLD}Sitios en Nginx:${NC}\n"
        
        # List enabled sites
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "
            if [ -d /etc/nginx/sites-enabled ]; then
                for site in /etc/nginx/sites-enabled/*; do
                    if [ -f \"\$site\" ]; then
                        filename=\$(basename \"\$site\")
                        server_names=\$(grep 'server_name' \"\$site\" | head -1 | sed 's/.*server_name //; s/;//')
                        root_path=\$(grep 'root ' \"\$site\" | head -1 | sed 's/.*root //; s/;//')
                        echo \"━━━━━━━━━━━━━━━━━━━━━━━━━━━━\"
                        echo \"📄 Config: \$filename\"
                        echo \"🌐 Dominios: \$server_names\"
                        echo \"📁 Ruta: \$root_path\"
                    fi
                done
            else
                echo 'No existe /etc/nginx/sites-enabled'
            fi
        "
        
    elif [[ "$webserver" == "apache" ]]; then
        echo -e "${BOLD}Sitios en Apache:${NC}\n"
        
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "
            if [ -d /etc/apache2/sites-enabled ] || [ -d /etc/httpd/conf.d ]; then
                search_dir=/etc/apache2/sites-enabled
                [ -d /etc/httpd/conf.d ] && search_dir=/etc/httpd/conf.d
                
                for site in \$search_dir/*.conf; do
                    if [ -f \"\$site\" ]; then
                        filename=\$(basename \"\$site\")
                        server_name=\$(grep 'ServerName' \"\$site\" | head -1 | awk '{print \$2}')
                        server_alias=\$(grep 'ServerAlias' \"\$site\" | sed 's/.*ServerAlias //')
                        doc_root=\$(grep 'DocumentRoot' \"\$site\" | head -1 | awk '{print \$2}')
                        
                        echo \"━━━━━━━━━━━━━━━━━━━━━━━━━━━━\"
                        echo \"📄 Config: \$filename\"
                        echo \"🌐 Principal: \$server_name\"
                        [ -n \"\$server_alias\" ] && echo \"🅿️  Alias: \$server_alias\"
                        echo \"📁 Ruta: \$doc_root\"
                    fi
                done
            fi
        "
    fi
    
    print_separator
}

#===============================================================================
# Selector interactivo de sitios
# Args:
#   $1 - Webserver type (nginx|apache)
#   $2 - Prompt message (opcional)
# Returns:
#   Echo del nombre del sitio seleccionado (sin extensión .conf)
#   Empty string si no hay sitios o se cancela
#===============================================================================
select_site_interactive() {
    local webserver="$1"
    local prompt_msg="${2:-Selecciona un sitio}"
    local ssh_cmd=$(build_ssh_cmd)
    
    # Obtener lista de sitios
    local sites_list=""
    
    if [[ "$webserver" == "nginx" ]]; then
        sites_list=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "
            if [ -d /etc/nginx/sites-available ]; then
                ls -1 /etc/nginx/sites-available/ 2>/dev/null | grep -v '^default$'
            fi
        ")
    elif [[ "$webserver" == "apache" ]]; then
        sites_list=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "
            if [ -d /etc/apache2/sites-available ]; then
                ls -1 /etc/apache2/sites-available/*.conf 2>/dev/null | xargs -n1 basename | sed 's/.conf$//'
            elif [ -d /etc/httpd/conf.d ]; then
                ls -1 /etc/httpd/conf.d/*.conf 2>/dev/null | xargs -n1 basename | sed 's/.conf$//'
            fi
        ")
    fi
    
    # Verificar si hay sitios
    if [[ -z "$sites_list" ]]; then
        print_warning "No se encontraron sitios configurados."
        return 1
    fi
    
    # Convertir a array
    local -a sites_array
    while IFS= read -r line; do
        [[ -n "$line" ]] && sites_array+=("$line")
    done <<< "$sites_list"
    
    # Mostrar lista numerada
    echo -e "\n${BOLD}${CYAN}$prompt_msg:${NC}\n"
    local i=1
    for site in "${sites_array[@]}"; do
        # Obtener info del sitio
        local domain_info=""
        
        if [[ "$webserver" == "nginx" ]]; then
            domain_info=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "
                grep 'server_name' /etc/nginx/sites-available/$site 2>/dev/null | head -1 | sed 's/.*server_name //; s/;//' | xargs
            ")
        elif [[ "$webserver" == "apache" ]]; then
            domain_info=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "
                if [ -f /etc/apache2/sites-available/$site.conf ]; then
                    grep 'ServerName' /etc/apache2/sites-available/$site.conf | head -1 | awk '{print \$2}'
                elif [ -f /etc/httpd/conf.d/$site.conf ]; then
                    grep 'ServerName' /etc/httpd/conf.d/$site.conf | head -1 | awk '{print \$2}'
                fi
            ")
        fi
        
        echo -e "  ${GREEN}$i)${NC} ${BOLD}$site${NC} ${CYAN}→${NC} $domain_info"
        ((i++))
    done
    
    echo -e "  ${RED}0)${NC} Cancelar\n"
    
    # Pedir selección
    echo -e -n "${YELLOW}Opción [0-$((${#sites_array[@]}))]: ${NC}"
    read -r selection
    
    # Validar
    if [[ "$selection" == "0" ]] || [[ -z "$selection" ]]; then
        return 1
    fi
    
    if [[ "$selection" =~ ^[0-9]+$ ]] && [ "$selection" -ge 1 ] && [ "$selection" -le "${#sites_array[@]}" ]; then
        echo "${sites_array[$((selection-1))]}"
        return 0
    else
        print_error "Opción inválida."
        return 1
    fi
}

#-------------------------------------------------------------------------------
# CREATE NEW VHOST
#-------------------------------------------------------------------------------

create_new_vhost() {
    local webserver="$1"
    
    print_header "➕ CREAR NUEVO VHOST"
    
    show_feature_description "Un VHost (Virtual Host) es una configuración que permite que el servidor web sirva un sitio específico para un dominio."
    
    echo -e "${BOLD}Elige el modo de configuración:${NC}\n"
    
    echo -e "${GREEN}1)${NC} 🎯 Wizard Guiado ${GREEN}[Recomendado]${NC}"
    echo -e "   ${DIM}Te guiaremos paso a paso con opciones simples${NC}\n"
    
    echo -e "${GREEN}2)${NC} ⚙️  Configuración Manual ${DIM}[Para usuarios avanzados]${NC}"
    echo -e "   ${DIM}Control total de cada parámetro${NC}\n"
    
    echo -e "${RED}0)${NC} Volver\n"
    
    echo -e -n "${YELLOW}Modo: ${NC}"
    read -r mode
    
    case $mode in
        1) create_vhost_wizard "$webserver" ;;
        2) create_vhost_manual "$webserver" ;;
        0) return ;;
        *) print_error "Opción inválida" ;;
    esac
}

create_vhost_wizard() {
    local webserver="$1"
    
    print_header "🎯 WIZARD DE VHOST"
    
    # Step 1: Tipo de sitio
    echo -e "${BOLD}📍 Paso 1/${CYAN}2${NC}: ¿Qué tipo de sitio vas a alojar?${NC}\n"
    echo -e "${GREEN}1)${NC} 🐘 PHP (Laravel, WordPress, Drupal, etc.)"
    echo -e "${GREEN}2)${NC} 📦 Node.js (Express, Next.js, Nuxt, etc.)"
    echo -e "${GREEN}3)${NC} 🌐 Sitio Estático (HTML/CSS/JS)\n"
    echo -e "  ${RED}0)${NC} Cancelar\n"
    
    echo -e -n "${YELLOW}Tipo: ${NC}"
    read -r site_type
    
    case $site_type in
        1) create_php_site_wizard "$webserver" ;;
        2) create_node_site_wizard "$webserver" ;;
        3) create_static_site_wizard "$webserver" ;;
        0) return ;;
        *) 
            print_error "Opción inválida"
            return
            ;;
    esac
}

create_vhost_manual() {
    local webserver="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "⚙️  CONFIGURACIÓN MANUAL DE VHOST"
    
    # Domain
    echo -e "${BOLD}Dominio principal:${NC}"
    show_examples "example.com" "api.myapp.io" "blog.site.org"
    show_help_tip "No incluyas 'www' - lo agregaremos automáticamente"
    echo -e -n "${YELLOW}Dominio: ${NC}"
    read -r domain
    
    if [[ -z "$domain" ]]; then
        print_error "Dominio requerido."
        return
    fi
    
    # Validate domain
    if ! validate_domain "$domain"; then
        print_warning "El formato del dominio parece inválido."
        echo -e "¿Continuar de todos modos? (s/n)"
        read -r confirm
        [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    fi
    
    # Site path
    echo -e "\n${BOLD}Ruta del sitio:${NC}"
    echo -e "${DIM}   Donde se almacenarán los archivos del sitio${NC}"
    show_examples "/var/www/$domain" "/var/www/html/$domain" "/home/user/sites/$domain"
    echo -e -n "${YELLOW}Ruta [/var/www/$domain]: ${NC}"
    read -r site_path
    site_path="${site_path:-/var/www/$domain}"
    
    # App port
    echo -e "\n${BOLD}Tipo de aplicación:${NC}"
    echo -e "${DIM}   Escribe 'php' para PHP-FPM, o un puerto (ej: 3000) para reverse proxy${NC}"
    echo -e -n "${YELLOW}Puerto/Tipo [php]: ${NC}"
    read -r app_port
    app_port="${app_port:-php}"
    
    # Validate port if not php
    if [[ "$app_port" != "php" ]] && ! validate_port "$app_port"; then
        print_error "Puerto inválido. Debe ser un número entre 1-65535."
        return
    fi
    
    # Confirmation
    echo -e "\n${BOLD}Resumen:${NC}"
    echo -e "  Dominio: ${CYAN}$domain${NC}"
    echo -e "  Ruta: ${CYAN}$site_path${NC}"
    if [[ "$app_port" == "php" ]]; then
        echo -e "  Stack: ${CYAN}Nginx + PHP-FPM${NC}"
    else
        echo -e "  Stack: ${CYAN}Reverse Proxy → localhost:$app_port${NC}"
    fi
    
    echo -e "\n¿Continuar? (s/n)"
    read -r confirm
    [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    
    print_info "Creando VHost para $domain..."
    
    if [[ "$webserver" == "nginx" ]]; then
        create_nginx_vhost "$domain" "$site_path" "$app_port"
    elif [[ "$webserver" == "apache" ]]; then
        create_apache_vhost "$domain" "$site_path" "$app_port"
    fi
}

create_nginx_vhost() {
    local domain="$1"
    local site_path="$2"
    local app_port="$3"
    local ssh_cmd=$(build_ssh_cmd)
    
    local config_content=""
    
    if [[ "$app_port" == "php" ]]; then
        # PHP-FPM configuration
        config_content="server {
    listen 80;
    server_name $domain;
    root $site_path;
    index index.php index.html index.htm;

    location / {
        try_files \\\$uri \\\$uri/ /index.php?\\\$query_string;
    }

    location ~ \\.php\$ {
        fastcgi_pass unix:/var/run/php/php-fpm.sock;
        fastcgi_index index.php;
        fastcgi_param SCRIPT_FILENAME \\\$document_root\\\$fastcgi_script_name;
        include fastcgi_params;
    }

    location ~ /\\.ht {
        deny all;
    }
}"
    else
        # Reverse proxy configuration
        config_content="server {
    listen 80;
    server_name $domain;

    location / {
        proxy_pass http://localhost:$app_port;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \\\$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \\\$host;
        proxy_cache_bypass \\\$http_upgrade;
        proxy_set_header X-Real-IP \\\$remote_addr;
        proxy_set_header X-Forwarded-For \\\$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \\\$scheme;
    }
}"
    fi
    
    # Create directory if needed
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mkdir -p $site_path"
    
    # Write config file
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "echo '$config_content' | sudo tee /etc/nginx/sites-available/$domain > /dev/null"
    
    # Enable site
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo ln -sf /etc/nginx/sites-available/$domain /etc/nginx/sites-enabled/$domain"
    
    # Test and reload
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo nginx -t"; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload nginx"
        print_success "VHost creado para $domain"
        print_info "Configura DNS: $domain → IP del servidor"
    else
        print_error "Error en la configuración de Nginx. Revisa la sintaxis."
    fi
}

create_apache_vhost() {
    local domain="$1"
    local site_path="$2"
    local app_port="$3"
    local ssh_cmd=$(build_ssh_cmd)
    
    local config_content=""
    
    if [[ "$app_port" == "php" ]]; then
        config_content="<VirtualHost *:80>
    ServerName $domain
    DocumentRoot $site_path

    <Directory $site_path>
        AllowOverride All
        Require all granted
    </Directory>

    ErrorLog \${APACHE_LOG_DIR}/$domain-error.log
    CustomLog \${APACHE_LOG_DIR}/$domain-access.log combined
</VirtualHost>"
    else
        config_content="<VirtualHost *:80>
    ServerName $domain

    ProxyPreserveHost On
    ProxyPass / http://localhost:$app_port/
    ProxyPassReverse / http://localhost:$app_port/

    ErrorLog \${APACHE_LOG_DIR}/$domain-error.log
    CustomLog \${APACHE_LOG_DIR}/$domain-access.log combined
</VirtualHost>"
    fi
    
    # Create directory
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mkdir -p $site_path"
    
    # Write config
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "echo '$config_content' | sudo tee /etc/apache2/sites-available/$domain.conf > /dev/null"
    
    # Enable site
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo a2ensite $domain.conf"
    
    # Reload
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apachectl configtest"; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload apache2"
        print_success "VHost creado para $domain"
    else
        print_error "Error en configuración de Apache."
    fi
}

#-------------------------------------------------------------------------------
# WIZARD IMPLEMENTATIONS
#-------------------------------------------------------------------------------

create_php_site_wizard() {
    local webserver="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "🐘 WIZARD: SITIO PHP"
    
    # Paso 1: Dominio
    echo -e "${BOLD}📍 Paso 1/${CYAN}3${NC}: Dominio${NC}\n"
    show_examples "example.com" "api.myapp.io"
    echo -e -n "${YELLOW}Dominio: ${NC}"
    read -r domain
    
    if [[ -z "$domain" ]]; then
        print_error "Dominio requerido."
        return
    fi
    
    # Paso 2: Opciones
    echo -e "\n${BOLD}📍 Paso 2/${CYAN}3${NC}: Opciones${NC}\n"
    
    echo -e "¿Es un proyecto Laravel? (s/n)"
    read -r is_laravel
    
    local install_ssl="n"
    echo -e "¿Instalar certificado SSL? (s/n) ${GREEN}[Recomendado]${NC}"
    read -r install_ssl
    
    # Paso 3: Confirmación
    echo -e "\n${BOLD}📍 Paso 3/${CYAN}3${NC}: Confirmación${NC}\n"
    echo -e "${BOLD}Resumen:${NC}"
    echo -e "  • Dominio: ${CYAN}$domain${NC}"
    echo -e "  • Ruta: ${CYAN}/var/www/$domain${NC}"
    echo -e "  • Stack: ${CYAN}Nginx + PHP-FPM${NC}"
    if [[ "$is_laravel" =~ ^[Ss]$ ]]; then
        echo -e "  • Framework: ${CYAN}Laravel${NC}"
    fi
    if [[ "$install_ssl" =~ ^[Ss]$ ]]; then
        echo -e "  • SSL: ${GREEN}Sí${NC}"
    fi
    
    echo -e "\n¿Continuar? (s/n)"
    read -r confirm
    [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    
    # Ejecución
    print_separator
    print_info "Configurando sitio PHP..."
    
    # 1. Crear VHost
    create_nginx_vhost "$domain" "/var/www/$domain" "php"
    
    # 2. Si es Laravel, configurar permisos
    if [[ "$is_laravel" =~ ^[Ss]$ ]]; then
        print_info "Configurando permisos para Laravel..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "
            if [ -d /var/www/$domain ]; then
                sudo chown -R www-data:www-data /var/www/$domain
                sudo chmod -R 755 /var/www/$domain
                if [ -d /var/www/$domain/storage ]; then
                    sudo chmod -R 775 /var/www/$domain/storage
                fi
                if [ -d /var/www/$domain/bootstrap/cache ]; then
                    sudo chmod -R 775 /var/www/$domain/bootstrap/cache
                fi
            fi
        " 2>/dev/null
    fi
    
    # 3. SSL si lo pidió
    if [[ "$install_ssl" =~ ^[Ss]$ ]]; then
        print_info "Esperando 5 segundos para que DNS se propague..."
        sleep 5
        
        # Instalar SSL con email por defecto
        local admin_email="admin@$domain"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo certbot --nginx -d $domain --non-interactive --agree-tos -m $admin_email --redirect" 2>/dev/null
        
        if [[ $? -eq 0 ]]; then
            print_success "✓ SSL instalado"
        else
            print_warning "⚠ SSL falló (puedes instalarlo después con Opción 14)"
        fi
    fi
    
    print_success "\n✓ Sitio PHP configurado exitosamente"
    
    # Next steps
    show_next_steps \
        "Subir archivos a: ${DIM}/var/www/$domain${NC}" \
        "Configurar DNS: ${DIM}A record → $(get_server_ip)${NC}" \
        "Si es Laravel: Configurar ${DIM}.env${NC} y ejecutar ${DIM}composer install${NC}"
}

create_node_site_wizard() {
    local webserver="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "📦 WIZARD: SITIO NODE.JS"
    
    # Paso 1: Dominio y puerto
    echo -e "${BOLD}📍 Paso 1/${CYAN}3${NC}: Configuración básica${NC}\n"
    
    show_examples "example.com" "api.myapp.io"
    echo -e -n "${YELLOW}Dominio: ${NC}"
    read -r domain
    
    if [[ -z "$domain" ]]; then
        print_error "Dominio requerido."
        return
    fi
    
    echo -e "\n${DIM}Puerto donde la aplicación Node.js escuchará${NC}"
    echo -e -n "${YELLOW}Puerto [3000]: ${NC}"
    read -r app_port
    app_port="${app_port:-3000}"
    
    # Paso 2: Opciones
    echo -e "\n${BOLD}📍 Paso 2/${CYAN}3${NC}: Opciones${NC}\n"
    
    echo -e "¿Usar PM2 para gestión de procesos? (s/n) ${GREEN}[Recomendado]${NC}"
    read -r use_pm2
    
    echo -e "¿Instalar certificado SSL? (s/n)"
    read -r install_ssl
    
    # Paso 3: Confirmación
    echo -e "\n${BOLD}📍 Paso 3/${CYAN}3${NC}: Confirmación${NC}\n"
    echo -e "${BOLD}Resumen:${NC}"
    echo -e "  • Dominio: ${CYAN}$domain${NC}"
    echo -e "  • Puerto: ${CYAN}$app_port${NC}"
    echo -e "  • Stack: ${CYAN}Nginx Reverse Proxy → Node.js${NC}"
    if [[ "$use_pm2" =~ ^[Ss]$ ]]; then
        echo -e "  • Gestión: ${CYAN}PM2${NC}"
    fi
    if [[ "$install_ssl" =~ ^[Ss]$ ]]; then
        echo -e "  • SSL: ${GREEN}Sí${NC}"
    fi
    
    echo -e "\n¿Continuar? (s/n)"
    read -r confirm
    [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    
    # Ejecución
    print_separator
    print_info "Configurando sitio Node.js..."
    
    # 1. Crear VHost con reverse proxy
    create_nginx_vhost "$domain" "/var/www/$domain" "$app_port"
    
    # 2. SSL si lo pidió
    if [[ "$install_ssl" =~ ^[Ss]$ ]]; then
        print_info "Instalando SSL..."
        sleep 3
        local admin_email="admin@$domain"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo certbot --nginx -d $domain --non-interactive --agree-tos -m $admin_email --redirect" 2>/dev/null
    fi
    
    print_success "\n✓ Sitio Node.js configurado exitosamente"
    
    # Next steps
    if [[ "$use_pm2" =~ ^[Ss]$ ]]; then
        show_next_steps \
            "Subir código a: ${DIM}/var/www/$domain${NC}" \
            "Instalar dependencias: ${DIM}cd /var/www/$domain && npm install${NC}" \
            "Iniciar con PM2: ${DIM}pm2 start app.js --name $domain${NC}" \
            "Guardar PM2: ${DIM}pm2 save && pm2 startup${NC}"
    else
        show_next_steps \
            "Subir código a: ${DIM}/var/www/$domain${NC}" \
            "Instalar dependencias: ${DIM}npm install${NC}" \
            "Iniciar aplicación en puerto: ${CYAN}$app_port${NC}" \
            "Configurar systemd service para auto-inicio"
    fi
}

create_static_site_wizard() {
    local webserver="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "🌐 WIZARD: SITIO ESTÁTICO"
    
    # Paso 1: Dominio
    echo -e "${BOLD}📍 Paso 1/${CYAN}2${NC}: Dominio${NC}\n"
    
    show_examples "example.com" "blog.mysite.com"
    echo -e -n "${YELLOW}Dominio: ${NC}"
    read -r domain
    
    if [[ -z "$domain" ]]; then
        print_error "Dominio requerido."
        return
    fi
    
    # Paso 2: Opciones
    echo -e "\n${BOLD}📍 Paso 2/${CYAN}2${NC}: Opciones${NC}\n"
    
    echo -e "¿Crear página HTML de ejemplo? (s/n)"
    read -r create_sample
    
    echo -e "¿Instalar certificado SSL? (s/n) ${GREEN}[Recomendado]${NC}"
    read -r install_ssl
    
    # Confirmación
    echo -e "\n${BOLD}Resumen:${NC}"
    echo -e "  • Dominio: ${CYAN}$domain${NC}"
    echo -e "  • Ruta: ${CYAN}/var/www/$domain${NC}"
    echo -e "  • Stack: ${CYAN}Nginx (archivos estáticos)${NC}"
    if [[ "$create_sample" =~ ^[Ss]$ ]]; then
        echo -e "  • Sample: ${CYAN}index.html${NC}"
    fi
    if [[ "$install_ssl" =~ ^[Ss]$ ]]; then
        echo -e "  • SSL: ${GREEN}Sí${NC}"
    fi
    
    echo -e "\n¿Continuar? (s/n)"
    read -r confirm
    [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    
    # Ejecución
    print_separator
    print_info "Configurando sitio estático..."
    
    # 1. Crear VHost simple (sin PHP)
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "
        sudo mkdir -p /var/www/$domain
        sudo chown -R www-data:www-data /var/www/$domain
        
        # Crear configuración Nginx básica
        sudo tee /etc/nginx/sites-available/$domain > /dev/null << 'VHOST_EOF'
server {
    listen 80;
    server_name $domain www.$domain;
    root /var/www/$domain;
    index index.html index.htm;

    location / {
        try_files \\\$uri \\\$uri/ =404;
    }
}
VHOST_EOF

        sudo ln -sf /etc/nginx/sites-available/$domain /etc/nginx/sites-enabled/
        sudo nginx -t && sudo systemctl reload nginx
    "
    
    # 2. Crear página de ejemplo si lo pidió
    if [[ "$create_sample" =~ ^[Ss]$ ]]; then
        print_info "Creando index.html de ejemplo..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "
            sudo tee /var/www/$domain/index.html > /dev/null << 'HTML_EOF'
<!DOCTYPE html>
<html lang=\"es\">
<head>
    <meta charset=\"UTF-8\">
    <meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\">
    <title>$domain</title>
    <style>
        body {
            font-family: system-ui, -apple-system, sans-serif;
            display: flex;
            align-items: center;
            justify-content: center;
            min-height: 100vh;
            margin: 0;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            text-align: center;
        }
        .container {
            max-width: 600px;
            padding: 2rem;
        }
        h1 { font-size: 3rem; margin: 0 0 1rem; }
        p { font-size: 1.2rem; opacity: 0.9; }
    </style>
</head>
<body>
    <div class=\"container\">
        <h1>🎉 ¡Sitio Activo!</h1>
        <p>Tu sitio <strong>$domain</strong> está funcionando correctamente.</p>
        <p style=\"font-size: 0.9rem; margin-top: 2rem; opacity: 0.7;\">
            Puedes reemplazar este archivo en: /var/www/$domain/index.html
        </p>
    </div>
</body>
</html>
HTML_EOF
            sudo chown www-data:www-data /var/www/$domain/index.html
        "
    fi
    
    # 3. SSL si lo pidió
    if [[ "$install_ssl" =~ ^[Ss]$ ]]; then
        print_info "Instalando SSL..."
        sleep 3
        local admin_email="admin@$domain"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo certbot --nginx -d $domain --non-interactive --agree-tos -m $admin_email --redirect" 2>/dev/null
        
        if [[ $? -eq 0 ]]; then
            print_success "✓ SSL instalado"
        fi
    fi
    
    print_success "\n✓ Sitio estático configurado exitosamente"
    
    # Next steps
    if [[ "$create_sample" =~ ^[Ss]$ ]]; then
        show_next_steps \
            "Visitar: ${CYAN}http://$domain${NC}" \
            "Subir archivos a: ${DIM}/var/www/$domain${NC}" \
            "Reemplazar index.html con tu contenido"
    else
        show_next_steps \
            "Subir archivos HTML/CSS/JS a: ${DIM}/var/www/$domain${NC}" \
            "Asegurarte de tener un ${DIM}index.html${NC}" \
            "Visitar: ${CYAN}http://$domain${NC}"
    fi
}

#-------------------------------------------------------------------------------
# DOMAIN PARKING MANAGER (NEW FEATURE)
#-------------------------------------------------------------------------------

domain_parking_manager() {
    local webserver="$1"
    
    print_header "🅿️  GESTOR DE PARKING DE DOMINIOS"
    echo -e "${CYAN}Asocia múltiples dominios al mismo sitio (alias)${NC}\n"
    
    # Step 1: Select VHost/Site
    print_info "Paso 1: Selecciona el sitio donde parquear dominios"
    
    local sites=()
    local site_names=()
    local ssh_cmd=$(build_ssh_cmd)
    
    if [[ "$webserver" == "nginx" ]]; then
        # Get list of nginx sites
        local raw_sites=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "ls /etc/nginx/sites-available/ 2>/dev/null")
        
        if [[ -z "$raw_sites" ]]; then
            print_error "No hay sitios configurados."
            return
        fi
        
        while IFS= read -r site; do
            if [[ -n "$site" && "$site" != "default" ]]; then
                sites+=("/etc/nginx/sites-available/$site")
                site_names+=("$site")
            fi
        done <<< "$raw_sites"
        
    elif [[ "$webserver" == "apache" ]]; then
        local config_dir="/etc/apache2/sites-available"
        local raw_sites=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "ls $config_dir/*.conf 2>/dev/null | xargs -n 1 basename 2>/dev/null")
        
        while IFS= read -r site; do
            if [[ -n "$site" && "$site" != "000-default.conf" ]]; then
                sites+=("$config_dir/$site")
                site_names+=("${site%.conf}")
            fi
        done <<< "$raw_sites"
    fi
    
    if [[ ${#sites[@]} -eq 0 ]]; then
        print_error "No hay sitios disponibles para parking."
        return
    fi
    
    echo -e "${BOLD}Sitios disponibles:${NC}"
    local i=1
    for name in "${site_names[@]}"; do
        echo -e "${GREEN} $i)${NC} $name"
        ((i++))
    done
    echo -e "${RED} 0)${NC} Cancelar\n"
    
    echo -e -n "${YELLOW}Selecciona el sitio: ${NC}"
    read -r site_choice
    
    if [[ "$site_choice" == "0" || "$site_choice" -gt "${#sites[@]}" ]]; then
        return
    fi
    
    local selected_site="${sites[$((site_choice-1))]}"
    local selected_name="${site_names[$((site_choice-1))]}"
    
    # Step 2: Show current domains and menu
    while true; do
        print_header "🅿️  PARKING: $selected_name"
        
        # Show current domains
        echo -e "${BOLD}Dominios actuales:${NC}"
        
        if [[ "$webserver" == "nginx" ]]; then
            # Extraer solo server_name (maneja archivos sin saltos de línea)
            local current_domains=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "
                grep -oP 'server_name\s+\K[^;]+' $selected_site | head -1
            ")
            echo -e "${CYAN}$current_domains${NC}\n"
        elif [[ "$webserver" == "apache" ]]; then
            local server_name=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "grep 'ServerName' $selected_site | awk '{print \$2}'")
            local server_alias=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "grep 'ServerAlias' $selected_site | sed 's/.*ServerAlias //'")
            echo -e "Principal: ${CYAN}$server_name${NC}"
            [[ -n "$server_alias" ]] && echo -e "Alias: ${CYAN}$server_alias${NC}"
            echo ""
        fi
        
        print_separator
        echo -e "${GREEN} 1)${NC} ➕ Agregar Dominio (Parking)"
        echo -e "${GREEN} 2)${NC} ➖ Eliminar Dominio"
        echo -e "${GREEN} 3)${NC} 📋 Ver Configuración Completa"
        echo -e "${RED} 0)${NC} Volver\n"
        
        echo -e -n "${YELLOW}Opción: ${NC}"
        read -r park_op
        
        case $park_op in
            1) add_parked_domain "$webserver" "$selected_site" "$selected_name" ;;
            2) remove_parked_domain "$webserver" "$selected_site" "$selected_name" ;;
            3) $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo cat $selected_site" ;;
            0) return ;;
        esac
        
        echo -e "\n${YELLOW}Presiona ENTER...${NC}"
        read -r
    done
}

add_parked_domain() {
    local webserver="$1"
    local config_file="$2"
    local site_name="$3"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "➕ AGREGAR DOMINIO PARQUEADO"
    
    # Contextual help
    show_feature_description "El domain parking permite que múltiples dominios apunten al mismo sitio web sin crear VHosts separados."
    
    show_use_cases \
        "Agregar www.$site_name al sitio principal" \
        "Redirigir un dominio antiguo al nuevo" \
        "Asociar múltiples TLDs (.com, .net, .org)"
    
    print_separator
    
    # Input with examples
    echo -e "${BOLD}Nuevo dominio a parquear:${NC}"
    show_examples "www.$site_name" "old-domain.com" "alias.$site_name"
    show_help_tip "No incluyas http:// ni https://"
    echo -e -n "${YELLOW}Dominio: ${NC}"
    read -r new_domain
    
    # Validate empty
    if [[ -z "$new_domain" ]]; then
        print_error "Dominio requerido."
        return
    fi
    
    # Validate format using new helper
    if ! validate_domain "$new_domain"; then
        print_warning "El formato del dominio parece inválido."
        echo -e "¿Continuar de todos modos? (s/n)"
        read -r confirm
        [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    fi
    
    # Check if domain already exists
    print_info "Verificando si el dominio ya existe..."
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -wq '$new_domain' $config_file"; then
        print_error "El dominio $new_domain ya está configurado en este sitio."
        return
    fi
    
    print_info "Agregando $new_domain al sitio $site_name..."
    
    if [[ "$webserver" == "nginx" ]]; then
        # Crear backup
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo cp $config_file ${config_file}.bak"
        
        # Agregar dominio al server_name (antes del punto y coma)
        # Patrón que funciona tanto con archivos multi-línea como de una sola línea
        # No usa ^ ni $ porque en archivos de una sola línea no coinciden con server_name
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "
            sudo sed -i 's/\(server_name[[:space:]][[:space:]]*[^;]*\);/\1 $new_domain;/' $config_file
        "
        
        # Test config
        print_info "Validando configuración de Nginx..."
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo nginx -t 2>&1"; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload nginx"
            print_success "✓ Dominio $new_domain agregado exitosamente.\n"
            
            # Mostrar la línea actualizada (maneja archivos sin saltos de línea)
            local updated_line=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "
                grep -oP 'server_name\s+[^;]+' $config_file | head -1
            ")
            echo -e "${CYAN}Configuración actualizada:${NC}"
            echo -e "${GREEN}    $updated_line;${NC}\n"
            
            # Verificar que el dominio realmente está ahí
            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -q 'server_name.*$new_domain' $config_file"; then
                print_success "✓ Verificación: Dominio confirmado en el archivo\n"
            else
                print_warning "⚠ Advertencia: El dominio se agregó pero no se pudo verificar automáticamente\n"
            fi
            
            # Next steps with specific IP
            local server_ip=$(get_server_ip)
            
            show_next_steps \
                "Configurar DNS para $new_domain:" \
                "  ${DIM}Tipo: A  |  Nombre: @  |  Valor: $server_ip  |  TTL: 3600${NC}" \
                "Esperar propagación DNS (~1 hora)" \
                "Verificar con: ${DIM}dig +short $new_domain${NC}" \
                "Renovar certificado SSL si lo tienes: Menú → Opción 14 → Renovar Certificados"
            
            # Proactive SSL Flow (NEW)
            echo -e "\n¿Deseas solicitar/actualizar el certificado SSL (Let's Encrypt) para incluir '$new_domain' ahora mismo? (s/n)"
            read -r ssl_now
            if [[ "$ssl_now" =~ ^[Ss]$ ]]; then
                ssl_manager
            fi
        else
            print_error "✗ Error en configuración. Restaurando backup..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mv ${config_file}.bak $config_file"
            
            # Mostrar el error específico
            echo -e "\n${RED}Error de Nginx:${NC}"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo nginx -t 2>&1 | tail -5"
        fi
        
    elif [[ "$webserver" == "apache" ]]; then
        # Crear backup
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo cp $config_file ${config_file}.bak"
        
        # Check if ServerAlias exists
        local has_alias=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -c 'ServerAlias' $config_file")
        
        if [[ "$has_alias" == "0" ]]; then
            # Add ServerAlias after ServerName
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "
                sudo sed -i '/ServerName/ a\    ServerAlias $new_domain' $config_file
            "
        else
            # Append to existing ServerAlias
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "
                sudo sed -i '/ServerAlias/ s/$/ $new_domain/' $config_file
            "
        fi
        
        # Test and reload
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apachectl configtest 2>&1"; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload apache2"
            print_success "✓ Dominio $new_domain parqueado exitosamente.\n"
            
            # Mostrar configuración
            local updated_config=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -E 'ServerName|ServerAlias' $config_file | head -3")
            echo -e "${CYAN}Configuración actualizada:${NC}"
            echo -e "${GREEN}$updated_config${NC}\n"
            
            # Next steps
            local server_ip=$(get_server_ip)
            
            show_next_steps \
                "Configurar DNS para $new_domain → $server_ip" \
                "Esperar propagación DNS (~1 hora)" \
                "Renovar certificado SSL (Opción 14)"
            
            # Proactive SSL Flow (NEW)
            echo -e "\n¿Deseas solicitar/actualizar el certificado SSL (Let's Encrypt) para incluir '$new_domain' ahora mismo? (s/n)"
            read -r ssl_now
            if [[ "$ssl_now" =~ ^[Ss]$ ]]; then
                ssl_manager
            fi
        else
            print_error "✗ Error. Restaurando backup..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mv ${config_file}.bak $config_file"
            
            # Mostrar el error
            echo -e "\n${RED}Error de Apache:${NC}"
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apachectl configtest 2>&1 | tail -5"
        fi
    fi
}

remove_parked_domain() {
    local webserver="$1"
    local config_file="$2"
    local site_name="$3"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "➖ ELIMINAR DOMINIO PARQUEADO"
    
    echo -e "Dominio a eliminar:"
    read -r remove_domain
    
    if [[ -z "$remove_domain" ]]; then
        print_error "Dominio requerido."
        return
    fi
    
    print_warning "¿Estás seguro de eliminar $remove_domain? (s/n)"
    read -r confirm
    [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    
    if [[ "$webserver" == "nginx" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "
            sudo sed -i.bak 's/ $remove_domain//' $config_file
        "
        
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo nginx -t"; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload nginx"
            print_success "Dominio eliminado."
        else
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mv $config_file.bak $config_file"
            print_error "Error al eliminar."
        fi
        
    elif [[ "$webserver" == "apache" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "
            sudo sed -i.bak 's/ $remove_domain//' $config_file
        "
        
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apachectl configtest"; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload apache2"
            print_success "Dominio eliminado."
        else
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo mv $config_file.bak $config_file"
            print_error "Error."
        fi
    fi
}

#-------------------------------------------------------------------------------
# EDIT VHOST
#-------------------------------------------------------------------------------

edit_vhost() {
    local webserver="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "✏️  EDITAR VHOST"
    
    # Usar selector interactivo
    local site_name
    site_name=$(select_site_interactive "$webserver" "Selecciona el sitio a editar")
    
    if [[ -z "$site_name" ]]; then
        print_info "Operación cancelada."
        return
    fi
    
    local config_path=""
    
    if [[ "$webserver" == "nginx" ]]; then
        config_path="/etc/nginx/sites-available/$site_name"
    elif [[ "$webserver" == "apache" ]]; then
        config_path="/etc/apache2/sites-available/$site_name.conf"
    fi
    
    # Crear backup antes de editar
    print_info "Creando backup de la configuración..."
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo cp $config_path ${config_path}.bak.$(date +%Y%m%d_%H%M%S)"
    
    print_info "Abriendo editor nano en remoto..."
    echo -e "${YELLOW}💡 Tip: Ctrl+X para salir, Y para guardar${NC}\n"
    ssh -t -p ${VPS_PORT} ${VPS_USER}@${VPS_IP} "sudo nano $config_path"
    
    echo ""
    print_info "¿Deseas validar y recargar el servidor web? (s/n)"
    read -r reload
    
    if [[ "$reload" =~ ^[Ss]$ ]]; then
        if [[ "$webserver" == "nginx" ]]; then
            print_info "Validando configuración de Nginx..."
            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo nginx -t"; then
                print_success "✓ Configuración válida"
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload nginx"
                print_success "Nginx recargado exitosamente"
            else
                print_error "✗ Error en configuración. No se recargó Nginx."
                print_warning "Puedes restaurar el backup con: sudo cp ${config_path}.bak.* $config_path"
            fi
        else
            print_info "Validando configuración de Apache..."
            if $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apachectl configtest"; then
                print_success "✓ Configuración válida"
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl reload apache2"
                print_success "Apache recargado exitosamente"
            else
                print_error "✗ Error en configuración. No se recargó Apache."
                print_warning "Puedes restaurar el backup con: sudo cp ${config_path}.bak.* $config_path"
            fi
        fi
    fi
}

#-------------------------------------------------------------------------------
# DELETE VHOST
#-------------------------------------------------------------------------------

delete_vhost() {
    local webserver="$1"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "🗑️  ELIMINAR VHOST"
    
    # Usar selector interactivo
    local site_name
    site_name=$(select_site_interactive "$webserver" "Selecciona el sitio a ELIMINAR")
    
    if [[ -z "$site_name" ]]; then
        print_info "Operación cancelada."
        return
    fi
    
    # Mostrar información del sitio antes de eliminar
    echo ""
    print_warning "⚠️  ADVERTENCIA: Eliminarás el VHost: ${BOLD}$site_name${NC}"
    
    if [[ "$webserver" == "nginx" ]]; then
        local domain_info=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "
            grep 'server_name' /etc/nginx/sites-available/$site_name 2>/dev/null | head -1 | sed 's/.*server_name //; s/;//'
        ")
        echo -e "${CYAN}Dominios:${NC} $domain_info"
    elif [[ "$webserver" == "apache" ]]; then
        local domain_info=$($ssh_cmd "${VPS_USER}@${VPS_IP}" "
            grep 'ServerName' /etc/apache2/sites-available/$site_name.conf 2>/dev/null | head -1 | awk '{print \$2}'
        ")
        echo -e "${CYAN}Dominio:${NC} $domain_info"
    fi
    
    echo ""
    print_warning "Esto NO eliminará los archivos del sitio, solo la configuración del servidor web."
    echo -e "\n${YELLOW}Para confirmar, escribe exactamente:${NC} ${BOLD}${RED}ELIMINAR${NC}"
    read -r confirm
    
    if [[ "$confirm" != "ELIMINAR" ]]; then
        print_info "Cancelado. No se eliminó nada."
        return
    fi
    
    # Crear backup antes de eliminar
    print_info "Creando backup antes de eliminar..."
    
    if [[ "$webserver" == "nginx" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "
            sudo cp /etc/nginx/sites-available/$site_name /tmp/${site_name}.backup.$(date +%Y%m%d_%H%M%S) 2>/dev/null
            sudo rm -f /etc/nginx/sites-enabled/$site_name
            sudo rm -f /etc/nginx/sites-available/$site_name
            sudo nginx -t && sudo systemctl reload nginx
        "
    elif [[ "$webserver" == "apache" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "
            sudo cp /etc/apache2/sites-available/$site_name.conf /tmp/${site_name}.backup.$(date +%Y%m%d_%H%M%S) 2>/dev/null
            sudo a2dissite $site_name.conf 2>/dev/null
            sudo rm -f /etc/apache2/sites-available/$site_name.conf
            sudo apachectl configtest && sudo systemctl reload apache2
        "
    fi
    
    print_success "✓ VHost eliminado: $site_name"
    print_info "Backup guardado en: /tmp/${site_name}.backup.*"
}

#-------------------------------------------------------------------------------
# OPTION 14: SSL MANAGER
#-------------------------------------------------------------------------------

ssl_manager() {
    print_header "🔒 GESTOR DE CERTIFICADOS SSL"
    
    echo -e "${GREEN} 1)${NC} 🎯 Instalar SSL para un Dominio (Let's Encrypt)"
    echo -e "${GREEN} 2)${NC} 📋 Listar Certificados Instalados"
    echo -e "${GREEN} 3)${NC} 🔄 Renovar Certificados (Manual)"
    echo -e "${GREEN} 4)${NC} ⚙️  Configurar Auto-Renovación (Cron)"
    echo -e "${RED} 0)${NC} Volver\n"
    
    echo -e -n "${YELLOW}Opción: ${NC}"
    read -r ssl_op
    
    case $ssl_op in
        1) install_ssl_cert ;;
        2) list_ssl_certs ;;
        3) renew_ssl_certs ;;
        4) setup_ssl_cron ;;
        0) return ;;
    esac
}

install_ssl_cert() {
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "🎯 INSTALAR CERTIFICADO SSL"
    
    show_feature_description "Let's Encrypt proporciona certificados SSL/TLS gratuitos para habilitar HTTPS en tu sitio."
    
    # Input domain y email con ejemplos
    echo -e "${BOLD}Dominio para SSL:${NC}"
    show_examples "example.com" "www.example.com" "api.myapp.io"
    show_help_tip "El dominio debe estar apuntando al servidor"
    echo -e -n "${YELLOW}Dominio: ${NC}"
    read -r domain
    
    if [[ -z "$domain" ]]; then
        print_error "Dominio requerido."
        return
    fi
    
    # Validate domain
    if ! validate_domain "$domain"; then
        print_warning "El formato del dominio parece inválido."
        echo -e "¿Continuar de todos modos? (s/n)"
        read -r confirm
        [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    fi
    
    echo -e "\n${BOLD}Email de contacto:${NC}"
    echo -e "${DIM}   Para notificaciones de renovación y avisos importantes${NC}"
    show_examples "admin@$domain" "webmaster@$domain"
    echo -e -n "${YELLOW}Email: ${NC}"
    read -r email
    
    if [[ -z "$email" ]]; then
        print_error "Email requerido."
        return
    fi
    
    # Validate email
    if ! validate_email "$email"; then
        print_warning "El formato del email parece inválido."
        echo -e "¿Continuar de todos modos? (s/n)"
        read -r confirm
        [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    fi
    
    # PRE-FLIGHT CHECKS
    print_separator
    echo -e "\n${BOLD}${CYAN}🔍 VERIFICACIONES PREVIAS${NC}\n"
    
    local checks_passed=true
    local warnings=0
    
    # Check 1: DNS
    echo -n "Verificando DNS... "
    if check_dns_points_here "$domain"; then
        local server_ip=$(get_server_ip)
        print_success "✓ DNS correcto ($server_ip)"
    else
        local server_ip=$(get_server_ip)
        local dns_ip=$(dig +short "$domain" @8.8.8.8 2>/dev/null | grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' | head -1)
        print_error "✗ DNS no apunta a este servidor"
        echo -e "  ${YELLOW}IP del servidor: $server_ip${NC}"
        if [[ -n "$dns_ip" ]]; then
            echo -e "  ${YELLOW}DNS actual: $dns_ip${NC}"
        else
            echo -e "  ${YELLOW}DNS actual: No resuelve${NC}"
        fi
        checks_passed=false
    fi
    
    # Check 2: Port 80
    echo -n "Verificando puerto 80... "
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "ss -tulpn 2>/dev/null | grep -q ':80 ' || netstat -tulpn 2>/dev/null | grep -q ':80 '"; then
        print_success "✓ Puerto accesible"
    else
        print_warning "⚠ Puerto 80 no detectado"
        ((warnings++))
    fi
    
    # Check 3: Port 443
    echo -n "Verificando puerto 443... "
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "ss -tulpn 2>/dev/null | grep -q ':443 ' || netstat -tulpn 2>/dev/null | grep -q ':443 '"; then
        print_success "✓ Puerto accesible"
    else
        print_warning "⚠ Puerto 443 no detectado (se configurará automáticamente)"
        ((warnings++))
    fi
    
    # Check 4: VHost exists
    echo -n "Verificando VHost... "
    local webserver=$(detect_webserver)
    local vhost_exists=false
    
    if [[ "$webserver" == "nginx" ]]; then
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f /etc/nginx/sites-available/$domain ]"; then
            vhost_exists=true
        fi
    elif [[ "$webserver" == "apache" ]]; then
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -f /etc/apache2/sites-available/$domain.conf ] || [ -f /etc/httpd/conf.d/$domain.conf ]"; then
            vhost_exists=true
        fi
    fi
    
    if [[ "$vhost_exists" == "true" ]]; then
        print_success "✓ VHost configurado"
    else
        print_warning "⚠ VHost no encontrado para $domain"
        echo -e "  ${DIM}El certificado se instalará de todos modos${NC}"
        ((warnings++))
    fi
    
    # Check 5: Certbot installed
    echo -n "Verificando Certbot... "
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v certbot > /dev/null"; then
        print_success "✓ Instalado"
    else
        print_warning "⚠ Certbot no instalado"
        echo -e "  ${CYAN}Se instalará automáticamente${NC}"
        
        # Install Certbot
        print_info "\nInstalando Certbot..."
        local os_id=$(get_remote_os)
        get_os_info "$os_id"
        
        if [[ "$PKG_MANAGER" == "apt-get" ]]; then
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get update && sudo apt-get install -y certbot python3-certbot-nginx" >/dev/null 2>&1
        else
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo dnf install -y certbot python3-certbot-nginx" >/dev/null 2>&1
        fi
        
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v certbot > /dev/null"; then
            print_success "✓ Certbot instalado exitosamente"
        else
            print_error "✗ Falló la instalación de Certbot"
            checks_passed=false
        fi
    fi
    
    echo ""
    
    # Resumen de verificaciones
    if [[ "$checks_passed" == "false" ]]; then
        print_error "Algunas verificaciones críticas fallaron."
        echo -e "\n${YELLOW}¿Deseas continuar de todos modos?${NC} (s/n)"
        read -r confirm
        [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    elif [[ $warnings -gt 0 ]]; then
        print_warning "Se detectaron $warnings advertencia(s)."
        echo -e "\n${YELLOW}¿Continuar con la instalación?${NC} (s/n)"
        read -r confirm
        [[ ! "$confirm" =~ ^[Ss]$ ]] && return
    else
        print_success "✓ Todas las verificaciones pasaron"
        echo ""
    fi
    
    # Instalar certificado
    print_separator
    show_operation_progress "Obteniendo certificado SSL para $domain" "1-2 minutos"
    
    if [[ "$webserver" == "nginx" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo certbot --nginx -d $domain --non-interactive --agree-tos -m $email --redirect"
    elif [[ "$webserver" == "apache" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo certbot --apache -d $domain --non-interactive --agree-tos -m $email --redirect"
    fi
    
    if [[ $? -eq 0 ]]; then
        print_success "\n✓ Certificado SSL instalado exitosamente para $domain"
        
        show_next_steps \
            "El sitio ahora usa HTTPS automáticamente" \
            "Visitar: ${CYAN}https://$domain${NC}" \
            "El certificado se renovará automáticamente cada 90 días" \
            "Puedes verificar certificados: Menú → Opción 14 → Listar Certificados"
    else
        print_error "\n✗ Falló la instalación del certificado"
        
        echo -e "\n${BOLD}Posibles causas:${NC}"
        echo "  • DNS no apunta correctamente al servidor"
        echo "  • Puerto 80 bloqueado por firewall"
        echo "  • VHost no configurado correctamente"
        echo "  • Límite de intentos de Let's Encrypt alcanzado"
        
        show_next_steps \
            "Verificar DNS: ${DIM}dig +short $domain${NC}" \
            "Verificar firewall: ${DIM}sudo ufw status${NC}" \
            "Intentar nuevamente en unos minutos"
    fi
}

list_ssl_certs() {
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "📋 CERTIFICADOS INSTALADOS"
    
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo certbot certificates"
}

renew_ssl_certs() {
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "🔄 RENOVAR CERTIFICADOS"
    print_info "Intentando renovar todos los certificados..."
    
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo certbot renew"
    
    print_success "Proceso de renovación completado."
}

setup_ssl_cron() {
    local ssh_cmd=$(build_ssh_cmd)
    
    print_header "⚙️  CONFIGURAR AUTO-RENOVACIÓN"
    print_info "Configurando cron para renovación automática..."
    
    # Add cron job (runs twice daily)
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "
        (crontab -l 2>/dev/null | grep -v 'certbot renew'; echo '0 0,12 * * * certbot renew --quiet --post-hook \"systemctl reload nginx\"') | crontab -
    "
    
    print_success "Cron job configurado: Renovación automática 2 veces al día."
}

#-------------------------------------------------------------------------------
# OPTION 15: WEBSERVER CONTROL PANEL
#-------------------------------------------------------------------------------

webserver_control_panel() {
    print_header "🌀 CONTROL DE SERVIDOR WEB"
    
    local webserver=$(detect_webserver)
    
    if [[ "$webserver" == "none" ]]; then
        print_error "No hay servidor web activo."
        return
    fi
    
    echo -e "Servidor: ${CYAN}${webserver^^}${NC}\n"
    
    echo -e "${GREEN} 1)${NC} 📊 Ver Estado del Servidor"
    echo -e "${GREEN} 2)${NC} 🔄 Reiniciar Servidor Web"
    echo -e "${GREEN} 3)${NC} ⏹️  Detener Servidor Web"
    echo -e "${GREEN} 4)${NC} ▶️  Iniciar Servidor Web"
    echo -e "${GREEN} 5)${NC} 🔍 Test de Configuración"
    echo -e "${GREEN} 6)${NC} 📜 Ver Error Log (últimas 50 líneas)"
    echo -e "${GREEN} 7)${NC} 📈 Ver Access Log (últimas 50 líneas)"
    echo -e "${RED} 0)${NC} Volver\n"
    
    echo -e -n "${YELLOW}Opción: ${NC}"
    read -r ws_op
    
    local ssh_cmd=$(build_ssh_cmd)
    local service_name=""
    
    [[ "$webserver" == "nginx" ]] && service_name="nginx"
    [[ "$webserver" == "apache" ]] && service_name="apache2"
    
    case $ws_op in
        1) 
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl status $service_name"
            ;;
        2) 
            print_info "Reiniciando $webserver..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl restart $service_name"
            print_success "Reiniciado."
            ;;
        3) 
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl stop $service_name"
            print_warning "Servidor detenido."
            ;;
        4) 
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl start $service_name"
            print_success "Servidor iniciado."
            ;;
        5) 
            if [[ "$webserver" == "nginx" ]]; then
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo nginx -t"
            else
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apachectl configtest"
            fi
            ;;
        6) 
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo tail -n 50 /var/log/$service_name/error.log"
            ;;
        7) 
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo tail -n 50 /var/log/$service_name/access.log"
            ;;
        0) return ;;
    esac
}

#-------------------------------------------------------------------------------
# QUICK INSTALLERS
#-------------------------------------------------------------------------------

install_nginx_quick() {
    local ssh_cmd=$(build_ssh_cmd)
    local os_id=$(get_remote_os)
    get_os_info "$os_id"
    
    print_info "Instalando Nginx..."
    
    if [[ "$PKG_MANAGER" == "apt-get" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get update && sudo apt-get install -y nginx"
    elif [[ "$PKG_MANAGER" == "dnf" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo dnf install -y nginx"
    else
        print_error "Package manager no soportado."
        return 1
    fi
    
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl enable nginx && sudo systemctl start nginx"
    print_success "Nginx instalado y en ejecución."
}

install_apache_quick() {
    local ssh_cmd=$(build_ssh_cmd)
    local os_id=$(get_remote_os)
    get_os_info "$os_id"
    
    print_info "Instalando Apache..."
    
    if [[ "$PKG_MANAGER" == "apt-get" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get update && sudo apt-get install -y apache2"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl enable apache2 && sudo systemctl start apache2"
    elif [[ "$PKG_MANAGER" == "dnf" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo dnf install -y httpd"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl enable httpd && sudo systemctl start httpd"
    fi
    
    print_success "Apache instalado y en ejecución."
}
