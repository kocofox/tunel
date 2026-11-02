#!/usr/bin/env bash

#===============================================================================
# REMOTE SYSTEM MODULE
# Info, Audits, Logs, Updates, Security
#===============================================================================

server_info_extended() {
    print_header "🔍 INFORMACIÓN DEL SERVIDOR"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_info "Obteniendo métricas..."
    echo -e "\n${BOLD}${CYAN}═══ SISTEMA ═══${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "uname -a"
    
    echo -e "\n${BOLD}${CYAN}═══ RECURSOS ═══${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "free -h | head -2 | tail -1"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "df -h / | tail -1"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "uptime"
    
    print_separator
}

full_stack_audit() {
    print_header "🔬 AUDITORÍA DEL SISTEMA (FULL STACK SCANNER)"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_info "Escaneando servidor remoto..."
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "bash -s" <<'EOF'
    # Remote script logic
    G="\e[32m"; R="\e[31m"; Y="\e[33m"; B="\e[1m"; N="\e[0m"
    check_status() {
        if systemctl is-active --quiet "$1"; then echo -e "${G}[Running]${N}";
        elif command -v "$1" >/dev/null; then echo -e "${R}[Stopped]${N}";
        else echo -e "${N}[Not Installed]${N}"; fi
    }
    echo -e "\n${B}═══ 🖥️  OS & KERNEL ═══${N}"
    if [ -f /etc/os-release ]; then grep PRETTY_NAME /etc/os-release | cut -d= -f2 | tr -d '"'; else uname -sr; fi
    uname -r
    
    echo -e "\n${B}═══ 🌐 WEB SERVERS ═══${N}"
    echo -n "Nginx:  "; check_status nginx
    echo -n "Apache: "; check_status apache2
    echo -n "Caddy:  "; check_status caddy
    
    echo -e "\n${B}═══ 💾 DATABASES ═══${N}"
    echo -n "MySQL:  "; check_status mysql
    echo -n "Postgres:"; check_status postgresql
    echo -n "Redis:  "; check_status redis-server
    
    echo -e "\n${B}═══ ⚡ RUNTIMES ═══${N}"
    echo -n "PHP:    "; if command -v php >/dev/null; then php -v | head -n1; else echo "No"; fi
    echo -n "Node:   "; if command -v node >/dev/null; then node -v; else echo "No"; fi
    echo -n "Docker: "; check_status docker
    
    echo -e "\n${B}═══ 🔥 FIREWALL ═══${N}"
    if command -v ufw >/dev/null; then ufw status | head -n 1; 
    elif command -v firewall-cmd >/dev/null; then firewall-cmd --state;
    else echo "None/IPTables"; fi
EOF
    print_separator
}

security_audit() {
    print_header "🛡️  AUDITORÍA DE SEGURIDAD DEL VPS"
    
    echo -e "${BOLD}${WHITE}Este análisis buscará signos de compromiso en el servidor${NC}\n"
    local ssh_cmd=$(build_ssh_cmd)
    
    echo -e "${BOLD}${WHITE}¿Qué análisis deseas ejecutar?${NC}"
    echo -e "1) Análisis rápido (recomendado)"
    echo -e "2) Análisis completo"
    echo -e "3) Verificar usuarios y SSH"
    echo -e "4) Verificar red"
    echo -e "5) Buscar archivos sospechosos"
    echo -e "0) Volver"
    read -r audit_choice
    
    case $audit_choice in
        1) run_quick_audit "$ssh_cmd" ;;
        2) run_full_audit "$ssh_cmd" ;;
        3) check_users_ssh "$ssh_cmd" ;;
        4) check_network "$ssh_cmd" ;;
        5) check_suspicious_files "$ssh_cmd" ;;
        0) return ;;
    esac
}

