#!/usr/bin/env bash

#===============================================================================
# UTILS MODULE
# Colors, Headers, Helpers
#===============================================================================

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# SSH Multiplexing Settings
SSH_CONTROL_PATH="/tmp/vps-manager-%r@%h:%p"
SSH_CONTROL_PERSIST="4h"  # Mantener conexión activa 4 horas
SSH_KEEPALIVE_INTERVAL="60"  # Enviar ping cada 60 segundos
SSH_KEEPALIVE_COUNT="3"

# Printers
print_success() {
    echo -e "${GREEN}✔ $1${NC}"
}

print_error() {
    echo -e "${RED}✖ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

print_header() {
    echo -e "\n${BOLD}${MAGENTA}=== $1 ===${NC}"
    echo -e "${MAGENTA}$(printf '%.0s=' {1..40})${NC}\n"
}

print_separator() {
    echo -e "${BLUE}----------------------------------------${NC}"
}

log_activity() {
    local msg="$1"
    local timestamp=$(date "+%Y-%m-%d %H:%M:%S")
    # Log to file if directory is writable, otherwise just ignore or echo
    if [[ -w "${SCRIPT_DIR}" ]]; then
        echo "[$timestamp] $msg" >> "${SCRIPT_DIR}/manager.log"
    fi
}

# SSH Builders
build_ssh_cmd() {
    local cmd="ssh -p ${VPS_PORT} -o StrictHostKeyChecking=no -o ControlMaster=auto -o ControlPath=${SSH_CONTROL_PATH} -o ControlPersist=${SSH_CONTROL_PERSIST} -o ServerAliveInterval=${SSH_KEEPALIVE_INTERVAL}"
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        echo "$cmd -i $SSH_KEY_PATH"
    else
        echo "sshpass -p $SSH_PASS $cmd"
    fi
}

build_scp_cmd() {
    local cmd="scp -P ${VPS_PORT} -o StrictHostKeyChecking=no -o ControlPath=${SSH_CONTROL_PATH}"
    if [[ -n "$SSH_KEY_PATH" && -f "$SSH_KEY_PATH" ]]; then
        echo "$cmd -i $SSH_KEY_PATH"
    else
        echo "sshpass -p $SSH_PASS $cmd"
    fi
}

# SSH Connection Status
is_ssh_connected() {
    ssh -O check -S "${SSH_CONTROL_PATH}" "${VPS_USER}@${VPS_IP}" >/dev/null 2>&1
}

close_ssh_connection() {
    if is_ssh_connected; then
        ssh -O exit -S "${SSH_CONTROL_PATH}" "${VPS_USER}@${VPS_IP}" >/dev/null 2>&1
    fi
}

show_connection_status() {
    if is_ssh_connected; then
        echo -e "${GREEN}● Conectado (Multiplex)${NC}"
    else
        echo -e "${WHITE}○ Desconectado${NC}"
    fi
}

# Env Management
load_env() {
    if [[ -f "$ENV_FILE" ]]; then
        set -a
        source "$ENV_FILE"
        set +a
    else
        # No .env found, that's okay for first run
        return 1
    fi
}

is_vps_configured() {
    [[ -n "$VPS_IP" && -n "$VPS_USER" ]]
}

ensure_vps_config() {
    if ! is_vps_configured; then
        print_error "Configuración de VPS no detectada."
        print_info "Por favor configura tu servidor en el Menú > Configuración."
        return 1
    fi
}

validate_env() {
    # Deprecated compatibility wrapper, or strictly used for VPS commands
    load_env
    # We do NOT exit here anymore to allow Local usage
}

# OS Detectors
get_remote_os() {
    local ssh_cmd=$(build_ssh_cmd)
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -q 'ID=alpine' /etc/os-release"; then echo "alpine"; return; fi
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -q 'ID=ubuntu' /etc/os-release"; then echo "ubuntu"; return; fi
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -q 'ID=debian' /etc/os-release"; then echo "debian"; return; fi
    if $ssh_cmd "${VPS_USER}@${VPS_IP}" "grep -q 'ID=\"almalinux\"' /etc/os-release"; then echo "almalinux"; return; fi
    echo "unknown"
}

get_os_info() {
    local os_id=$1
    PKG_MANAGER=""
    WEB_SERVICE=""
    case $os_id in
        ubuntu|debian)
            PKG_MANAGER="apt-get"
            WEB_SERVICE="nginx"
            ;;
        almalinux|centos|fedora)
            PKG_MANAGER="dnf"
            WEB_SERVICE="nginx"
            ;;
        alpine)
            PKG_MANAGER="apk"
            WEB_SERVICE="nginx"
            ;;
        *)
            PKG_MANAGER="unknown"
            WEB_SERVICE="nginx"
            ;;
    esac
}

