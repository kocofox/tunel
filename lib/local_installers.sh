#!/usr/bin/env bash

#===============================================================================
# LOCAL INSTALLERS MODULE
# Utils to install stacks on Mac/Win/Linux
#===============================================================================

install_docker_engine() {
    print_header "🐳 DOCKER INSTALLER"
    local os=$(get_local_os)
    
    if command -v docker >/dev/null; then
        print_success "Docker ya está instalado."
        return 0
    fi
    
    print_info "Detectando sistema: ${os}"
    echo -e "¿Deseas instalar Docker Desktop/Engine ahora? (s/n)"
    read -r confirm
    [[ ! "$confirm" =~ ^[Ss]$ ]] && return 0
    
    case $os in
        mac)
            print_info "Instalando Docker Desktop via Homebrew..."
            brew install --cask docker
            print_success "Instalación completada. Por favor abre 'Docker' en tus Aplicaciones para iniciarlo."
            ;;
        win)
            print_info "Instalando Docker Desktop via Winget..."
            cmd.exe /c "winget install Docker.DockerDesktop"
            print_success "Instalación completada. Reinicia tu terminal."
            ;;
        linux)
            print_info "Instalando Docker Engine (Script Oficial)..."
            curl -fsSL https://get.docker.com | sh
            
            print_info "Añadiendo usuario actual al grupo docker..."
            sudo usermod -aG docker "$USER"
            print_warning "Debes cerrar sesión y volver a entrar para usar docker sin sudo."
            ;;
    esac
}

install_local_node() {
    local target_ver="$1"
    print_header "🟢 INSTALADOR DE NODE.JS (NVM)"
    local os=$(get_local_os)
    
    # Windows logic
    if [[ "$os" == "win" ]]; then
         print_info "Windows detectado: Usando winget..."
         cmd.exe /c "winget install OpenJS.NodeJS.LTS"
         return
    fi
    
    # Install NVM if missing
    if [ ! -d "$HOME/.nvm" ]; then
        print_info "Instalando NVM..."
        curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.5/install.sh | bash
    fi
    export NVM_DIR="$HOME/.nvm"
    [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
    
    # Interactive selection if no arg provided
    if [[ -z "$target_ver" ]]; then
        echo -e "${BOLD}¿Qué versión deseas instalar?${NC}"
        echo -e "${GREEN} 1)${NC} LTS (Recomendado - Estabillidad)"
        echo -e "${GREEN} 2)${NC} Latest (Última versión)"
        echo -e "${GREEN} 3)${NC} v20 (Iron)"
        echo -e "${GREEN} 4)${NC} v18 (Hydrogen)"
        echo -e "${GREEN} 5)${NC} v16 (Legacy)"
        read -r v
        case $v in
            1) target_ver="--lts" ;;
            2) target_ver="node" ;;
            3) target_ver="20" ;;
            4) target_ver="18" ;;
            5) target_ver="16" ;;
            *) target_ver="--lts" ;;
        esac
    fi
    
    print_info "Instalando Node.js ($target_ver)..."
    nvm install "$target_ver"
    nvm use "$target_ver"
    nvm alias default "$target_ver"
    
    print_info "Instalando gestores de paquetes globales (yarn, pnpm)..."
    npm install -g yarn pnpm
    
    print_success "Node.js instalado y configurado."
    node -v
}

