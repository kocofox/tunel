#!/usr/bin/env bash

#===============================================================================
# LOCAL INSTALLERS MODULE
# Utils to install stacks on Mac/Win/Linux
#===============================================================================

install_docker_engine() {
    print_header "🐳 DOCKER INSTALLER"
    local os=$(get_local_os)
    local confirm=""
    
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
            print_info "En Mac recomendamos OrbStack (Más rápido) o Docker Desktop."
            echo -e "1) OrbStack (Ligero, Rápido) [Recomendado]"
            echo -e "2) Docker Desktop (Clásico)"
            read -r dk_opt
            if [[ "$dk_opt" == "1" ]]; then
                brew install --cask orbstack
                print_success "OrbStack instalado. Ábrelo para finalizar."
            else
                brew install --cask docker
                print_success "Docker Desktop instalado."
            fi
            ;;
        win)
            print_info "Instalando Docker Desktop via Winget..."
            cmd.exe /c "winget install Docker.DockerDesktop"
            print_success "Instalación completada. Reinicia tu terminal."
            ;;
        linux)
            print_info "Instalando Docker Engine (Script Oficial)..."
            curl -fsSL https://get.docker.com | sh
            if has_sudo; then
                sudo usermod -aG docker "$USER"
                print_warning "Debes cerrar sesión y volver a entrar para usar docker sin sudo."
            else
                print_warning "No tienes permisos sudo para agregar tu usuario al grupo docker."
            fi
            ;;
    esac
}

install_local_node() {
    local target_ver="$1" # e.g. "--lts" or "20"
    print_header "🟢 INSTALADOR DE NODE.JS (NVM)"
    local os=$(get_local_os)
    
    # 1. Install NVM if missing
    if [ ! -d "$HOME/.nvm" ]; then
        print_info "Instalando NVM..."
        curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.5/install.sh | bash
    fi
    
    # Load NVM for this session immediately
    export NVM_DIR="$HOME/.nvm"
    [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
    
    # ALWAYS ensure it's in the shell config (Zsh/Bash)
    # Oh My Zsh installation usually replaces .zshrc, so we must check this even if NVM is already installed.
    local rc_file=""
    [[ "$SHELL" == *"zsh"* ]] && rc_file="$HOME/.zshrc"
    [[ "$SHELL" == *"bash"* ]] && rc_file="$HOME/.bash_profile"
    
    if [[ -n "$rc_file" ]]; then
        if ! grep -q "NVM_DIR" "$rc_file"; then
             print_info "Agregando configuración de NVM a $rc_file..."
             {
                 echo ""
                 echo '# NVM Configuration'
                 echo 'export NVM_DIR="$HOME/.nvm"'
                 echo '[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"'
                 echo '[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"'
             } >> "$rc_file"
             print_success "Configuración inyectada en $rc_file"
        else
             print_info "Configuración de NVM ya detectada en $rc_file."
        fi
    fi
    
    # Check if NVM loaded
    if ! command -v nvm >/dev/null 2>&1; then
        print_error "No se pudo cargar NVM. Reinicia tu terminal e intenta de nuevo."
        return
    fi
    
    # 2. Select Version if not provided
    if [[ -z "$target_ver" ]]; then
        echo -e "${BOLD}¿Qué versión deseas instalar?${NC}"
        echo -e "${GREEN} 1)${NC} LTS (Recomendado - Estabilidad)"
        echo -e "${GREEN} 2)${NC} Latest (Última)"
        echo -e "${GREEN} 3)${NC} v20 (Iron)"
        echo -e "${GREEN} 4)${NC} v18 (Hydrogen)"
        read -r v
        case $v in
            1) target_ver="--lts" ;;
            2) target_ver="node" ;;
            3) target_ver="20" ;;
            4) target_ver="18" ;;
            *) target_ver="--lts" ;;
        esac
    fi
    
    print_info "Instalando Node.js ($target_ver)..."
    nvm install "$target_ver"
    nvm use "$target_ver"
    nvm alias default "$target_ver"
    
    print_info "Instalando globales (yarn, pnpm)..."
    npm install -g yarn pnpm
    print_success "Node.js instalado."
}

