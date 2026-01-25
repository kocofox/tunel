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
    print_info "Esta función permite agregar tu llave pública al authorized_keys del VPS."
    
    if [[ ! -f "$HOME/.ssh/id_rsa.pub" && ! -f "$HOME/.ssh/id_ed25519.pub" ]]; then
        print_warning "No se detectó llave pública local estándar."
        return
    fi
    ssh-copy-id -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}"
}