get_local_os() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        echo "mac"
    elif [[ "$OSTYPE" == "msys" || "$OSTYPE" == "win32" ]]; then
        echo "win"
    else
        echo "linux"
    fi
}


# Permission Helpers
has_sudo() {
    # Check if we can use sudo without password or if we are root
    if [[ $EUID -eq 0 ]]; then return 0; fi
    if command -v sudo >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

run_priv() {
    local cmd="$@"
    if [[ $EUID -eq 0 ]]; then
        $cmd
    elif command -v sudo >/dev/null 2>&1; then
        # Try sudo, if fails (password rejection), soft fail
        sudo -n $cmd 2>/dev/null || sudo $cmd
    else
        print_warning "Sin permisos de root/sudo para: $cmd"
        print_info "Intentando ejecutar como usuario actual..."
        $cmd
    fi
}

ensure_write_perm() {
    local path="$1"
    if [[ ! -w "$path" ]]; then
        if ! has_sudo; then
            print_error "No tengo permisos de escritura en $path y no hay sudo."
            return 1
        fi
    fi
}

# Interactive Directory Browser
directory_browser() {
    local start_dir="${1:-$HOME}"
    local current_dir="$start_dir"
    
    # Resolve absolute path if needed
    if [[ ! -d "$current_dir" ]]; then
        current_dir=$(pwd)
    fi
    
    while true; do
        clear
        print_header "📂 EXPLORADOR: $current_dir"
        
        # Array for selection
        local dirs=()
        local i=1
        
        # Option to go up
        echo -e "${YELLOW} 0)${NC} [..] SUBIR NIVEL"
        
        # Option to select current
        echo -e "${GREEN} S)${NC} ✅ SELECCIONAR: ${BOLD}$current_dir${NC}"
        echo ""
        
        # List directories using find (maxdepth 1)
        # We need a robust loop here. 
        # Using a temporary file or process substitution avoids subshell variable loss
        
        while IFS= read -r d; do
            local dirname=$(basename "$d")
            # Skip hidden dirs optionally? For now show all except . and ..
            if [[ "$dirname" != "." && "$dirname" != ".." ]]; then
                dirs+=("$d")
                echo -e " ${CYAN}$i)${NC} 📁 $dirname"
                ((i++))
            fi
        done < <(find "$current_dir" -maxdepth 1 -type d -not -path '*/.*' 2>/dev/null | sort)
        
        echo -e "${RED} C)${NC} Cancelar"
        
        echo -e -n "\n${BOLD}Navegar (número) o Seleccionar (S): ${NC}"
        read -r op
        
        case $op in
            0) 
               current_dir=$(dirname "$current_dir") 
               ;;
            [Ss]*) 
               BROWSER_RESULT="$current_dir"
               return 0 
               ;;
            [Cc]*) 
               return 1 
               ;;
            *)
               if [[ "$op" =~ ^[0-9]+$ ]] && [ "$op" -le "${#dirs[@]}" ] && [ "$op" -gt 0 ]; then
                   current_dir="${dirs[$((op-1))]}"
               else
                   # Invalid input, just wait
                   echo "Opción inválida..."
                   sleep 1
               fi
               ;;
        esac
    done
}