install_local_php() {
    local target_ver="$1"
    print_header "🐘 INSTALADOR DE PHP"
    local os=$(get_local_os)
    
    # Simplified interaction
    if [[ -z "$target_ver" ]]; then
        echo -e "Versiones: 1) 8.3 (Stable)  2) 8.2 (Standard)  3) 8.1"
        read -r v
        case $v in
            1) target_ver="8.3" ;;
            2) target_ver="8.2" ;;
            3) target_ver="8.1" ;;
            *) target_ver="8.2" ;;
        esac
    fi
    
    print_info "Instalando PHP $target_ver..."
    
    if [[ "$os" == "mac" ]]; then
        brew tap shivammathur/php
        brew install "shivammathur/php/php@$target_ver"
        brew link --overwrite --force "php@$target_ver"
        
        # Composer
        if ! command -v composer >/dev/null; then
             print_info "Instalando Composer..."
             brew install composer
        fi
    elif [[ "$os" == "linux" ]]; then
        # Debian/Ubuntu Logic mostly
        if ! has_sudo; then print_error "Se requiere sudo en Linux."; return; fi
        
        # Ensure add-apt-repository
        if ! command -v add-apt-repository >/dev/null; then
             run_priv apt-get install -y software-properties-common
        fi
        
        if ! grep -q "ondrej/php" /etc/apt/sources.list /etc/apt/sources.list.d/* 2>/dev/null; then
             run_priv add-apt-repository -y ppa:ondrej/php
             run_priv apt-get update
        fi
        run_priv apt-get install -y "php$target_ver" "php$target_ver-cli" "php$target_ver-mysql" "php$target_ver-curl" "php$target_ver-xml" "php$target_ver-mbstring" composer
    fi
    
    print_success "PHP $target_ver instalado."
}

install_local_python() {
    print_header "🐍 PYTHON INSTALLER"
    local os=$(get_local_os)
    if [[ "$os" == "mac" ]]; then
        brew install python3
    elif [[ "$os" == "linux" ]]; then
        if has_sudo; then
             run_priv apt-get install -y python3 python3-pip python3-venv
        fi
    fi
    print_success "Python3 instalado."
}

install_native_db() {
    print_header "🗄️ BASES DE DATOS NATIVAS (Local)"
    local os=$(get_local_os)
    
    echo -e "Selecciona Motor:"
    echo -e "1) MariaDB (MySQL compatible)"
    echo -e "2) PostgreSQL"
    read -r db_op
    
    local pkg=""
    local srv=""
    
    case $db_op in
        1) pkg="mariadb"; srv="mariadb" ;;
        2) pkg="postgresql@14"; srv="postgresql@14" ;; # Pin to 14 or generally postgresql
        *) return ;;
    esac
    
    if [[ "$os" == "mac" ]]; then
        brew install "$pkg"
        print_info "Iniciando servicio..."
        brew services start "$pkg"
        print_success "$pkg instalado y corriendo."
    elif [[ "$os" == "linux" ]]; then
        if ! has_sudo; then print_error "Requiere sudo."; return; fi
        run_priv apt-get install -y "$pkg"
        run_priv systemctl enable --now "$srv"
    fi
}


install_ide_tools() {
    print_header "💻 IDE & HERRAMIENTAS"
    local os=$(get_local_os)
    
    if [[ "$os" != "mac" ]]; then
        print_warning "La instalación automática de IDEs está optimizada para Mac (Brew) por ahora."
        return
    fi
    
    echo -e "Selecciona tu Editor Principal:"
    echo -e "1) VS Code (Estándar)"
    echo -e "2) Cursor (AI First)"
    echo -e "3) Ambos"
    echo -e "0) Saltar"
    read -r ide_op
    
    case $ide_op in
        1|3) brew install --cask visual-studio-code ;;
        2|3) brew install --cask cursor ;;
    esac
    
    if [[ "$ide_op" == "1" || "$ide_op" == "3" ]]; then
        # VS Code Extensions
        if command -v code >/dev/null; then
            echo -e "\n¿Instalar Pack de Extensiones Recomendadas? (ESLint, Prettier, Docker, SSH, PHP)"
            echo -e "(s/n)"
            read -r ext_op
            if [[ "$ext_op" =~ ^[Ss]$ ]]; then
                print_info "Instalando extensiones..."
                code --install-extension dbaeumer.vscode-eslint
                code --install-extension esbenp.prettier-vscode
                code --install-extension ms-azuretools.vscode-docker
                code --install-extension ms-vscode-remote.remote-ssh
                code --install-extension bmewburn.vscode-intelephense-client
                print_success "Extensiones instaladas."
            fi
        fi
    fi
}

local_installers_menu() {
    print_header "📥 INSTALADORES DE STACK"
    echo -e "${YELLOW} 1)${NC} Instalar Docker / OrbStack"
    echo -e "${YELLOW} 2)${NC} Instalar Node/NVM"
    echo -e "${YELLOW} 3)${NC} Instalar PHP"
    echo -e "${YELLOW} 4)${NC} Instalar Python"
    echo -e "${YELLOW} 5)${NC} Instalar Base de Datos Nativa (MySQL/PG)"
    echo -e "${YELLOW} 6)${NC} Instalar IDEs (VS Code/Cursor)"
    echo -e "${RED} 0)${NC} Volver"
    read -r op
    case $op in
        1) install_docker_engine ;;
        2) install_local_node ;;
        3) install_local_php ;;
        4) install_local_python ;;
        5) install_native_db ;;
        6) install_ide_tools ;;
        0) return ;;
    esac
}
