#!/usr/bin/env bash
#===============================================================================
#
#          FILE: manager.sh
#
#         USAGE: ./manager.sh
#
#   DESCRIPTION: Script profesional CLI para gestión de conexión y 
#                administración de VPS (Web, DB, Security).
#
#       OPTIONS: ./manager.sh [status|help]
#  REQUIREMENTS: ssh, sshpass (opcional), nc (netcat)
#          BUGS: ---
#         NOTES: Refactorizado y Modularizado
#        AUTHOR: kocofox
#       VERSION: 2.1
#       CREATED: 2023-10-25
#      REVISION: ---
#===============================================================================

# Directory Setup
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SCRIPT_DIR}/.env"
SSH_KEY_PATH="${HOME}/.ssh/id_ed25519_vps"
GIT_KEY_PATH="${HOME}/.ssh/id_ed25519_git"

# Load Modules
source "${SCRIPT_DIR}/lib/utils.sh"
source "${SCRIPT_DIR}/lib/tui_engine.sh"
source "${SCRIPT_DIR}/lib/novice_wizards.sh"
source "${SCRIPT_DIR}/lib/tunnels.sh"
source "${SCRIPT_DIR}/lib/remote_sys.sh"
source "${SCRIPT_DIR}/lib/remote_web.sh"
source "${SCRIPT_DIR}/lib/remote_dev.sh"
source "${SCRIPT_DIR}/lib/config.sh"
source "${SCRIPT_DIR}/lib/local_audit.sh"
source "${SCRIPT_DIR}/lib/local_installers.sh"
source "${SCRIPT_DIR}/lib/local_studio.sh"
source "${SCRIPT_DIR}/lib/remote_architect.sh"
source "${SCRIPT_DIR}/lib/remote_sites.sh"
source "${SCRIPT_DIR}/lib/remote_domains.sh"

#===============================================================================
# MENÚ PRINCIPAL
#===============================================================================

show_menu() {
    clear
    # Fox Header
    echo -e "${YELLOW}    |\\__/|       ${BOLD}${WHITE}TUNEL COMMANDER v3.0${NC}"
    echo -e "${YELLOW}   /     \\       ${CYAN}──────────────────────────${NC}"
    echo -e "${YELLOW}  /_.~ ~,_\\      ${MAGENTA}Entorno Full-Stack${NC}"
    echo -e "${YELLOW}     \\@/         ${WHITE}Local ⟷ Remoto${NC}"
    echo ""
    echo -e -n "${WHITE}Servidor: ${GREEN}${VPS_USER}@${VPS_IP}:${VPS_PORT}${NC}  "
    show_connection_status
    echo ""
    
    print_separator
    
    # Two-column layout
    local col1_width=38
    local col2_width=38
    
    printf "${CYAN}%-${col1_width}s${NC} ${CYAN}%-${col2_width}s${NC}\n" "  💻 ENTORNO LOCAL" "  ☁️  SERVIDOR REMOTO"
    printf "%-${col1_width}s %-${col2_width}s\n" "  ────────────────────────────────────" "  ────────────────────────────────────"
    
    # Row 1
    printf "${GREEN}1)${NC} %-${col1_width}s ${GREEN}10)${NC} %-${col2_width}s\n" "🚀 Launchpad" "🎯 Gestor de Sitios"
    
    # Row 2
    printf "${GREEN}2)${NC} %-${col1_width}s ${GREEN}11)${NC} %-${col2_width}s\n" "📦 Clonar desde Git" "🚀 Desplegar desde Git"
    
    # Row 3
    printf "${GREEN}3)${NC} %-${col1_width}s ${GREEN}12)${NC} %-${col2_width}s\n" "🏗️  Crear Nuevo Proyecto" "🎮 Consola Remota"
    
    # Row 4
    printf "${GREEN}4)${NC} %-${col1_width}s ${GREEN}13)${NC} %-${col2_width}s\n" "🩺 Doctor (Auditoría)" "🏗️  Dominios & VHosts"
    
    # Row 5
    printf "${GREEN}5)${NC} %-${col1_width}s ${GREEN}14)${NC} %-${col2_width}s\n" "📦 Instaladores (Node/PHP/DB)" "🔒 Certificados SSL"
    
    # Row 6
    printf "${GREEN}6)${NC} %-${col1_width}s ${GREEN}15)${NC} %-${col2_width}s\n" "🌐 Dominios Locales" "🌀 Nginx/Apache"
    
    # Row 7
    printf "${GREEN}7)${NC} %-${col1_width}s ${GREEN}16)${NC} %-${col2_width}s\n" "🎛️  Grid de Servicios" "🗄️  Crear/Eliminar DB"
    
    # Row 8
    printf "${GREEN}8)${NC} %-${col1_width}s ${GREEN}17)${NC} %-${col2_width}s\n" "🔓 Liberar Puerto" "💾 Backups (MySQL/PG)"
    
    # Row 9
    printf "${GREEN}9)${NC} %-${col1_width}s ${GREEN}18)${NC} %-${col2_width}s\n" "📊 Ver Logs" "🚇 Túnel SSH"
    
    # Row 10 (remote only)
    printf "%-${col1_width}s ${GREEN}19)${NC} %-${col2_width}s\n" "" "📊 Auditoría Completa"
    
    # Row 11 (remote only)
    printf "%-${col1_width}s ${GREEN}20)${NC} %-${col2_width}s\n" "" "🛡️  Seguridad & Firewall"
    
    # Row 12 (remote only)
    printf "%-${col1_width}s ${GREEN}21)${NC} %-${col2_width}s\n" "" "🏗️  VPS Architect"
    
    # Row 13 (remote only)
    printf "%-${col1_width}s ${GREEN}22)${NC} %-${col2_width}s\n" "" "🔑 Gestionar Claves SSH"
    
    echo ""
    print_separator
    
    # Footer options
    print_section_header "🔗 CONEXIÓN & CONFIG"
    printf "${GREEN}23)${NC} 🖥️  SSH Rápido    ${GREEN}24)${NC} ⬆️  Subir Archivo    ${GREEN}25)${NC} ⬇️  Descargar    ${GREEN}26)${NC} ⚙️  Config VPS\n"
    echo ""
    
    print_separator
    echo -e "   ${RED}q)${NC} 🚪 Salir"
    echo ""
}

