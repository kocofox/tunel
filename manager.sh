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
    echo -e "${GREEN} 13)${NC} 🩺 Doctor Local (Auditoría)         ${GREEN} 16)${NC} 🏗️  Arquitecto Entorno"
    echo -e "${GREEN} 14)${NC} 🐳 Dockerizar Proyectos             ${GREEN} 17)${NC} 🎛️  Grid de Servicios"
    echo -e "${GREEN} 15)${NC} 📥 Instaladores (Node/PHP)          ${GREEN} 18)${NC} 🌐 Gestor de Dominios"
    
    echo -e "${BLUE}────────────────────────────────────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} 🚪 Salir"
    echo ""
}

#===============================================================================
# MAIN
#===============================================================================

main() {
    # Validar configuración al inicio
    validate_env
    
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
            9) 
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
            10) manage_git_keys ;; # Moved Git Manager here for layout balance
            11) upload_file ;;
            12) download_file ;;
            13) local_doctor ;;
            14) 
               echo -e "\n${BOLD}${CYAN}🐳 DOCKERIZER & PROJECTS${NC}"
               echo -e "1) The Dockerizer\n2) Bootstrapper (New Project)\n0) Back"
               read -r d_ch
               case $d_ch in
                   1) the_dockerizer ;;
                   2) bootstrap_project ;;
               esac
               ;;
            15) local_installers_menu ;;
            16) environment_architect ;;
            17) local_service_grid ;;
            18) local_domain_manager ;;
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
