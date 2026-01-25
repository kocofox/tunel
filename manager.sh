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

#===============================================================================
# MENÚ PRINCIPAL
#===============================================================================

show_menu() {
    clear
    echo -e "${BLUE}"
    echo "                      █████                                    ████"
    echo "                      █   ████                              ████   █"
    echo "                      █      ████                        ████      █"
    echo "                      █         ████                  ████         █"
    echo -e "${NC}"
    echo -e "${BOLD}${WHITE}               VPS COMMANDER & TOOLS v2.2${NC}"
    echo -e "${MAGENTA}                         by kocofox${NC}"
    echo ""
    echo -e -n "${WHITE}Servidor: ${GREEN}${VPS_USER}@${VPS_IP}:${VPS_PORT}${NC}  "
    show_connection_status
    echo ""
    
    # Columna 1: VPS Commander
    echo -e "${BOLD}${CYAN}🚀 COMANDANTE VPS                       🛠️  CONEXIÓN & HERRAMIENTAS${NC}"
    echo -e "${BLUE}──────────────────                      ──────────────────${NC}"
    echo -e "${GREEN} 1)${NC} 🔬 Auditoría Completa               ${GREEN} 6)${NC} 🔗 Conexión Rápida SSH"
    echo -e "${GREEN} 2)${NC} 🌐 Gestor Servidor Web              ${GREEN} 7)${NC} 🔒 Gestor de Túneles"
    echo -e "${GREEN} 3)${NC} 🛡️  Auditoría Seguridad              ${GREEN} 8)${NC} 🔑 Llaves VPS"
    echo -e "${GREEN} 4)${NC} 💾 Gestor Base Datos                ${GREEN} 9)${NC} ⚙️  Configuración (.env)"
    echo -e "${GREEN} 5)${NC} 🛠️  Herramientas Sistema             ${GREEN} 10)${NC} 🐙 Gestor Git"
    echo -e "                                        ${GREEN} 11)${NC} ⬆️  Subir Archivo"
    echo -e "                                        ${GREEN} 12)${NC} ⬇️  Descargar Archivo"
    echo ""
    
    # Sección 2: Local Studio
    echo -e "${BOLD}${CYAN}💻 ESTUDIO DE DESARROLLO LOCAL${NC}"
    echo -e "${BLUE}──────────────────────────────────────${NC}"
    echo -e "${GREEN} 13)${NC} 🩺 Doctor Local (Auditoría)         ${GREEN} 17)${NC} 🎛️  Grid de Servicios"
    echo -e "${GREEN} 14)${NC} 🏗️  Arquitecto Entorno               ${GREEN} 18)${NC} 🌐 Gestor de Dominios"
    echo -e "${GREEN} 15)${NC} 🐳 Dockerizar Proyectos             ${GREEN} 19)${NC} 🔫 Exterminador Puertos"
    echo -e "${GREEN} 16)${NC} 📥 Instaladores (Node/PHP)          ${GREEN} 20)${NC} 🕵️  Visor de Logs"
    
    echo -e "${BLUE}────────────────────────────────────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} 🚪 Salir"
    echo ""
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
            2) web_server_menu ;;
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
               read -r sys_choice
               case $sys_choice in
                   1) firewall_manager ;;
                   2) log_viewer ;;
                   3) system_updater ;;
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
               echo -e "\n${BOLD}${CYAN}🐙 GIT MANAGER${NC}"
               echo -e "${GREEN} 1)${NC} 🚀 Deploy (Clone/Pull)"
               echo -e "${GREEN} 2)${NC} 🔑 Gestionar Llaves Git"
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
            15) 
               echo -e "\n${BOLD}${CYAN}🐳 DOCKERIZER & PROJECTS${NC}"
               echo -e "1) The Dockerizer\n2) Bootstrapper (New Project)\n0) Back"
               read -r d_ch
               case $d_ch in
                   1) the_dockerizer ;;
                   2) bootstrap_project ;;
               esac
               ;;
            16) local_installers_menu ;;
            17) local_service_grid ;;
            18) local_domain_manager ;;
            19) local_port_exterminator ;;
            20) local_log_watcher ;;
            0)
                echo ""
                print_success "¡Hasta luego! 👋"
                exit 0
                ;;
            *)
                print_error "Opción inválida."
                ;;
        esac
        
        echo ""
        echo -e "${YELLOW}Presiona ENTER para continuar...${NC}"
        read -r
    done
}

# Ejecutar script principal
main "$@"
