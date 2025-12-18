#!/usr/bin/env bash
#===============================================================================
#
#          FILE: manager.sh
#
#         USAGE: ./manager.sh
#
#   DESCRIPTION: Script profesional CLI para gestión de conexión y 
#                administración de servidores VPS remotos.
#
#       OPTIONS: ---
#  REQUIREMENTS: ssh, ssh-keygen, ssh-copy-id, scp, nc (netcat)
#         NOTES: Requiere archivo .env con las configuraciones
#        AUTHOR: DevOps Engineer
#       VERSION: 1.0.0
#       CREATED: 2024
#===============================================================================

set -o pipefail

#===============================================================================
# CONFIGURACIÓN DE COLORES
#===============================================================================
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly MAGENTA='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly WHITE='\033[1;37m'
readonly BOLD='\033[1m'
readonly NC='\033[0m' # No Color

#===============================================================================
# VARIABLES GLOBALES
#===============================================================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${SCRIPT_DIR}/.env"
SSH_KEY_PATH="${HOME}/.ssh/id_ed25519_vps"
GIT_KEY_PATH="${HOME}/.ssh/id_ed25519_git"

#===============================================================================
# FUNCIONES DE UTILIDAD
#===============================================================================

# Imprime mensaje de éxito
print_success() {
    echo -e "${GREEN}✔ $1${NC}"
}

# Imprime mensaje de error
print_error() {
    echo -e "${RED}✖ ERROR: $1${NC}" >&2
}

# Imprime mensaje de advertencia
print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

# Imprime mensaje informativo
print_info() {
    echo -e "${CYAN}ℹ $1${NC}"
}

# Imprime encabezado
print_header() {
    echo -e "\n${MAGENTA}══════════════════════════════════════════════════════════════${NC}"
    echo -e "${BOLD}${WHITE}  $1${NC}"
    echo -e "${MAGENTA}══════════════════════════════════════════════════════════════${NC}\n"
}

# Imprime separador
print_separator() {
    echo -e "${BLUE}──────────────────────────────────────────────────────────────${NC}"
}

#===============================================================================
# VALIDACIÓN DE CONFIGURACIÓN
#===============================================================================

# Valida que el archivo .env existe y tiene las variables requeridas
validate_env() {
    local required_vars=("VPS_IP" "VPS_USER" "VPS_PORT" "REMOTE_UPLOAD_PATH" "LOCAL_DOWNLOAD_PATH" "PG_REMOTE_PORT" "PG_LOCAL_PORT" "MYSQL_REMOTE_PORT" "MYSQL_LOCAL_PORT")
    local missing_vars=()

    # Verificar existencia del archivo .env
    if [[ ! -f "$ENV_FILE" ]]; then
        print_error "El archivo .env no existe en: $ENV_FILE"
        print_info "Crea un archivo .env basándote en .env.example"
        exit 1
    fi

    # Cargar variables del .env
    set -a
    # shellcheck source=/dev/null
    source "$ENV_FILE"
    set +a

    # Verificar cada variable requerida
    for var in "${required_vars[@]}"; do
        if [[ -z "${!var}" ]]; then
            missing_vars+=("$var")
        fi
    done

    # Reportar variables faltantes
    if [[ ${#missing_vars[@]} -gt 0 ]]; then
        print_error "Faltan las siguientes variables en el archivo .env:"
        for var in "${missing_vars[@]}"; do
            echo -e "  ${RED}•${NC} $var"
        done
        exit 1
    fi

    print_success "Configuración .env validada correctamente"
}

#===============================================================================
# FUNCIONES DEL MENÚ
#===============================================================================

# 1. Conexión rápida SSH
quick_connect() {
    print_header "CONEXIÓN SSH AL VPS"
    print_info "Conectando a ${VPS_USER}@${VPS_IP}:${VPS_PORT}..."
    print_separator
    
    ssh -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}"
    local exit_code=$?
    
    if [[ $exit_code -ne 0 ]]; then
        print_error "La conexión SSH falló con código de salida: $exit_code"
        return 1
    fi
    
    print_success "Sesión SSH finalizada"
}

# 2. Menú de túneles de base de datos
db_tunnel_menu() {
    print_header "TÚNELES SSH A BASE DE DATOS"
    
    echo -e "${BOLD}${WHITE}  Selecciona el tipo de base de datos:${NC}"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${GREEN}  1)${NC} 🐘 PostgreSQL (${PG_LOCAL_PORT} → ${PG_REMOTE_PORT})"
    echo -e "${GREEN}  2)${NC} 🐬 MySQL (${MYSQL_LOCAL_PORT} → ${MYSQL_REMOTE_PORT})"
    echo -e "${GREEN}  3)${NC} 🔄 Abrir ambos túneles"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} ↩️  Volver al menú principal"
    echo ""
    
    echo -e -n "${YELLOW}Selecciona una opción [0-3]: ${NC}"
    read -r db_choice
    
    case $db_choice in
        1) open_pg_tunnel ;;
        2) open_mysql_tunnel ;;
        3) 
            open_pg_tunnel
            open_mysql_tunnel
            ;;
        0) return 0 ;;
        *) print_error "Opción inválida" ;;
    esac
}

