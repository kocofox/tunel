#!/usr/bin/env bash

#===============================================================================
# REMOTE WEB SERVER MODULE
# Nginx, Apache, SSL, VHosts
#===============================================================================

check_web_server_status() {
    local ssh_cmd=$(build_ssh_cmd)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "systemctl is-active --quiet nginx"; then
        print_success "Nginx está corriendo"
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "systemctl is-active --quiet apache2"; then
        print_success "Apache está corriendo"
    else
        print_warning "No se detectó servidor web activo"
    fi
}

install_native_stack() {
    print_header "INSTALADOR DE SERVIDOR WEB"
    local ssh_cmd=$(build_ssh_cmd)
    local os_id=$(get_remote_os)
    get_os_info "$os_id"
    
    echo -e "Instalar:\n1) Nginx (Recomendado)\n2) Apache"
    read -r ch
    local pkg=""
    case $ch in
        1) pkg="nginx" ;;
        2) pkg=$([[ "$PKG_MANAGER" == "apt-get" ]] && echo "apache2" || echo "httpd") ;;
        *) return ;;
    esac
    
    print_info "Instalando $pkg en $os_id..."
    if [[ "$PKG_MANAGER" == "apt-get" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "apt-get update && apt-get install -y $pkg"
    elif [[ "$PKG_MANAGER" == "dnf" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "dnf install -y $pkg"
    fi
}

native_vhost_manager() {
    print_header "VHOST MANAGER"
    local ssh_cmd=$(build_ssh_cmd)
    echo -e "1) Crear VHost Nginx\n2) Listar sitios"
    read -r ch
    
    if [[ "$ch" == "1" ]]; then
        echo "Dominio:"
        read -r domain
        echo "Puerto Proxy (ej: 3000 o php-fpm):"
        read -r port
        # Template simplificado
        local config="server { listen 80; server_name $domain; location / { proxy_pass http://localhost:$port; } }"
        # Write remote file logic (simplified for module porting)
        local tmp_file="/tmp/$domain"
        echo "$config" > "$tmp_file"
        local scp_cmd=$(build_scp_cmd)
        $scp_cmd "$tmp_file" "${VPS_USER}@${VPS_IP}:/etc/nginx/sites-available/$domain"
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "ln -s /etc/nginx/sites-available/$domain /etc/nginx/sites-enabled/ && systemctl reload nginx"
        rm "$tmp_file"
        print_success "VHost creado para $domain"
    fi
}

install_native_ssl_wizard() {
    print_header "🔒 WIZARD: CERTIFICADOS SSL (Certbot)"
    local ssh_cmd=$(build_ssh_cmd)
    
    echo "Dominio:"
    read -r domain
    echo "Email:"
    read -r email
    
    # Install certbot logic
    local os_id=$(get_remote_os)
    get_os_info "$os_id"
    if [[ "$PKG_MANAGER" == "apt-get" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "apt-get install -y certbot python3-certbot-nginx"
    else
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "dnf install -y certbot python3-certbot-nginx"
    fi
    
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "certbot --nginx -d $domain --non-interactive --agree-tos -m $email --redirect"
    print_success "Certbot ejecutado."
}

web_server_menu() {
    print_header "🌐 WEB SERVER MANAGER"
    echo -e "1) Estado del Servidor"
    echo -e "2) Instalar Nginx/Apache"
    echo -e "3) Gestionar VHosts"
    echo -e "4) Instalar SSL (Certbot)"
    echo -e "0) Volver"
    read -r op
    case $op in
        1) check_web_server_status ;;
        2) install_native_stack ;;
        3) native_vhost_manager ;;
        4) install_native_ssl_wizard ;;
        0) return ;;
    esac
}