run_quick_audit() {
    local ssh_cmd="$1"
    print_header "🔍 ANÁLISIS RÁPIDO DE SEGURIDAD"
    
    # 1. Procesos sospechosos
    echo -e "\n${BOLD}${CYAN}═══ PROCESOS SOSPECHOSOS ═══${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ps aux | grep -iE 'xmrig|minerd|kdevtmpfsi|kinsing|.hide|cryptonight|stratum|pool\.' | grep -v grep" >/dev/null && \
    echo -e "${RED}⚠️  ALERTA: Procesos sospechosos detectados${NC}" || echo -e "${GREEN}✔ No se detectaron procesos de minería conocidos${NC}"
    
    # 2. Usuarios UID 0
    echo -e "\n${BOLD}${CYAN}═══ USUARIOS ROOT EXTRA ═══${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "awk -F: '\$3==0 {print \$1}' /etc/passwd" | grep -v "root" && \
    echo -e "${RED}⚠️  ALERTA: Usuarios adicionales con UID 0${NC}" || echo -e "${GREEN}✔ Solo 'root' tiene UID 0${NC}"
    
    # 3. Logins fallidos
    echo -e "\n${BOLD}${CYAN}═══ LOGIN FALLIDOS RECIENTES ═══${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep 'Failed password' /var/log/auth.log 2>/dev/null | tail -5 || echo 'Logs no accesibles'"
    
    print_separator
}

run_full_audit() {
    local ssh_cmd="$1"
    run_quick_audit "$ssh_cmd"
    
    echo -e "\n${BOLD}${CYAN}═══ PUERTOS ABIERTOS ═══${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ss -tlnp 2>/dev/null"
    
    echo -e "\n${BOLD}${CYAN}═══ CONEXIONES ACTIVAS ═══${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "netstat -tnp 2>/dev/null | head -10"
}

check_users_ssh() {
    local ssh_cmd="$1"
    print_header "👤 VERIFICACIÓN DE USUARIOS"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "cat /etc/passwd | grep -E ':/bin/(ba)?sh'"
    echo -e "\n${BOLD}Authorized Keys:${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "cat /root/.ssh/authorized_keys"
}

check_network() {
    local ssh_cmd="$1"
    print_header "🌐 VERIFICACIÓN DE RED"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ss -tlnp"
}

check_suspicious_files() {
    local ssh_cmd="$1"
    print_header "📁 ARCHIVOS SOSPECHOSOS /tmp"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "ls -la /tmp/.[!.]* 2>/dev/null"
}

firewall_manager() {
    print_header "🔥 FIREWALL MANAGER"
    local ssh_cmd=$(build_ssh_cmd)
    
    # Detect FW
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v ufw >/dev/null"; then
        print_info "Usando UFW..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "ufw status"
        echo -e "\n1) Abrir Puertos Web (80,443)\n2) Abrir SSH (22)\n0) Salir"
        read -r op
        case $op in
            1) $ssh_cmd "${VPS_USER}@${VPS_IP}" "ufw allow 80/tcp && ufw allow 443/tcp" ;;
            2) $ssh_cmd "${VPS_USER}@${VPS_IP}" "ufw allow 22/tcp" ;;
        esac
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "command -v firewall-cmd >/dev/null"; then
        print_info "Usando FirewallD..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "firewall-cmd --list-all"
    else
        print_warning "No se detectó UFW ni FirewallD."
    fi
}

log_viewer() {
    print_header "👁️  VISOR DE LOGS"
    echo -e "1) Nginx Error\n2) Apache Error\n3) Syslog\n4) Docker"
    read -r ch
    local ssh_cmd=$(build_ssh_cmd)
    local log_file=""
    case $ch in
        1) log_file="/var/log/nginx/error.log" ;;
        2) log_file="/var/log/apache2/error.log" ;;
        3) log_file="/var/log/syslog" ;;
        4) 
           echo "Container ID/Name:"
           read -r cname
           $ssh_cmd -t "${VPS_USER}@${VPS_IP}" "docker logs -f --tail 50 $cname"
           return
           ;;
    esac
    if [[ -n "$log_file" ]]; then
        $ssh_cmd -t "${VPS_USER}@${VPS_IP}" "tail -f $log_file"
    fi
}