install_local_php() {
    local target_ver="$1"
    print_header "🐘 INSTALADOR DE PHP"
    local os=$(get_local_os)
    
    # Interactive selection if no arg
    if [[ -z "$target_ver" ]]; then
        echo -e "${BOLD}¿Qué versión de PHP necesitas?${NC}"
        echo -e "${GREEN} 1)${NC} 8.3 (Última estable)"
        echo -e "${GREEN} 2)${NC} 8.2 (Estándar actual)"
        echo -e "${GREEN} 3)${NC} 8.1 (Legacy moderno)"
        echo -e "${GREEN} 4)${NC} 7.4 (Legacy antiguo)"
        read -r v
        case $v in
            1) target_ver="8.3" ;;
            2) target_ver="8.2" ;;
            3) target_ver="8.1" ;;
            4) target_ver="7.4" ;;
            *) target_ver="8.2" ;;
        esac
    fi
    
    print_info "Instalando PHP $target_ver..."
    
    if [[ "$os" == "mac" ]]; then
        brew tap shivammathur/php
        brew install "shivammathur/php/php@$target_ver"
        
        print_info "Vinculando versión..."
        brew link --overwrite --force "php@$target_ver"
        
        # Check Composer
        if ! command -v composer >/dev/null; then
            print_info "Instalando Composer..."
            brew install composer
        fi
        
    elif [[ "$os" == "win" ]]; then
        # Winget is less flexible with versions via ID easily, generic install usually gets latest
        # We might need chocolatey or scoop for specific versions, but let's try winget best effort or specific IDs if known
        print_info "En Windows (Winget) se instalará la versión disponible..."
        cmd.exe /c "winget install XP89DCGQ3K6VLD" # Generic PHP ID often

    elif [[ "$os" == "linux" ]]; then
        if [ -f /etc/debian_version ]; then
            # Debian/Ubuntu
            print_info "Detectado Debian/Ubuntu. Usando apt..."
            sudo apt-get update
            
            # Add repository for older/newer PHP if needed (ondrej/php)
            if ! grep -q "ondrej/php" /etc/apt/sources.list /etc/apt/sources.list.d/* 2>/dev/null; then
                 print_info "Agregando PPA ondrej/php..."
                 sudo apt-get install -y software-properties-common
                 sudo add-apt-repository -y ppa:ondrej/php
                 sudo apt-get update
            fi
            
            sudo apt-get install -y "php$target_ver" "php$target_ver-cli" "php$target_ver-common" "php$target_ver-curl" "php$target_ver-mbstring" "php$target_ver-mysql" "php$target_ver-xml" "php$target_ver-zip"
            
            if ! command -v composer >/dev/null; then
                print_info "Instalando Composer..."
                sudo apt-get install -y composer
            fi
            
        elif [ -f /etc/redhat-release ]; then
            # CentOS/Fedora/RHEL
            print_info "Detectado RHEL/Fedora. Usando dnf..."
            sudo dnf install -y "php" "php-cli" "php-common" "composer"
            print_warning "En Fedora/RHEL la selección de versión específica es más compleja (streams)."
        else
            print_error "Distro no soportada automáticamente. Instala PHP manualmnete."
        fi
    fi
    
    print_success "PHP $target_ver instalado."
    php -v
}

install_local_python() {
    print_header "🐍 PYTHON INSTALLER"
    local os=$(get_local_os)
    if [[ "$os" == "mac" ]]; then
        brew install python3
    elif [[ "$os" == "win" ]]; then
        cmd.exe /c "winget install Python.Python.3"
    elif [[ "$os" == "linux" ]]; then
        if [ -f /etc/debian_version ]; then
            sudo apt-get update
            sudo apt-get install -y python3 python3-pip python3-venv
        elif [ -f /etc/redhat-release ]; then
            sudo dnf install -y python3 python3-pip
        fi
    fi
}

local_installers_menu() {
    print_header "📥 INSTALADORES DE STACK"
    echo -e "${YELLOW} 1)${NC} Instalar Docker Engine"
    echo -e "${YELLOW} 2)${NC} Instalar Node/NVM"
    echo -e "${YELLOW} 3)${NC} Instalar PHP"
    echo -e "${YELLOW} 4)${NC} Instalar Python"
    echo -e "${RED} 0)${NC} Volver"
    read -r op
    case $op in
        1) install_docker_engine ;;
        2) install_local_node ;;
        3) install_local_php ;;
        4) install_local_python ;;
        0) return ;;
    esac
}
