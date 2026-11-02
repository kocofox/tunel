#!/usr/bin/env bash
#===============================================================================
#          FILE: lib/novice_wizards.sh
#   DESCRIPTION: Asistentes Guiados de 1-Clic e Intención para Novatos
#===============================================================================

# Doctor 1-Clic: Diagnóstico e Inspección Automática del VPS
wizard_vps_doctor() {
    clear
    print_header "🩺 ASISTENTE DOCTOR VPS (Diagnóstico 1-Clic)"
    echo -e "${WHITE}Escaneando el estado del servidor remoto...${NC}\n"
    
    if ! check_ssh_connection; then
        print_error "No hay conexión con el VPS (${VPS_USER}@${VPS_IP}:${VPS_PORT})."
        echo -e "${YELLOW}Te sugerimos revisar la Opción 25 (Configurar VPS).${NC}"
        return 1
    fi
    
    print_info "1. Verificando espacio en disco en VPS..."
    local disk_usage
    disk_usage=$(execute_remote "df -h / | tail -n 1 | awk '{print \$5}'")
    echo -e "   Uso de disco actual: ${BOLD}${YELLOW}${disk_usage}${NC}"
    
    print_info "2. Verificando estado de Servidores Web (Nginx / Apache)..."
    local nginx_status apache_status
    nginx_status=$(execute_remote "systemctl is-active nginx 2>/dev/null || echo 'inactive'")
    apache_status=$(execute_remote "systemctl is-active httpd 2>/dev/null || systemctl is-active apache2 2>/dev/null || echo 'inactive'")
    
    echo -e "   Nginx: ${GREEN}${nginx_status}${NC} | Apache: ${GREEN}${apache_status}${NC}"
    
    print_info "3. Auditando permisos de Sockets PHP-FPM..."
    local bad_sockets
    bad_sockets=$(execute_remote "find /opt/alt/php-fpm*/usr/var/run/ -name '*.sock' ! -perm 0666 2>/dev/null | wc -l")
    
    if [[ "$bad_sockets" -gt 0 ]]; then
        print_warning "Se detectaron $bad_sockets sockets PHP con permisos restrictivos (Causa común de error 500/503)."
        echo -e "\n¿Deseas aplicar la reparación automática de 1-clic a los sockets?"
        if tui_confirm "REPARACIÓN AUTOMÁTICA DE SOCKETS" "Corregir permisos de sockets PHP-FPM a 0666"; then
            execute_remote "chmod 0666 /opt/alt/php-fpm*/usr/var/run/*.sock 2>/dev/null || true"
            print_success "Permisos de sockets PHP ajustados correctamente a 0666."
        fi
    else
        print_success "Todos los sockets PHP-FPM tienen permisos saludables (0666)."
    fi
    
    echo -e "\n${GREEN}✔ Diagnóstico completado.${NC}"
}

# Picker Interactivo de Sitios Remotos (Reemplaza escribir rutas manualmente)
wizard_pick_remote_site() {
    print_info "Obteniendo lista de sitios alojados en el VPS..."
    local sites_raw
    sites_raw=$(execute_remote "ls -d /home/*/public_html 2>/dev/null | cut -d'/' -f3")
    
    if [[ -z "$sites_raw" ]]; then
        print_error "No se encontraron sitios en /home/*/public_html"
        return 1
    fi
    
    local site_array=()
    while IFS= read -r user; do
        [[ -n "$user" ]] && site_array+=("🌐 Sitio: ${user}|Carpeta: /home/${user}/public_html|${user}")
    done <<< "$sites_raw"
    
    local selected_site
    selected_site=$(tui_select_menu "SELECCIONA UN SITIO WEB DEL VPS" "${site_array[@]}")
    echo "$selected_site"
}