system_updater() {
    print_header "🧹 SYSTEM UPDATER"
    local ssh_cmd=$(build_ssh_cmd)
    local os_id=$(get_remote_os)
    get_os_info "$os_id"
    
    local update_cmd=""
    if [[ "$PKG_MANAGER" == "apt-get" ]]; then
        update_cmd="apt-get update && apt-get upgrade -y && apt-get autoremove -y"
    elif [[ "$PKG_MANAGER" == "dnf" ]]; then
        update_cmd="dnf update -y && dnf autoremove -y"
    else
        print_error "OS no soportado para auto-update"
        return
    fi
    
    print_info "Ejecutando actualización ($PKG_MANAGER)..."
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "$update_cmd"
    print_success "Sistema actualizado."
}

manage_vps_ssh_keys() {
    print_header "🔑 GESTIÓN SSH VPS"
    
    # Ask user what they need
    echo -e "${BOLD}¿Para qué necesitas la llave SSH?${NC}\n"
    echo -e "${GREEN} 1)${NC} 🌐 GitHub/GitLab + VPS ${DIM}(Configuración completa)${NC}"
    echo -e "${GREEN} 2)${NC} 📦 Solo GitHub/GitLab ${DIM}(Uso local, sin VPS)${NC}"
    echo -e "${YELLOW} 0)${NC} Cancelar\n"
    echo -n "Opción: "
    read -r ssh_mode
    
    local skip_vps=false
    case $ssh_mode in
        1) 
            print_info "Modo: GitHub/GitLab + VPS"
            ;;
        2) 
            print_info "Modo: Solo GitHub/GitLab (Local)"
            skip_vps=true
            ;;
        0|*) 
            return
            ;;
    esac
    
    echo ""
    
    # 1. Check if we already have access (only if VPS mode)
    if [[ "$skip_vps" == false ]]; then
        print_info "Verificando acceso actual al VPS..."
    fi
    # We use a trick: try to connect with the identity file if it exists, or just try.
    # Note: 'build_ssh_cmd' usually adds sshpass if password is set, we want to test WITHOUT password if possible 
    # to see if keys work.
    
    local key_file=""
    
    # Detect available keys
    local keys=()
    while IFS= read -r -d '' file; do
        keys+=("$file")
    done < <(find "$HOME/.ssh" -maxdepth 1 -name "*.pub" -print0)
    
    if [ ${#keys[@]} -eq 0 ]; then
        print_warning "No tienes llaves SSH generadas."
        echo "¿Generar nueva llave (Ed25519)? (s/n)"
        read -r gen
        if [[ "$gen" =~ ^[Ss]$ ]]; then
            ssh-keygen -t ed25519 -f "$HOME/.ssh/id_ed25519" -N ""
            key_file="$HOME/.ssh/id_ed25519.pub"
        else
            return
        fi
    else
        echo -e "${BOLD}Selecciona la llave SSH a utilizar:${NC}"
        local i=1
        for k in "${keys[@]}"; do
            echo -e "${GREEN} $i)${NC} $(basename "$k")"
            ((i++))
        done
        echo -e "${GREEN} 0)${NC} Generar nueva llave"
        
        read -r k_opt
        
        if [[ "$k_opt" == "0" ]]; then
             echo "Nombre de la nueva llave (ej: id_pro):"
             read -r new_name
             if [[ -z "$new_name" ]]; then new_name="id_ed25519"; fi
             ssh-keygen -t ed25519 -f "$HOME/.ssh/$new_name" -N ""
             key_file="$HOME/.ssh/$new_name.pub"
        elif [[ "$k_opt" =~ ^[0-9]+$ ]] && [ "$k_opt" -le "${#keys[@]}" ]; then
             key_file="${keys[$((k_opt-1))]}"
        else
             print_error "Opción inválida."
             return
        fi
    fi
    
    print_info "Usando llave: $key_file"

    # === SHOW PUBLIC KEY AND INSTRUCTIONS ===
    print_separator
    print_header "📋 TU LLAVE PÚBLICA SSH"
    
    echo -e "${BOLD}${CYAN}Copia esta llave completa:${NC}\n"
    cat "$key_file"
    echo ""
    
    print_separator
    print_header "📖 CÓMO AGREGAR A GITHUB/GITLAB"
    
    echo -e "${BOLD}${GREEN}GitHub:${NC}"
    echo -e "  1. Ve a: ${CYAN}https://github.com/settings/keys${NC}"
    echo -e "  2. Click en ${GREEN}'New SSH key'${NC}"
    echo -e "  3. Title: ${DIM}VPS Deploy Key ($(date +%Y-%m-%d))${NC}"
    echo -e "  4. Key type: ${DIM}Authentication Key${NC}"
    echo -e "  5. Pega la llave completa de arriba ☝️"
    echo -e "  6. Click ${GREEN}'Add SSH key'${NC}"
    echo ""
    
    echo -e "${BOLD}${BLUE}GitLab:${NC}"
    echo -e "  1. Ve a: ${CYAN}https://gitlab.com/-/profile/keys${NC}"
    echo -e "  2. Title: ${DIM}VPS Deploy Key ($(date +%Y-%m-%d))${NC}"
    echo -e "  3. Expiration: ${DIM}Sin expiración (o elige una fecha)${NC}"
    echo -e "  4. Pega la llave completa de arriba ☝️"
    echo -e "  5. Click ${BLUE}'Add key'${NC}"
    echo ""
    
    echo -e "${BOLD}${YELLOW}Nota:${NC} ${DIM}La llave ya está copiada arriba. Asegúrate de copiar TODO el texto.${NC}"
    echo ""
    
    echo -e "Presiona Enter cuando hayas agregado la llave a GitHub/GitLab..."
    read -r
    
    print_separator

    # Skip VPS steps if in local-only mode
    if [[ "$skip_vps" == true ]]; then
        print_success "✅ Llave SSH lista para usar con GitHub/GitLab"
        echo -e "${BOLD}Próximos pasos:${NC}"
        echo -e "  • Usa ${CYAN}Opción 2 (Clonar desde Git)${NC} para clonar repos privados"
        echo -e "  • Configura Git globalmente con: ${DIM}git config --global user.name \"Tu Nombre\"${NC}"
        echo -e "  • Configura email con: ${DIM}git config --global user.email \"tu@email.com\"${NC}"
        return
    fi

    # Check Key connection to VPS
    print_info "Probando conexión con VPS..."
    if ssh -p "$VPS_PORT" -o BatchMode=yes -o StrictHostKeyChecking=no -i "${key_file%.pub}" "${VPS_USER}@${VPS_IP}" exit 2>/dev/null; then
        print_success "¡Tu llave SSH ya está autorizada en el VPS!"
        echo -e "✅ Todo listo. Ahora puedes usar ${CYAN}Opción 11 (Deploy from Git)${NC}"
        return
    fi
    
    print_info "Instalando llave pública en el VPS..."
    
    # Run ssh-copy-id but handle output
    # If using sshpass is an option, we use it to avoid asking password again if we have it
    if [[ -n "$SSH_PASS" ]]; then
        if command -v sshpass > /dev/null; then
            export SSHPASS="$SSH_PASS"
            # Try to install with sshpass
            if sshpass -e ssh-copy-id -p "$VPS_PORT" -o StrictHostKeyChecking=no -i "$key_file" "${VPS_USER}@${VPS_IP}" > /dev/null 2>&1; then
                 print_success "Llave instalada exitosamente en VPS (Automático)."
                 echo -e "✅ Todo listo. Ahora puedes usar ${CYAN}Opción 11 (Deploy from Git)${NC}"
                 return
            fi
            # If sshpass fails, it might be a Wrong Password in .env
            print_warning "Fallo la autenticación automática con la contraseña del .env."
            print_info "Intentando método manual..."
        else
            print_warning "Herramienta 'sshpass' no detectada."
            print_info "Para usar tu contraseña del .env automáticamente, instala sshpass:"
            echo -e "  Mac: ${CYAN}brew install hudochenkov/sshpass/sshpass${NC} (o similar)"
            echo -e "  Linux: ${CYAN}sudo apt install sshpass${NC}"
            print_info "Por ahora, ingresa tu contraseña manualmente:"
        fi
    fi
    
    # Interactive fallback
    ssh-copy-id -p "$VPS_PORT" -o StrictHostKeyChecking=no -i "$key_file" "${VPS_USER}@${VPS_IP}"
    
    # Check result
    if ssh -p "$VPS_PORT" -o BatchMode=yes -o StrictHostKeyChecking=no -i "${key_file%.pub}" "${VPS_USER}@${VPS_IP}" exit 2>/dev/null; then
        print_success "Llave instalada exitosamente en VPS."
        echo -e "✅ Todo listo. Ahora puedes usar ${CYAN}Opción 11 (Deploy from Git)${NC}"
    else
        print_error "No se pudo instalar la llave en el VPS."
    fi
}

cwp_doctor() {
    print_header "🩺 CWP DOCTOR"
    local ssh_cmd=$(build_ssh_cmd)
    
    # 1. Check CWP
    if ! $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -d /usr/local/cwpsrv ]"; then
        print_error "No pareces tener CWP instalado en este servidor."
        return
    fi
    
    print_info "Analizando servicios CWP..."
    
    # 2. Check Disk Space (Common cause for SQL crash)
    print_info "Espacio en disco:"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "df -h /"
    
    # 3. Check MySQL Status
    print_info "Estado Database:"
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "systemctl is-active --quiet mysqld || systemctl is-active --quiet mariadb"; then
        print_success "Servicio SQL: CORRIENDO"
    else
        print_error "Servicio SQL: DETENIDO (Posible causa del error)"
        echo -e "¿Intentar iniciar SQL? (s/n)"
        read -r start_sql
        if [[ "$start_sql" =~ ^[Ss]$ ]]; then
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "systemctl start mysqld || systemctl start mariadb"
        fi
    fi

    # 4. Check Socket
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "[ -S /var/lib/mysql/mysql.sock ]"; then
        print_success "Socket MySQL: OK"
    else
        print_warning "Socket MySQL: NO ENCONTRADO (Error 2002)"
    fi
    
    # 5. Restart CWP Services
    echo -e "\n${BOLD}SOLUCIÓN RECOMENDADA:${NC}"
    echo -e "El error indica que el panel no conecta con la DB interna."
    echo -e "¿Ejecutar reinicio de servicios CWP (/scripts/restart_cwpsrv)? (s/n)"
    read -r do_restart
    
    if [[ "$do_restart" =~ ^[Ss]$ ]]; then
        print_info "Reiniciando servicios (tarda unos segundos)..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sh /scripts/restart_cwpsrv"
        print_success "Comando enviado."
    fi
    
    # 6. Password Reset
    echo -e "\n${YELLOW}¿Sigue fallando?${NC}"
    echo -e "Si cambiaste la clave root de MySQL recientemente, CWP se desincronizó."
    echo -e "¿Quieres sincronizar la clave (mysql_pwd_reset)? (s/n)"
    read -r do_sync
    
    if [[ "$do_sync" =~ ^[Ss]$ ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "/scripts/mysql_pwd_reset -q"
        print_success "Claves sincronizadas."
        
        echo -e "¿Reiniciar CWP de nuevo para aplicar? (s/n)"
        read -r re_again
        [[ "$re_again" =~ ^[Ss]$ ]] && $ssh_cmd "${VPS_USER}@${VPS_IP}" "sh /scripts/restart_cwpsrv"
    fi
    

    
    # 7. Check FTP Server (Pure-FTPd / ProFTPD)
    print_info "Estado Servidor FTP:"
    local ftp_status="STOPPED"
    
    # Try multiple service names
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "systemctl is-active --quiet pure-ftpd || systemctl is-active --quiet pure-ftpd-mysql || systemctl is-active --quiet proftpd"; then
        ftp_status="RUNNING"
    elif $ssh_cmd "${VPS_USER}@${VPS_IP}" "pgrep -x pure-ftpd >/dev/null || pgrep -x proftpd >/dev/null"; then
        ftp_status="RUNNING_PROCESS"
    fi
     
    if [[ "$ftp_status" == "RUNNING" ]]; then
        print_success "Servicio FTP: CORRIENDO (Systemd)"
    elif [[ "$ftp_status" == "RUNNING_PROCESS" ]]; then
        print_success "Servicio FTP: CORRIENDO (Proceso detectado, sin servicio systemd)"
    else
        print_error "Servicio FTP: DETENIDO o NO ENCONTRADO"
        echo -e "¿Intentar iniciar/reiniciar FTP (/scripts/restart_ftp)? (s/n)"
        read -r start_ftp
        if [[ "$start_ftp" =~ ^[Ss]$ ]]; then
             $ssh_cmd "${VPS_USER}@${VPS_IP}" "sh /scripts/restart_ftp"
             
             # Re-check
             if $ssh_cmd "${VPS_USER}@${VPS_IP}" "pgrep -x pure-ftpd >/dev/null || pgrep -x proftpd >/dev/null"; then
                 print_success "FTP Iniciado correctamente (Proceso activo)."
             else
                 print_error "FTP no pudo iniciar. Revisa logs (/var/log/messages o /var/log/pure-ftpd.log)."
             fi
        fi
    fi
    
    print_success "Diagnóstico finalizado."
}

system_maintenance_utilities() {
    print_header "🧹 UTILIDADES DE MANTENIMIENTO VPS"
    local ssh_cmd=$(build_ssh_cmd)
    local os_id=$(get_remote_os)
    get_os_info "$os_id"
    
    echo -e "${BOLD}Selecciona una tarea de mantenimiento:${NC}"
    echo -e "${GREEN} 1)${NC} 🗑️  Limpiar Carpeta Temporal (/tmp)"
    echo -e "${GREEN} 2)${NC} 📜 Limpiar Logs del Sistema (Truncar)"
    echo -e "${GREEN} 3)${NC} 📦 Limpiar Cache de Paquetes ($PKG_MANAGER)"
    echo -e "${GREEN} 4)${NC} 🍪 Limpiar Sesiones PHP antiguas"
    echo -e "${GREEN} 5)${NC} 🔄 Reiniciar Servicios (Menú)"
    echo -e "${RED} 6)${NC} 🚨 LIMPIADOR DE EMERGENCIA (Disco Lleno)"
    echo -e "${RED} 0)${NC} Volver"
    echo ""
    echo -n "Opción: "
    read -r m_op
    
    case $m_op in
        1)
            print_info "Limpiando archivos en /tmp (mayores a 1 día)..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo find /tmp -type f -atime +1 -delete 2>/dev/null || true"
            print_success "Limpieza de /tmp completada."
            ;;
        2)
            print_info "Limpiando logs del sistema según distro ($os_id)..."
            if [[ "$os_id" == "debian" || "$os_id" == "ubuntu" ]]; then
                # Debian/Ubuntu style
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo find /var/log -type f -name '*.gz' -delete && sudo find /var/log -type f -name '*.[0-9]' -delete && sudo find /var/log -type f -exec truncate -s 0 {} +"
            else
                # RHEL/CentOS/Alma style
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo find /var/log -type f -name '*.gz' -delete && sudo find /var/log -type f -name '*-202*' -delete && sudo find /var/log -type f -exec truncate -s 0 {} +"
            fi
            print_success "Logs truncados y rotaciones antiguas eliminadas."
            ;;
        3)
            print_info "Limpiando cache de $PKG_MANAGER..."
            if [[ "$PKG_MANAGER" == "apt-get" ]]; then
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo apt-get clean && sudo apt-get autoremove -y"
            elif [[ "$PKG_MANAGER" == "dnf" ]]; then
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo dnf clean all && sudo dnf autoremove -y"
            else
                $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo $PKG_MANAGER clean all 2>/dev/null || true"
            fi
            print_success "Cache de paquetes liberada."
            ;;
        4)
            print_info "Buscando sesiones PHP con más de 24h..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo find /var/lib/php/sessions -type f -cmin +1440 -delete 2>/dev/null || true"
            print_success "Sesiones antiguas eliminadas."
            ;;
        5)
            # Simple restart menu
            echo -e "\n${BOLD}Reiniciar Servicio:${NC}"
            echo "1) Nginx  2) Apache  3) MySQL  4) PHP-FPM  0) Cancelar"
            read -r r_srv
            case $r_srv in
                1) $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl restart nginx" && print_success "Nginx reiniciado" ;;
                2) $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl restart apache2 || sudo systemctl restart httpd" && print_success "Apache reiniciado" ;;
                3) $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl restart mysql || sudo systemctl restart mariadb" && print_success "SQL reiniciado" ;;
                4) $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl restart php*-fpm" && print_success "PHP-FPM reiniciado" ;;
            esac
            ;;
        6)
            emergency_disk_cleaner
            ;;
        0) return ;;
    esac
}

