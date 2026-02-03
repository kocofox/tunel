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

#===============================================================================
# MENÚ PRINCIPAL
#===============================================================================

show_menu() {
    clear
    # Fox Header
    echo -e "${YELLOW}    |\\__/|       ${BOLD}${WHITE}VPS COMMANDER & LOCAL STUDIO v2.2${NC}"
    echo -e "${YELLOW}   /     \\       ${CYAN}─────────────────────────────────${NC}"
    echo -e "${YELLOW}  /_.~ ~,_\\      ${MAGENTA}by kocofox${NC}"
    echo -e "${YELLOW}     \\@/         ${WHITE}Linux • Mac • Windows${NC}"
    echo -e "${NC}"
    echo -e -n "${WHITE}Servidor: ${GREEN}${VPS_USER}@${VPS_IP}:${VPS_PORT}${NC}  "
    show_connection_status
    echo ""
    
    # Columna 1: VPS Commander
    echo -e "${BOLD}${CYAN}🚀 COMANDANTE VPS                       🛠️  CONEXIÓN & HERRAMIENTAS${NC}"
    echo -e "${BLUE}──────────────────                      ──────────────────${NC}"
    echo -e "${GREEN} 1)${NC} 🔬 Auditoría Completa               ${GREEN} 6)${NC} 🔗 Conexión Rápida SSH"
    echo -e "${GREEN} 2)${NC} 🌐 Gestor Web & Sitios (Unified)    ${GREEN} 7)${NC} 🔒 Gestor de Túneles (BD Remota)"
    echo -e "${GREEN} 3)${NC} 🛡️  Auditoría Seguridad              ${GREEN} 8)${NC} 🔑 Acceso SSH (Tu PC ➡️ VPS)"
    echo -e "${GREEN} 4)${NC} 💾 Gestor Base Datos                ${GREEN} 9)${NC} ⚙️  Configuración (.env)"
    echo -e "${GREEN} 5)${NC} 🛠️  Herramientas Sistema             ${GREEN} 10)${NC} 🚀 Despliegue (VPS ➡️ Git)"
    echo -e "                                        ${GREEN} 11)${NC} ⬆️  Subir Archivo"
    echo -e "                                        ${GREEN} 12)${NC} ⬇️  Descargar Archivo"
    echo -e "${YELLOW} 0)${NC} 🏗️  VPS Architect (Mini-Panel) [NEW]"
    echo ""
    
    # Sección 2: Local Studio
    echo -e "${BOLD}${CYAN}💻 ESTUDIO DE DESARROLLO LOCAL${NC}"
    echo -e "${BLUE}──────────────────────────────────────${NC}"
    echo -e "${GREEN} 13)${NC} 🩺 Doctor Local (Auditoría)         ${GREEN} 17)${NC} 🎛️  Grid de Servicios"
    echo -e "${GREEN} 14)${NC} 🏗️  Configurar Workspace (Setup)     ${GREEN} 18)${NC} 🌐 Gestor de Dominios"
    echo -e "${GREEN} 15)${NC} 🚀 Despliegue Local (Launchpad)      ${GREEN} 19)${NC} 🔓 Liberar Puertos ocupados"
    echo -e "${GREEN} 16)${NC} 📥 Instaladores (Node/PHP)          ${GREEN} 20)${NC} 🕵️  Visor de Logs"
    
    echo -e "${BLUE}────────────────────────────────────────────────────────────────────────${NC}"
    echo -e "${RED}  q)${NC} 🚪 Salir"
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
        echo -e -n "${YELLOW}Selecciona una opción [0-13]: ${NC}"
        read -r choice
        
        case $choice in
            1) full_stack_audit ;;
            2) unified_web_menu ;;
            3) security_audit ;;
            4) 
               # Submenú Database
               echo -e "\n${BOLD}${CYAN}💾 DATABASE MANAGER${NC}"
               echo -e "${GREEN} 1)${NC} 🧙‍♂️ Wizard: Nueva Base de Datos"
               echo -e "${GREEN} 2)${NC} 💾 Backup de Base de Datos"
               read -r db_choice
               case $db_choice in
                   1) create_db_wizard ;;
                   2) db_backup_menu ;;
               esac
               ;;
            5) 
               # Submenú System Tools
               echo -e "\n${BOLD}${CYAN}🛠️  HERRAMIENTAS DE SISTEMA${NC}"
               echo -e "${GREEN} 1)${NC} 🔥 Firewall Manager (Abrir Puertos)"
               echo -e "${GREEN} 2)${NC} 👁️  Log Viewer (Tiempo Real)"
               echo -e "${GREEN} 3)${NC} 🧹 System Updater & Cleaner"
               echo -e "${GREEN} 4)${NC} 🩺 CWP Doctor (Fix MySQL/Panel)"
               read -r sys_choice
               case $sys_choice in
                   1) firewall_manager ;;
                   2) log_viewer ;;
                   3) system_updater ;;
                   4) cwp_doctor ;;
                   *) print_error "Opción no válida" ;;
               esac
               ;;
            
            6) quick_connect ;;
            7) 
               # Submenú integrado de túneles
               echo -e "\n${BOLD}Selecciona acción de túnel:${NC}"
               echo -e "${GREEN} 1)${NC} ⏳ Crear Túnel Temporal"
               echo -e "${GREEN} 2)${NC} 🔄 Crear Túnel Persistente (Reco-conexión)"
               echo -e "${GREEN} 3)${NC} 🔍 Verificar estado"
               echo -e "${RED} 4)${NC} ❌ Cerrar TODOS los túneles"
               echo -e -n "${YELLOW}Selecciona [1-4]: ${NC}"
               read -r t_choice
               case $t_choice in
                   1) db_tunnel_menu ;;
                   2) persistent_tunnel_menu ;;
                   3) check_tunnel_status ;;
                   4) close_tunnels ;;
                   *) print_error "Opción no válida" ;;
               esac
               ;;
            8) manage_vps_ssh_keys ;;
            9) run_configuration ;;
            10) 
               # Submenú Git
               echo -e "\n${BOLD}${CYAN}🚀 DESPLIEGUE Y GIT (VPS ➡️ Nube)${NC}"
               echo -e "${GREEN} 1)${NC} 📦 Desplegar Proyecto (Clone/Pull)"
               echo -e "${GREEN} 2)${NC} 🔑 Autorizar VPS en GitHub/GitLab (Deploy Keys)"
               read -r git_choice
               case $git_choice in
                   1) git_deploy_wizard ;;
                   2) manage_git_keys ;;
               esac
               ;;
            11) upload_file ;;
            12) download_file ;;
            13) local_doctor ;;
            14) environment_architect ;;
            15) local_deploy_menu ;;
            16) local_installers_menu ;;
            17) local_service_grid ;;
            18) local_domain_manager ;;
            19) local_port_exterminator ;;
            20) local_log_viewer ;;
            
            0) vps_architect_menu ;;
            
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
