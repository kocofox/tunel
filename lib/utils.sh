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

# Env Validation
validate_env() {
    if [[ ! -f "$ENV_FILE" ]]; then
        print_error "Archivo .env no encontrado en: $ENV_FILE"
        print_info "Por favor copia .env.example a .env y configura tus credenciales."
        exit 1
    fi
    set -a
    source "$ENV_FILE"
    set +a
    
    local required_vars=("VPS_IP" "VPS_USER" "VPS_PORT")
    for var in "${required_vars[@]}"; do
        if [[ -z "${!var}" ]]; then
            print_error "Variable requerida no definida: $var"
            exit 1
        fi
    done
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