# Función genérica para crear túnel
create_tunnel() {
    local db_name="$1"
    local local_port="$2"
    local remote_port="$3"
    local icon="$4"
    
    # Verificar si ya existe un túnel activo
    if pgrep -f "ssh.*-L ${local_port}:localhost:${remote_port}" > /dev/null; then
        print_warning "Ya existe un túnel ${db_name} activo en el puerto local ${local_port}"
        echo -e "\n¿Deseas cerrar el túnel existente y crear uno nuevo? (s/n): "
        read -r response
        if [[ "$response" =~ ^[Ss]$ ]]; then
            pkill -f "ssh.*-L ${local_port}:localhost:${remote_port}"
            print_success "Túnel anterior cerrado"
            sleep 1
        else
            return 0
        fi
    fi
    
    print_info "Creando túnel SSH para ${db_name}..."
    print_info "  Puerto local:  ${local_port}"
    print_info "  Puerto remoto: ${remote_port}"
    print_separator
    
    ssh -f -N -L "${local_port}:localhost:${remote_port}" -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}"
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        sleep 1
        if nc -z localhost "$local_port" 2>/dev/null; then
            print_success "${icon} Túnel ${db_name} creado exitosamente"
            print_info "Conecta tu cliente a: localhost:${local_port}"
        else
            print_warning "Túnel creado pero no se pudo verificar la conexión"
        fi
    else
        print_error "Error al crear el túnel ${db_name}"
        return 1
    fi
}

# Túnel PostgreSQL
open_pg_tunnel() {
    echo ""
    create_tunnel "PostgreSQL" "$PG_LOCAL_PORT" "$PG_REMOTE_PORT" "🐘"
}

# Túnel MySQL  
open_mysql_tunnel() {
    echo ""
    create_tunnel "MySQL" "$MYSQL_LOCAL_PORT" "$MYSQL_REMOTE_PORT" "🐬"
}