vps_architect_menu() {
    print_header "🏗️  VPS ARCHITECT (MINI-PANEL)"
    echo -e "${BOLD}${WHITE}  0) 🚀 VPS INIT WIZARD (Start Here)${NC} -> Configura todo de cero\n"
    
    echo -e "${CYAN}--- Módulos Individuales ---${NC}"
    echo -e "${GREEN} 1)${NC} 🧱 Stack Manager (Nginx, Apache, PHP, Node, DB)"
    echo -e "${GREEN} 2)${NC} 🌐 Domain Manager (VHosts, SSL, Wildcards)"
    echo -e "${GREEN} 3)${NC} 🛡️  Security Manager (Firewall, SSH Port, User)"
    echo -e "${GREEN} 4)${NC} ✉️  Mail Gateway (Postfix)"
    echo -e "${GREEN} 5)${NC} 🗄️  Database Manager (Create DB/User)"
    echo -e "q) Volver"
    
    read -r arch_op
    case $arch_op in
        0) vps_bootstrap_wizard ;;
        1) 
           echo -e "1) Nginx 2) Apache 3) PHP 4) Node 5) MySQL 6) Postgres 7) Repos 8) Git 9) Composer"
           read -r s_op
           case $s_op in
               1) install_nginx_atomic ;;
               2) install_apache_atomic ;;
               3) 
                  echo "Ver: 8.3/8.2/7.4?"
                  read -r v
                  install_php_atomic "$v" "fpm" 
                  ;;
               4) install_nvm_atomic ;;
               5) install_mysql_atomic ;;
               6) install_postgres_atomic ;;
               7) install_repo_sources ;;
               8) install_git_atomic ;;
               9) install_composer_atomic ;;
           esac
           ;;
        2) domain_wizard ;;
        3) security_architect ;;
        4) mail_gateway ;;
        5) database_wizard ;;
        q) return ;;
    esac
}

#===============================================================================
# FIRST RUN EXPERIENCE
#===============================================================================

first_run_wizard() {
    clear
    print_header "👋 ¡BIENVENIDO A VPS COMMANDER & LOCAL STUDIO!"
    echo -e "${BOLD}${WHITE}Detecto que es tu primera vez por aquí.${NC}"
    echo -e "Este script tiene dos superpoderes. ¿Cuál quieres configurar primero?\n"
    
    echo -e "${GREEN} 1)${NC} ☁️  Conectar a un Servidor VPS"
    echo -e "     (Configurar IP, Usuario, Llaves SSH para despliegues)"
    echo ""
    echo -e "${GREEN} 2)${NC} 💻 Preparar mi Entorno Local"
    echo -e "     (Instalar Node/PHP, Dockerizar proyectos, Hosts)"
    echo ""
    echo -e "${YELLOW} 3)${NC} ⏭️  Saltar al Menú Principal"
    echo ""
    
    echo -e -n "${CYAN}Selecciona tu camino [1-3]: ${NC}"
    read -r choice
    
    # Create empty .env if not exists to avoid asking again immediately
    if [[ ! -f "$ENV_FILE" ]]; then
        touch "$ENV_FILE"
    fi
    
    case $choice in
        1) run_configuration ;;
        2) environment_architect ;;
        *) return ;;
    esac
}