emergency_disk_cleaner() {
    print_header "🚨 EMERGENCY DISK CLEANER"
    local ssh_cmd=$(build_ssh_cmd)
    
    print_warning "ESTADO DEL DISCO ACTUAL:"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "df -h /"
    
    echo -e "\n${BOLD}Iniciando escaneo de grandes archivos...${NC}"
    # Find files > 500MB in common log areas
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "find /usr/local/apache/logs /usr/local/apache/domlogs /var/log -type f -size +500M -exec ls -lh {} + 2>/dev/null"
    
    echo -e "\n${BOLD}¿Deseas proceder con la limpieza de emergencia?${NC}"
    echo -e "1) Truncar logs de Apache/ModSec (SEGURO - libera espacio sin borrar archivos)"
    echo -e "2) Limpiar cache de NVM/Node (si ocupa mucho)"
    echo -e "3) Limpiar backups antiguos en /backup"
    echo -e "4) LIMPIEZA TOTAL (Todo lo anterior + cache de paquetes)"
    echo -e "0) Salir"
    read -r em_op
    
    case $em_op in
        1|4)
            print_info "Truncando logs de Apache y ModSecurity..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo find /usr/local/apache/logs /usr/local/apache/domlogs -type f -name '*.log' -exec truncate -s 0 {} +"
            print_success "Logs truncados."
            ;;
    esac
    
    case $em_op in
        2|4)
            print_info "Limpiando cache de NVM y versiones antiguas..."
            # Note: This is a bit aggressive, but we are in emergency
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "source /opt/nvm/nvm.sh 2>/dev/null && nvm cache clear || true"
            # If /opt/nvm is huge, maybe suggest manual cleanup
            print_warning "Si /opt/nvm sigue ocupando mucho, considera eliminar versiones de Node no usadas manualmente."
            ;;
    esac
    
    case $em_op in
        3|4)
            print_info "Limpiando backups antiguos en /backup (mayores a 15 días)..."
            $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo find /backup -type f -mtime +15 -delete 2>/dev/null || true"
            print_success "Backups antiguos eliminados."
            ;;
    esac
    
    if [[ "$em_op" == "4" ]]; then
        print_info "Ejecutando limpieza de sistema adicional..."
        system_maintenance_utilities # Reusa la función anterior para limpiar /tmp y cache
    fi
    
    echo -e "\n${BOLD}VERIFICANDO ESPACIO RECUPERADO:${NC}"
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "df -h /"
    
    echo -e "\n${BOLD}¿Intentar iniciar MySQL/MariaDB ahora? (s/n)${NC}"
    read -r start_sql
    if [[ "$start_sql" =~ ^[Ss]$ ]]; then
        print_info "Iniciando servicio de Base de Datos..."
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "sudo systemctl start mysqld || sudo systemctl start mariadb"
        if $ssh_cmd "${VPS_USER}@${VPS_IP}" "systemctl is-active --quiet mysqld || systemctl is-active --quiet mariadb"; then
            print_success "¡MySQL iniciado correctamente!"
        else
            print_error "MySQL no pudo iniciar. Revisa los logs: /var/lib/mysql/*.err"
        fi
    fi
}