# 3. Gestión de llaves SSH para VPS
manage_vps_ssh_keys() {
    print_header "GESTIÓN DE LLAVES SSH (VPS)"
    
    # Verificar si ya existe la llave
    if [[ -f "$SSH_KEY_PATH" ]]; then
        print_info "Ya existe una llave SSH en: ${SSH_KEY_PATH}"
        echo -e "\n¿Deseas generar una nueva llave? (s/n): "
        read -r response
        if [[ ! "$response" =~ ^[Ss]$ ]]; then
            echo -e "\n¿Deseas copiar la llave existente al VPS? (s/n): "
            read -r copy_response
            if [[ "$copy_response" =~ ^[Ss]$ ]]; then
                copy_key_to_vps
            fi
            return 0
        fi
        
        # Hacer backup de la llave existente
        local backup_path="${SSH_KEY_PATH}.backup.$(date +%Y%m%d%H%M%S)"
        mv "$SSH_KEY_PATH" "$backup_path"
        mv "${SSH_KEY_PATH}.pub" "${backup_path}.pub" 2>/dev/null
        print_info "Backup creado en: ${backup_path}"
    fi
    
    # Generar nueva llave
    print_info "Generando nueva llave Ed25519..."
    echo -e "\nIngresa un comentario para la llave (ej: mi-laptop-vps):"
    read -r key_comment
    
    ssh-keygen -t ed25519 -f "$SSH_KEY_PATH" -C "${key_comment:-vps-key}" -N ""
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Llave generada exitosamente"
        print_info "Llave privada: ${SSH_KEY_PATH}"
        print_info "Llave pública: ${SSH_KEY_PATH}.pub"
        
        echo -e "\n¿Deseas copiar la llave al VPS ahora? (s/n): "
        read -r copy_response
        if [[ "$copy_response" =~ ^[Ss]$ ]]; then
            copy_key_to_vps
        fi
    else
        print_error "Error al generar la llave SSH"
        return 1
    fi
}

# Función auxiliar para copiar llave al VPS
copy_key_to_vps() {
    print_info "Copiando llave pública al VPS..."
    print_warning "Se te pedirá la contraseña del VPS"
    print_separator
    
    ssh-copy-id -i "${SSH_KEY_PATH}.pub" -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}"
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Llave copiada exitosamente"
        print_info "Ahora puedes conectarte sin contraseña usando:"
        echo -e "  ${WHITE}ssh -i ${SSH_KEY_PATH} -p ${VPS_PORT} ${VPS_USER}@${VPS_IP}${NC}"
    else
        print_error "Error al copiar la llave al VPS"
        return 1
    fi
}

# 4. Gestión de llaves Git
manage_git_keys() {
    print_header "GESTIÓN DE LLAVES GIT (GitHub/GitLab)"
    
    # Verificar si ya existe la llave
    if [[ -f "$GIT_KEY_PATH" ]]; then
        print_info "Ya existe una llave Git en: ${GIT_KEY_PATH}"
        echo -e "\n¿Deseas ver la llave pública existente? (s/n): "
        read -r show_response
        if [[ "$show_response" =~ ^[Ss]$ ]]; then
            print_separator
            echo -e "\n${GREEN}CLAVE PÚBLICA (copia esto en GitHub/GitLab):${NC}\n"
            cat "${GIT_KEY_PATH}.pub"
            echo ""
            print_separator
            return 0
        fi
        
        echo -e "\n¿Deseas generar una nueva llave? (s/n): "
        read -r response
        if [[ ! "$response" =~ ^[Ss]$ ]]; then
            return 0
        fi
        
        # Hacer backup
        local backup_path="${GIT_KEY_PATH}.backup.$(date +%Y%m%d%H%M%S)"
        mv "$GIT_KEY_PATH" "$backup_path"
        mv "${GIT_KEY_PATH}.pub" "${backup_path}.pub" 2>/dev/null
        print_info "Backup creado en: ${backup_path}"
    fi
    
    # Generar nueva llave
    print_info "Generando nueva llave Ed25519 para Git..."
    echo -e "\nIngresa tu email (para el comentario de la llave):"
    read -r git_email
    
    ssh-keygen -t ed25519 -f "$GIT_KEY_PATH" -C "${git_email:-git-key}" -N ""
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Llave generada exitosamente"
        
        # Agregar al ssh-agent
        eval "$(ssh-agent -s)" > /dev/null 2>&1
        ssh-add "$GIT_KEY_PATH" > /dev/null 2>&1
        
        print_separator
        echo -e "\n${GREEN}CLAVE PÚBLICA (copia esto en GitHub/GitLab):${NC}\n"
        cat "${GIT_KEY_PATH}.pub"
        echo ""
        print_separator
        
        print_info "Agrega esta configuración a tu ~/.ssh/config:"
        echo -e "
${WHITE}Host github.com
    HostName github.com
    User git
    IdentityFile ${GIT_KEY_PATH}

Host gitlab.com
    HostName gitlab.com
    User git
    IdentityFile ${GIT_KEY_PATH}${NC}
"
    else
        print_error "Error al generar la llave Git"
        return 1
    fi
}

