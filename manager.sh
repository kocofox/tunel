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
    
    # ============ SECCIÓN LOCAL ============
    print_section_header "🖥️  ENTORNO LOCAL (Tu PC)"
    echo ""
    echo -e "${CYAN}  � PROYECTOS${NC}"
    echo -e "   ${GREEN}1)${NC} 🚀 Launchpad (Ejecutar/Dockerizar Proyecto)"
    echo -e "   ${GREEN}2)${NC} 📦 Clonar desde Git"
    echo -e "   ${GREEN}3)${NC} 🏗️  Crear Nuevo Proyecto (Frameworks)"
    echo ""
    echo -e "${CYAN}  ⚙️  CONFIGURACIÓN LOCAL${NC}"
    echo -e "   ${GREEN}4)${NC} 🩺 Doctor (Auditoría: Node, PHP, Docker...)"
    echo -e "   ${GREEN}5)${NC} � Instaladores (Node, PHP, Python, DB)"
    echo -e "   ${GREEN}6)${NC} 🌐 Dominios Locales (.test, .local)"
    echo ""
    echo -e "${CYAN}  🛠️  SERVICIOS & UTILIDADES${NC}"
    echo -e "   ${GREEN}7)${NC} 🎛️  Grid de Servicios (MySQL, Nginx, Redis...)"
    echo -e "   ${GREEN}8)${NC} � Liberar Puerto"
    echo -e "   ${GREEN}9)${NC} �️  Ver Logs (Laravel, Nginx, NPM...)"
    echo ""
    
    print_separator
    
    # ============ SECCIÓN REMOTA ============
    print_section_header "☁️  SERVIDOR REMOTO (VPS)"
    echo ""
    echo -e "${CYAN}  🌍 SITIOS & APLICACIONES${NC}"
    echo -e "  ${GREEN}10)${NC} � Gestor de Sitios (.env, Artisan, PM2)"
    echo -e "  ${GREEN}11)${NC} 🚀 Desplegar desde Git"
    echo -e "  ${GREEN}12)${NC} 🎮 Consola Remota (Artisan/Seeds/Scripts)"
    echo ""
    echo -e "${CYAN}  🌐 SERVIDOR WEB${NC}"
    echo -e "  ${GREEN}13)${NC} 🏗️  Dominios & VHosts ${YELLOW}[+Parking]${NC}"
    echo -e "  ${GREEN}14)${NC} 🔒 Certificados SSL (Let's Encrypt)"
    echo -e "  ${GREEN}15)${NC} 🌀 Nginx/Apache (Control & Logs)"
    echo ""
    echo -e "${CYAN}  💾 BASES DE DATOS${NC}"
    echo -e "  ${GREEN}16)${NC} 🗄️  Crear/Eliminar DB"
    echo -e "  ${GREEN}17)${NC} 💾 Backups (MySQL, Postgres)"
    echo -e "  ${GREEN}18)${NC} 🚇 Túnel SSH (Conectar local ↔ remoto)"
    echo ""
    echo -e "${CYAN}  � SISTEMA & SEGURIDAD${NC}"
    echo -e "  ${GREEN}19)${NC} 📊 Auditoría Completa (CPU, RAM, Disco)"
    echo -e "  ${GREEN}20)${NC} 🛡️  Seguridad & Firewall"
    echo -e "  ${GREEN}21)${NC} 🏗️  VPS Architect (Setup desde cero)"
    echo ""
    
    print_separator
    
    # ============ SECCIÓN CONEXIÓN ============
    print_section_header "🔗 CONEXIÓN & ARCHIVOS"
    echo -e "  ${GREEN}22)${NC} � SSH Rápido (Terminal)"
    echo -e "  ${GREEN}23)${NC} ⬆️  Subir Archivo (Local → VPS)"
    echo -e "  ${GREEN}24)${NC} ⬇️  Descargar Archivo (VPS → Local)"
    echo ""
    
    # ============ CONFIGURACIÓN ============
    print_section_header "⚙️  CONFIGURACIÓN"
    echo -e "  ${GREEN}25)${NC} � Configurar VPS (.env, IPs, SSH Keys)"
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
    
    # Modo interactivo
    while true; do
        show_menu
        echo -e -n "${YELLOW}Selecciona una opción [1-25, q=salir]: ${NC}"
        read -r choice
        
        case $choice in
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
            
            # ═══════════════════════════════════════════
            # CONEXIÓN & ARCHIVOS (22-24)
            # ═══════════════════════════════════════════
            22) quick_connect ;;
            23) upload_file ;;
            24) download_file ;;
            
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