#===============================================================================
# MAIN
#===============================================================================

main() {
    # Cargar entorno
    load_env
    
    # Detectar primera ejecución (si no hay VPS config y no hay archivo .env o está vacío)
    if ! is_vps_configured && [[ ! -s "$ENV_FILE" ]]; then
        first_run_wizard
        # Recargar entorno por si se configuró algo
        load_env
    fi
    
    # Soportar argumentos de línea de comando
    if [[ $# -gt 0 ]]; then
        case "$1" in
            status|st)
                print_header "🔍 ESTADO RÁPIDO DE TÚNELES"
                check_tunnel_status
                echo ""
                exit 0
                ;;
            help|--help|-h)
                echo -e "${BOLD}${WHITE}VPS Manager - Uso${NC}\n"
                echo -e "  ./manager.sh            (Menú interactivo)"
                echo -e "  ./manager.sh status     (Ver estado de túneles)"
                echo ""
                exit 0
                ;;
            *)
                echo "Comando inválido"
                exit 1
                ;;
        esac
    fi
    
    # Modo interactivo TUI Guiado para Novatos
    while true; do
        local active_profile="Global (.env)"
        if [[ -f "${HOME}/.tunel/.active_profile" ]]; then
            active_profile=$(cat "${HOME}/.tunel/.active_profile")
        fi

        local header_title="Servidor: ${VPS_USER}@${VPS_IP}:${VPS_PORT} | Perfil: ${active_profile^^}"

        local action
        action=$(tui_select_menu "$header_title" \
            "🩺 1) Doctor VPS (Reparación 1-Clic)|Diagnostica Nginx, Sockets PHP y liberaciones|doctor" \
            "🎯 2) Gestor de Sitios Remotos|Explora carpetas, .env y archivos en VPS|10" \
            "🚀 3) Desplegar Código Git|Publica o actualiza cambios desde Git al VPS|11" \
            "🌐 4) Dominios / VHosts / SSL|Configura dominios, SSL y Domain Parking|13" \
            "🗄️ 5) Bases de Datos & Backups|Crea bases de datos y gestiona respaldos|14" \
            "🧹 6) Limpieza & Mantenimiento VPS|Elimina logs gigantes y archivos temporales|18" \
            "🚀 7) Launchpad Local|Inicia dev servers locales y Dockeriza proyectos|1" \
            "📦 8) Clonar Git Local|Descarga repositorios en tu máquina local|2" \
            "🏗️ 9) Crear Proyecto Local|Asistente para Laravel, Vue, React, Node|3" \
            "🩺 10) Doctor Local|Diagnostica puertos y entorno local|4" \
            "📦 11) Instaladores Locales|Instala Node, PHP, Composer en tu PC|5" \
            "🌐 12) Dominios Locales|Crea alias .test en /etc/hosts local|6" \
            "🎛️ 13) Grid Servicios Local|Controla servicios locales de DB y Web|7" \
            "🔓 14) Liberar Puerto Local|Elimina procesos trabados en puertos local|8" \
            "📊 15) Ver Logs Locales|Monitorea logs del sistema local|9" \
            "🎮 16) Consola Remota SSH|Abre terminal interactiva remota|12" \
            "🌀 17) Panel Servidores Web|Reinicia y controla Nginx/Apache/PHP-FPM|15" \
            "🚇 18) Túneles SSH|Conecta bases de datos remotas de forma segura|16" \
            "🛡️ 19) Sistema / Seguridad|Auditoría, Firewall y claves SSH|17" \
            "🖥️ 20) SSH Rápido|Abre sesión SSH instantánea con el VPS|20" \
            "⬆️ 21) Subir Archivo|Envía un archivo local hacia el VPS|21" \
            "⬇️ 22) Descargar Archivo|Trae un archivo remoto del VPS a tu PC|22" \
            "⚙️ 23) Perfiles Multi-VPS|Gestiona y cambia entre varios VPS|23" \
            "🔌 24) Probar Conexión|Verifica latencia y puerto SSH del VPS|24" \
            "⚙️ 25) Configurar VPS|Asistente de configuración de IP y claves|25" \
            "🚪 q) Salir|Cierra la sesión de Tunel Commander|q"
        )

        choice="$action"
        
        case $choice in
            doctor) wizard_vps_doctor ;;
            # ═══════════════════════════════════════════
            # ENTORNO LOCAL (1-9)
            # ═══════════════════════════════════════════
            
            # PROYECTOS (1-3)
            1) local_deploy_menu ;;  # Launchpad
            2) 
                # Git Clone (extracted from local_deploy_menu)
                echo -e "${BOLD}${CYAN}📦 CLONAR DESDE GIT${NC}\n"
                echo "URL del Repositorio:"
                read -r repo
                local default_name=$(basename "$repo" .git)
                echo "Carpeta destino (Enter para '$default_name'):"
                read -r target_dir
                target_dir="${target_dir:-$default_name}"
                
                if git clone "$repo" "$target_dir"; then
                    print_success "Clonado exitosamente en: $target_dir"
                    echo -e "\n¿Entrar a la carpeta y ejecutar Launchpad? (s/n)"
                    read -r launch
                    if [[ "$launch" =~ ^[Ss]$ ]]; then
                        cd "$target_dir" || return
                        local_deploy_menu
                    fi
                else
                    print_error "Fallo al clonar."
                fi
                ;;
            3) environment_architect ;;  # Crear Proyecto
            
            # CONFIGURACIÓN LOCAL (4-6)
            4) local_doctor ;;
            5) local_installers_menu ;;
            6) local_domain_manager ;;
            
            # SERVICIOS & UTILIDADES (7-9)
            7) local_service_grid ;;
            8) local_port_exterminator ;;
            9) local_log_watcher ;;
            
            # ═══════════════════════════════════════════
            # SERVIDOR REMOTO (10-21)
            # ═══════════════════════════════════════════
            
            # SITIOS & APLICACIONES (10-12)
            10) site_manager_menu ;;
            11) git_deploy_wizard ;;
            12) remote_console_wizard ;;
            
            # SERVIDOR WEB (13-15) - NUEVO MÓDULO
            13) domain_vhost_manager ;;  # ✨ Incluye Domain Parking
            14) ssl_manager ;;
            15) webserver_control_panel ;;
            
            # BASES DE DATOS (16-18)
            16) create_db_wizard ;;
            17) db_backup_menu ;;
            18) 
                # Submenú Túneles
                echo -e "\n${BOLD}${CYAN}🚇 GESTOR DE TÚNELES SSH${NC}\n"
                echo -e "${GREEN} 1)${NC} ⏳ Crear Túnel Temporal"
                echo -e "${GREEN} 2)${NC} 🔄 Crear Túnel Persistente"
                echo -e "${GREEN} 3)${NC} 🔍 Ver Estado"
                echo -e "${RED} 4)${NC} ❌ Cerrar Todos los Túneles"
                echo -e "${RED} 0)${NC} Volver\n"
                echo -e -n "${YELLOW}Opción: ${NC}"
                read -r t_choice
                case $t_choice in
                    1) db_tunnel_menu ;;
                    2) persistent_tunnel_menu ;;
                    3) check_tunnel_status ;;
                    4) close_tunnels ;;
                    0) ;;
                    *) print_error "Opción no válida" ;;
                esac
                ;;
            
            # SISTEMA & SEGURIDAD (19-21)
            19) full_stack_audit ;;
            20) 
                # Unified Security Menu
                echo -e "\n${BOLD}${CYAN}🛡️  SEGURIDAD & FIREWALL${NC}\n"
                echo -e "${GREEN} 1)${NC} 🔒 Auditoría de Seguridad"
                echo -e "${GREEN} 2)${NC} 🔥 Firewall Manager (Puertos)"
                echo -e "${GREEN} 3)${NC} 🔑 Hardening SSH"
                echo -e "${RED} 0)${NC} Volver\n"
                echo -e -n "${YELLOW}Opción: ${NC}"
                read -r sec_choice
                case $sec_choice in
                    1) security_audit ;;
                    2) firewall_manager ;;
                    3) 
                        print_header "🔑 SSH HARDENING"
                        echo "Esta función está en desarrollo."
                        echo "Por ahora usa Opción 21 (VPS Architect) > Security Manager"
                        ;;
                    0) ;;
                esac
                ;;
            21) vps_architect_menu ;;
            22) manage_vps_ssh_keys ;;
            
            # ═══════════════════════════════════════════
            # CONEXIÓN & ARCHIVOS (22-24)
            # ═══════════════════════════════════════════
            22) quick_connect ;;
            24) upload_file ;;
            25) download_file ;;
            
            # ═══════════════════════════════════════════
            # CONFIGURACIÓN (25)
            # ═══════════════════════════════════════════
            25) run_configuration ;;
            
            # ═══════════════════════════════════════════
            # SALIR
            # ═══════════════════════════════════════════
            q) 
                close_ssh_connection
                echo -e "${GREEN}¡Hasta luego! 🦊${NC}"
                exit 0 
                ;;
            *) print_error "Opción no válida." ;;
        esac
        
        echo ""
        echo -e "${YELLOW}Presiona ENTER para continuar...${NC}"
        read -r
    done
}

# Ejecutar script principal
main "$@"