# 5. Subir archivo al servidor
upload_file() {
    print_header "SUBIR ARCHIVO AL SERVIDOR"
    
    echo -e "Ingresa la ruta completa del archivo local a subir:"
    read -r local_file
    
    # Expandir ~ si se usa
    local_file="${local_file/#\~/$HOME}"
    
    if [[ ! -f "$local_file" ]]; then
        print_error "El archivo no existe: ${local_file}"
        return 1
    fi
    
    local filename
    filename=$(basename "$local_file")
    local remote_path="${REMOTE_UPLOAD_PATH}/${filename}"
    
    print_info "Archivo local: ${local_file}"
    print_info "Destino remoto: ${remote_path}"
    echo -e "\n¿Deseas continuar? (s/n): "
    read -r confirm
    
    if [[ ! "$confirm" =~ ^[Ss]$ ]]; then
        print_warning "Operación cancelada"
        return 0
    fi
    
    print_separator
    print_info "Subiendo archivo..."
    
    scp -P "$VPS_PORT" "$local_file" "${VPS_USER}@${VPS_IP}:${remote_path}"
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Archivo subido exitosamente a: ${remote_path}"
    else
        print_error "Error al subir el archivo (código: ${exit_code})"
        return 1
    fi
}

# 6. Descargar archivo del servidor
download_file() {
    print_header "DESCARGAR ARCHIVO DEL SERVIDOR"
    
    echo -e "Ingresa la ruta completa del archivo remoto a descargar:"
    read -r remote_file
    
    if [[ -z "$remote_file" ]]; then
        print_error "Debes especificar una ruta de archivo"
        return 1
    fi
    
    local filename
    filename=$(basename "$remote_file")
    local local_path="${LOCAL_DOWNLOAD_PATH}/${filename}"
    
    # Expandir ~ si se usa
    local_path="${local_path/#\~/$HOME}"
    
    # Crear directorio local si no existe
    mkdir -p "$(dirname "$local_path")"
    
    print_info "Archivo remoto: ${remote_file}"
    print_info "Destino local: ${local_path}"
    echo -e "\n¿Deseas continuar? (s/n): "
    read -r confirm
    
    if [[ ! "$confirm" =~ ^[Ss]$ ]]; then
        print_warning "Operación cancelada"
        return 0
    fi
    
    print_separator
    print_info "Descargando archivo..."
    
    scp -P "$VPS_PORT" "${VPS_USER}@${VPS_IP}:${remote_file}" "$local_path"
    local exit_code=$?
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Archivo descargado exitosamente a: ${local_path}"
    else
        print_error "Error al descargar el archivo (código: ${exit_code})"
        return 1
    fi
}

# 7. Estado del servidor
server_status() {
    print_header "ESTADO DEL SERVIDOR"
    print_info "Obteniendo información del servidor..."
    print_separator
    
    echo -e "\n${BOLD}${CYAN}═══ USO DE DISCO ═══${NC}\n"
    ssh -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}" "df -h"
    
    echo -e "\n${BOLD}${CYAN}═══ USO DE MEMORIA ═══${NC}\n"
    ssh -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}" "free -m"
    
    echo -e "\n${BOLD}${CYAN}═══ CARGA DEL SISTEMA ═══${NC}\n"
    ssh -p "$VPS_PORT" "${VPS_USER}@${VPS_IP}" "uptime"
    
    local exit_code=$?
    
    print_separator
    
    if [[ $exit_code -eq 0 ]]; then
        print_success "Información obtenida correctamente"
    else
        print_error "Error al obtener información del servidor"
        return 1
    fi
}

