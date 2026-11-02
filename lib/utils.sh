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
DIM='\033[2m'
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
    echo -e "${BLUE}────────────────────────────────────────────────────────────────────────${NC}"
}

print_section_header() {
    echo -e "${BOLD}${CYAN}╔══════════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BOLD}${CYAN}║  $1${NC}"
    echo -e "${BOLD}${CYAN}╚══════════════════════════════════════════════════════════════════════╝${NC}"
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

#===============================================================================
# FUNCTION: remote_exec
# DESCRIPTION: Ejecuta un comando en el VPS con control de errores y formateo.
# ARGS:
#   $1 - Comando a ejecutar en el VPS
#   $2 - Sudo requerido (true/false) [default: false]
#   $3 - Silencioso (true/false) [default: false]
#===============================================================================
remote_exec() {
    local cmd="$1"
    local use_sudo="${2:-false}"
    local silent="${3:-false}"
    
    if ! is_vps_configured; then
        print_error "VPS no configurado. Ve a la opción 27."
        return 254
    fi
    
    local ssh_cmd=$(build_ssh_cmd)
    local final_cmd="$cmd"
    
    if [[ "$use_sudo" == "true" && "$VPS_USER" != "root" ]]; then
        final_cmd="sudo bash -c '$cmd'"
    fi
    
    log_activity "EXEC_REMOTE: $final_cmd"
    
    if [[ "$silent" == "true" ]]; then
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "$final_cmd" >/dev/null 2>&1
    else
        $ssh_cmd "${VPS_USER}@${VPS_IP}" "$final_cmd"
    fi
    return $?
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
    if command -v sudo > /dev/null 2>&1; then
        return 0
    fi
    return 1
}

run_priv() {
    local cmd="$@"
    if [[ $EUID -eq 0 ]]; then
        $cmd
    elif command -v sudo > /dev/null 2>&1; then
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

#===============================================================================
# UX HELPER FUNCTIONS
# Contextual help, examples, validations, and next steps
#===============================================================================

# Show inline tip with lightbulb icon
show_help_tip() {
    local tip="$1"
    echo -e "${DIM}💡 $tip${NC}"
}

# Show examples in dimmed text
show_examples() {
    echo -e "${DIM}   Ejemplos: $@${NC}"
}

# Show numbered list of next steps after operation
show_next_steps() {
    echo -e "\n${BOLD}${CYAN}📋 PRÓXIMOS PASOS:${NC}"
    local i=1
    for step in "$@"; do
        echo -e "${BOLD}$i.${NC} $step"
        ((i++))
    done
    echo ""
}

# Get server's public IP address
get_server_ip() {
    local ssh_cmd=$(build_ssh_cmd)
    $ssh_cmd "${VPS_USER}@${VPS_IP}" "curl -s ifconfig.me 2>/dev/null || curl -s icanhazip.com 2>/dev/null || echo 'Unable to detect IP'"
}

# Check if DNS points to this server
check_dns_points_here() {
    local domain="$1"
    
    # Get server IP
    local server_ip=$(get_server_ip)
    
    # Get DNS IP
    local dns_ip=$(dig +short "$domain" @8.8.8.8 2>/dev/null | grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' | head -1)
    
    # Compare
    if [[ -n "$dns_ip" && "$dns_ip" == "$server_ip" ]]; then
        return 0  # DNS points here
    else
        return 1  # DNS doesn't point here
    fi
}

# Show progress spinner for long operations
show_progress_spinner() {
    local message="$1"
    local duration="${2:-5}"
    
    echo -e -n "${CYAN}$message${NC} "
    for ((i=0; i<duration; i++)); do
        echo -n "."
        sleep 1
    done
    echo ""
}

# Validate domain format (basic)
validate_domain() {
    local domain="$1"
    
    # Basic domain validation regex
    # Allows: example.com, sub.example.com, my-site.com, *.example.com
    if [[ "$domain" =~ ^(\*\.)?[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*\.[a-zA-Z]{2,}$ ]]; then
        return 0
    else
        return 1
    fi
}

# Validate email format
validate_email() {
    local email="$1"
    
    # Basic email validation regex
    if [[ "$email" =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
        return 0
    else
        return 1
    fi
}

# Validate port number (1-65535)
validate_port() {
    local port="$1"
    
    if [[ "$port" =~ ^[0-9]+$ ]] && [ "$port" -ge 1 ] && [ "$port" -le 65535 ]; then
        return 0
    else
        return 1
    fi
}

# Validate file/directory path
validate_path() {
    local path="$1"
    local type="${2:-any}"  # file, directory, or any
    
    case $type in
        file)
            [[ -f "$path" ]]
            ;;
        directory)
            [[ -d "$path" ]]
            ;;
        *)
            [[ -e "$path" ]]
            ;;
    esac
}

# Show operation in progress with estimated time
show_operation_progress() {
    local operation="$1"
    local estimated_time="$2"
    
    echo -e "${CYAN}⏳ $operation...${NC}"
    if [[ -n "$estimated_time" ]]; then
        echo -e "${DIM}   Tiempo estimado: ~$estimated_time${NC}"
    fi
}

# Show contextual description for features
show_feature_description() {
    local description="$1"
    echo -e "${CYAN}$description${NC}\n"
}

# Show use cases for a feature
show_use_cases() {
    echo -e "${BOLD}Casos de uso comunes:${NC}"
    for case in "$@"; do
        echo -e "  • $case"
    done
    echo ""
}

#===============================================================================
# GIT HELPERS (Shared between remote and local deploy)
#===============================================================================

# Clone with visual progress
# Usage: git_clone_with_progress <repo_url> <target_dir> [ssh_cmd]
git_clone_with_progress() {
    local repo="$1"
    local target="$2"
    local ssh_cmd="${3:-}"  # Optional for remote execution
    
    echo -e "\n${CYAN}Clonando repositorio...${NC}"
    
    if [[ -n "$ssh_cmd" ]]; then
        # Remote clone
        if $ssh_cmd "git clone --progress $repo $target 2>&1 | grep -E 'Cloning|Receiving objects|Resolving deltas'"; then
            print_success "✓ Repositorio clonado"
            return 0
        else
            return 1
        fi
    else
        # Local clone
        if git clone --progress "$repo" "$target" 2>&1 | grep --line-buffered -E 'Cloning|Receiving objects|Resolving deltas'; then
            print_success "✓ Repositorio clonado"
            return 0
        else
            return 1
        fi
    fi
}

# Interactive branch selector
# Usage: git_branch_selector <repo_path> [ssh_cmd]
# Returns: Sets global variable SELECTED_BRANCH
git_branch_selector() {
    local repo_path="$1"
    local ssh_cmd="${2:-}"  # Optional for remote execution
    SELECTED_BRANCH=""
    
    local current_branch=""
    local available_branches=""
    
    if [[ -n "$ssh_cmd" ]]; then
        # Remote repo
        current_branch=$($ssh_cmd "cd $repo_path && git branch --show-current 2>/dev/null")
        available_branches=$($ssh_cmd "cd $repo_path && git branch -r 2>/dev/null | grep -v HEAD | sed 's/origin\///; s/^[[:space:]]*//'")
    else
        # Local repo
        current_branch=$(cd "$repo_path" && git branch --show-current 2>/dev/null)
        available_branches=$(cd "$repo_path" && git branch -r 2>/dev/null | grep -v HEAD | sed 's/origin\///; s/^[[:space:]]*//') 
    fi
    
    if [[ -z "$current_branch" ]]; then
        current_branch="main"
    fi
    
    echo -e "${BOLD}Branch actual:${NC} ${CYAN}$current_branch${NC}"
    
    if [[ -n "$available_branches" ]]; then
        echo -e "\n${DIM}Branches disponibles:${NC}"
        local branch_array=()
        while IFS= read -r branch; do
            branch_array+=("$branch")
        done <<< "$available_branches"
        
        for i in "${!branch_array[@]}"; do
            echo "  $((i+1)). ${branch_array[$i]}"
        done
        
        echo -e "\n¿Cambiar de branch? (número, nombre o Enter para mantener $current_branch)"
        read -r new_branch
        
        if [[ -n "$new_branch" ]]; then
            # Check if input is a number
            if [[ "$new_branch" =~ ^[0-9]+$ ]]; then
                local index=$((new_branch - 1))
                if [[ $index -ge 0 && $index -lt ${#branch_array[@]} ]]; then
                    new_branch="${branch_array[$index]}"
                fi
            fi
            
            # Only checkout if different from current
            if [[ "$new_branch" != "$current_branch" ]]; then
                print_info "Cambiando a branch: $new_branch"
                if [[ -n "$ssh_cmd" ]]; then
                    $ssh_cmd "cd $repo_path && git checkout $new_branch 2>/dev/null"
                else
                    (cd "$repo_path" && git checkout "$new_branch" 2>/dev/null)
                fi
                SELECTED_BRANCH="$new_branch"
            else
                print_info "Ya estás en branch: $current_branch"
                SELECTED_BRANCH="$current_branch"
            fi
        else
            SELECTED_BRANCH="$current_branch"
        fi
    else
        SELECTED_BRANCH="$current_branch"
    fi
}