# 8. Cerrar túneles activos
close_tunnels() {
    print_header "CERRAR TÚNELES SSH ACTIVOS"
    
    local tunnels
    tunnels=$(pgrep -f "ssh.*-L.*:localhost:" 2>/dev/null)
    
    if [[ -z "$tunnels" ]]; then
        print_info "No hay túneles SSH activos"
        return 0
    fi
    
    print_info "Túneles SSH activos encontrados:"
    ps aux | grep "ssh.*-L" | grep -v grep
    
    echo -e "\n¿Deseas cerrar todos los túneles? (s/n): "
    read -r confirm
    
    if [[ "$confirm" =~ ^[Ss]$ ]]; then
        pkill -f "ssh.*-L.*:localhost:"
        print_success "Todos los túneles han sido cerrados"
    else
        print_warning "Operación cancelada"
    fi
}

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
    echo "                      █            ████            ████            █"
    echo "                      █               ████      ████               █"
    echo "                      █                  ████████                  █"
    echo "                      ██                    ██                    ██"
    echo "                        ███                 ██                 ███"
    echo "                           ██               ██               ██"
    echo "                           █  ███           ██           ███  █"
    echo "                           █      ██        ██        ██      █"
    echo "                           █        ██      ██      ██        █"
    echo "                           █          █     ██     █          █"
    echo "                           █          █     ██     █          █"
    echo "                           ███        █     ██     █        ███"
    echo "                              ███     █     ██     █     ███"
    echo "                                 ████ █     ██     █ ████"
    echo "                                     ██     ██     ██"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                      █     ██     █"
    echo "                                       ██   ██   ██"
    echo "                                         ███  ███"
    echo "                                           ████"
    echo "                                            ██"
    echo -e "${NC}"
    echo -e "${WHITE}                  VPS Connection Manager v1.0${NC}"
    echo -e "${MAGENTA}                         by kocofox${NC}"
    echo ""
    echo -e "${WHITE}Servidor: ${GREEN}${VPS_USER}@${VPS_IP}:${VPS_PORT}${NC}"
    echo ""
    
    echo -e "${BOLD}${WHITE}  MENÚ PRINCIPAL${NC}"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${GREEN}  1)${NC} 🔗 Conexión rápida SSH"
    echo -e "${GREEN}  2)${NC} 🔒 Abrir túnel a base de datos"
    echo -e "${GREEN}  3)${NC} 🔑 Gestión de llaves SSH (VPS)"
    echo -e "${GREEN}  4)${NC} 🐙 Gestión de llaves Git"
    echo -e "${GREEN}  5)${NC} ⬆️  Subir archivo al servidor"
    echo -e "${GREEN}  6)${NC} ⬇️  Descargar archivo del servidor"
    echo -e "${GREEN}  7)${NC} 📊 Estado del servidor"
    echo -e "${GREEN}  8)${NC} ❌ Cerrar túneles activos"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${RED}  0)${NC} 🚪 Salir"
    echo ""
}

#===============================================================================
# MAIN
#===============================================================================

main() {
    # Validar configuración al inicio
    validate_env
    
    while true; do
        show_menu
        echo -e -n "${YELLOW}Selecciona una opción [0-8]: ${NC}"
        read -r choice
        
        case $choice in
            1) quick_connect ;;
            2) db_tunnel_menu ;;
            3) manage_vps_ssh_keys ;;
            4) manage_git_keys ;;
            5) upload_file ;;
            6) download_file ;;
            7) server_status ;;
            8) close_tunnels ;;
            0)
                echo ""
                print_success "¡Hasta luego! 👋"
                exit 0
                ;;
            *)
                print_error "Opción inválida. Por favor selecciona 0-8"
                ;;
        esac
        
        echo ""
        echo -e "${YELLOW}Presiona ENTER para continuar...${NC}"
        read -r
    done
}

# Ejecutar script principal
main "$@"
