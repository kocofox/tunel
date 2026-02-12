#!/usr/bin/env bash

#===============================================================================
# LOCAL STUDIO MODULE
# Dockerizer, Service Grid, Domain Manager, Bootstrapper
#===============================================================================

#-------------------------------------------------------------------------------
# ENVIRONMENT ARCHITECT (WIZARD)
#-------------------------------------------------------------------------------

environment_architect() {
    print_header "🏗️  ARQUITECTO DE ENTORNO LOCAL"
    echo -e "${BOLD}Este asistente configurará tu computadora automáticamente según tu perfil.${NC}"
    echo -e "Detectando sistema operativo... $(get_local_os)\n"
    

    
    # --- MACOS PRE-CHECK ---
    if [[ "$(get_local_os)" == "mac" ]] && ! xcode-select -p >/dev/null 2>&1; then
        print_header "🍎 REQUISITO MAC DETECTADO"
        print_warning "Para desarrollar en Mac, necesitas las 'Command Line Tools' (Git, Make, etc)."
        echo -e "¿Deseas instalarlas ahora? (Abre un popup de Apple) (s/n)"
        read -r install_xcode
        if [[ "$install_xcode" =~ ^[Ss]$ ]]; then
            xcode-select --install
            print_info "Completa la instalación y presiona ENTER."
            read -r
        else
            return
        fi
    fi

    # --- LINUX PRE-CHECK ---
    if [[ "$(get_local_os)" == "linux" ]]; then
        print_header "🐧 REQUISITOS LINUX (ESENCIALES)"
        if command -v apt-get >/dev/null; then
            echo -e "¿Instalar 'build-essential', 'curl' y 'git'? (s/n)"
            read -r inst_linux
            if [[ "$inst_linux" =~ ^[Ss]$ ]]; then
                sudo apt-get update && sudo apt-get install -y build-essential curl git
            fi
        fi
        # Add dnf/yum support if needed here
    fi

    # --- WINDOWS PRE-CHECK ---
    if [[ "$(get_local_os)" == "win" ]]; then
        print_header "🪟 REQUISITOS WINDOWS"
        if ! command -v winget >/dev/null; then
            print_error "No se detectó 'winget'. Actualiza tu Windows (App Installer) para continuar."
            return
        else
            print_success "Winget detectado."
        fi
    fi

    # --- PACKAGE MANAGER CHECK ---
    # Mac/Linux -> Job for Homebrew (Linuxbrew)
    if [[ "$(get_local_os)" == "mac" || "$(get_local_os)" == "linux" ]]; then
        if ! command -v brew >/dev/null 2>&1; then
             print_header "🍺 REQUISITO: HOMEBREW"
             print_info "Homebrew es el estándar para instalar herramientas (incluso en Linux)."
             echo -e "¿Instalar Homebrew ahora? (s/n)"
             read -r install_brew
             if [[ "$install_brew" =~ ^[Ss]$ ]]; then
                 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
                 # Env Config...
                 local shell_rc="$HOME/.bashrc"
                 [[ "$SHELL" == *"zsh"* ]] && shell_rc="$HOME/.zshrc"
                 
                 echo "Configurando PATH en $shell_rc..."
                 if [[ "$(get_local_os)" == "mac" ]]; then
                     echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$shell_rc"
                     eval "$(/opt/homebrew/bin/brew shellenv)"
                 else
                     echo 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"' >> "$shell_rc"
                     eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
                 fi
             fi
        fi
    fi
    
    # --- TERMINAL UPGRADE ---
    print_header "🖥️  MEJORA TU TERMINAL"
    local os=$(get_local_os)
    
    if [[ "$os" == "mac" && ! -d "/Applications/iTerm.app" ]]; then
        echo -e "Recomendación: ${BOLD}iTerm2${NC}. ¿Instalar? (s/n)"
        read -r ch
        [[ "$ch" =~ ^[Ss]$ ]] && brew install --cask iterm2
    elif [[ "$os" == "win" ]]; then
        print_info "Recomendación: Windows Terminal."
        echo -e "¿Instalar Windows Terminal via Winget? (s/n)"
        read -r ch
        [[ "$ch" =~ ^[Ss]$ ]] && cmd.exe /c "winget install Microsoft.WindowsTerminal"
    fi
    
    # --- OH MY ZSH (Mac/Linux Only usually) ---
    if [[ "$os" != "win" ]]; then
        if [[ "$SHELL" == *"zsh"* && ! -d "$HOME/.oh-my-zsh" ]]; then
            print_header "🎨 OH MY ZSH"
            echo -e "¿Instalar Oh My Zsh? (s/n)"
            read -r omz
            [[ "$omz" =~ ^[Ss]$ ]] && sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
        fi
    fi

    # --- GIT IDENTITY ---
    if ! git config --global user.name >/dev/null; then
        print_header "👤 IDENTIDAD GIT (Commits)"
        echo "Nombre para tus commits (ej: Juan Perez):"
        read -r git_name
        echo "Email para tus commits (ej: juan@email.com):"
        read -r git_email
        git config --global user.name "$git_name"
        git config --global user.email "$git_email"
        print_success "Git configurado: $git_name <$git_email>"
    fi
    
    # --- SSH KEYS (Local -> GitHub) ---
    # --- SSH KEYS (Local -> GitHub) ---
    # --- SSH KEYS (Local -> GitHub) ---
    print_header "🔑 LLAVES GIT LOCALES"
    # Call shared function from remote_dev.sh
    # Assuming remote_dev.sh is sourced in manager.sh BEFORE local_studio.sh
    # (It is: utils -> tunnels -> remote_sys -> remote_web -> remote_dev -> config ...)
    
    # We pass the default local key path. The function handles checking rsa/ed25519 variations.
    ensure_git_ssh_access "$HOME/.ssh/id_ed25519" "local-setup"
    
    # ... (Header and Pre-checks same) ...
    
    # --- PHASE 2: STACK SELECTION ---
    echo -e "${BOLD}PASO 2: SELECCIÓN DE STACK (LENGUAJES)${NC}"
    echo -e "¿Qué tecnologías vas a instalar hoy?"
    echo -e "${GREEN} 1)${NC} Node.js (con NVM)"
    echo -e "${GREEN} 2)${NC} PHP (con Composer)"
    echo -e "${GREEN} 3)${NC} Python"
    echo -e "${GREEN} 4)${NC} Todo lo anterior"
    echo -e "${YELLOW} 0)${NC} Saltar"
    read -r stack_ch
    
    case $stack_ch in
        1) install_local_node ;;
        2) install_local_php ;;
        3) install_local_python ;;
        4) 
           install_local_node "--lts"
           install_local_php "8.2"
           install_local_python
           ;;
    esac
    
    # --- PHASE 3: INFRASTRUCTURE ---
    echo -e "\n${BOLD}PASO 3: INFRAESTRUCTURA DE DATOS${NC}"
    echo -e "¿Cómo prefieres manejar tus Bases de Datos?"
    echo -e "${GREEN} 1)${NC} 🐳 Docker / OrbStack (Contenedores) [Recomendado]"
    echo -e "${GREEN} 2)${NC} 🗄️  Nativo (Instalar MySQL/Postgres en Mac)"
    echo -e "${YELLOW} 0)${NC} Saltar"
    read -r infra_ch
    
    case $infra_ch in
        1) install_docker_engine ;;
        2) install_native_db ;;
    esac
    
    # --- PHASE 4: THE COCKPIT (IDE) ---
    echo -e "\n${BOLD}PASO 4: HERRAMIENTAS DE DESARROLLO${NC}"
    echo -e "¿Configuramos tu editor de código?"
    echo -e "${GREEN} 1)${NC} Sí, instalar VS Code / Cursor + Extensiones"
    echo -e "${YELLOW} 0)${NC} No, ya tengo todo"
    read -r ide_ch
    
    if [[ "$ide_ch" == "1" ]]; then
        install_ide_tools
    fi
    
    print_separator
    print_success "¡Entorno configurado exitosamente!"
    print_info "Ahora puedes usar 'Local Audit' para verificar todo."
    echo -e "Presiona ENTER para continuar..."
    read -r
}


the_dockerizer() {
    print_header "🐳 DOCKERIZADOR (THE DOCKERIZER)"
    
    # Pre-check Docker
    if ! command -v docker >/dev/null; then
        print_error "Docker no encontrado."
        install_docker_engine
        return
    fi
    
    echo -e "${BOLD}Convierte tu carpeta actual en un entorno Docker.${NC}"
    echo -e "Directorio: $(pwd)\n"
    
    echo -e "Elige el Stack:"
    echo -e "${GREEN} 1)${NC} Laravel / PHP (Nginx + MySQL + Redis)"
    echo -e "${GREEN} 2)${NC} Node.js / Express / Next"
    echo -e "${GREEN} 3)${NC} Python / Flask / Django"
    echo -e "${GREEN} 4)${NC} Solo Base de Datos (MySQL/Postgres/Redis)"
    echo -e "${RED} 0)${NC} Cancelar"
    read -r stack
    
    case $stack in
        1) dockerize_laravel ;;
        2) dockerize_node ;;
        3) dockerize_python ;;
        4) dockerize_db_only ;;
        0) return ;;
    esac
}

dockerize_laravel() {
    print_info "Generando configuración para Laravel..."
# ... (keeping code logic same) ...
    print_success "Archivos generados: Dockerfile, docker-compose.yml, nginx.conf"
    echo -e "Ejecuta: ${WHITE}docker-compose up -d${NC}"
}
# ...
local_service_grid() {
    print_header "🎛️ GRID DE SERVICIOS LOCALES"
    local os=$(get_local_os)
# ...
}
# ...
local_domain_manager() {
    print_header "🌐 GESTOR DE DOMINIOS LOCALES (/etc/hosts)"
# ...
}


dockerize_laravel() {
    print_info "Generando configuración para Laravel..."
    
    # Dockerfile
    cat > Dockerfile <<EOF
FROM php:8.2-fpm-alpine
WORKDIR /var/www/html
RUN docker-php-ext-install pdo pdo_mysql
# Add user specific commands here
EOF

    # Docker Compose
    cat > docker-compose.yml <<EOF
version: '3.8'
services:
  app:
    build: .
    volumes:
      - .:/var/www/html
  nginx:
    image: nginx:alpine
    ports:
      - "8000:80"
    volumes:
      - .:/var/www/html
      - ./nginx.conf:/etc/nginx/conf.d/default.conf
    depends_on:
      - app
  mysql:
    image: mysql:8.0
    environment:
      MYSQL_ROOT_PASSWORD: root
      MYSQL_DATABASE: laravel
    ports:
      - "3306:3306"
  redis:
    image: redis:alpine
EOF

    # Nginx Conf stub
    cat > nginx.conf <<EOF
server {
    listen 80;
    root /var/www/html/public;
    index index.php index.html;
    location / { try_files \$uri \$uri/ /index.php?\$query_string; }
    location ~ \.php$ {
        fastcgi_pass app:9000;
        fastcgi_index index.php;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
    }
}
EOF
    print_success "Archivos generados: Dockerfile, docker-compose.yml, nginx.conf"
    echo -e "Ejecuta: ${WHITE}docker-compose up -d${NC}"
}

dockerize_node() {
    print_info "Generando configuración para Node..."
    cat > Dockerfile <<EOF
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm install
COPY . .
EXPOSE 3000
CMD ["npm", "run", "dev"]
EOF

    cat > docker-compose.yml <<EOF
version: '3'
services:
  app:
    build: .
    ports:
      - "3000:3000"
    volumes:
      - .:/app
      - /app/node_modules
EOF
    print_success "Archivos generados para Node."
}

dockerize_python() {
    print_info "Generando configuración para Python..."
    # Simplified
    cat > Dockerfile <<EOF
FROM python:3.9-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY . .
CMD ["python", "app.py"]
EOF
    cat > docker-compose.yml <<EOF
version: '3'
services:
  web:
    build: .
    ports:
      - "5000:5000"
    volumes:
      - .:/app
EOF
    print_success "Archivos generados para Python."
}

dockerize_db_only() {
    print_info "Generando stack de Bases de Datos..."
    cat > docker-compose.yml <<EOF
version: '3'
services:
  mysql:
    image: mysql:8.0
    environment:
      MYSQL_ROOT_PASSWORD: root
      MYSQL_DATABASE: local_db
    ports:
      - "3306:3306"
  postgres:
    image: postgres:15
    environment:
      POSTGRES_PASSWORD: root
    ports:
      - "5432:5432"
  redis:
    image: redis:alpine
    ports:
      - "6379:6379"
EOF
    print_success "docker-compose.yml generado con MySQL, Postgres y Redis."
}

#-------------------------------------------------------------------------------
# SERVICE GRID
#-------------------------------------------------------------------------------

local_service_grid() {
    print_header "🎛️ GRID DE SERVICIOS LOCALES"
    local os=$(get_local_os)
    
    if [[ "$os" == "mac" ]]; then
        # ... Mac Logic (Existing) ...
        if ! command -v brew >/dev/null; then
            print_error "Se requiere Homebrew para gestionar servicios en Mac."
            return
        fi
        echo -e "${BOLD}Servicios Homebrew:${NC}"
        brew services list
        # ... Reusing interface ...
        local cmd_prefix="brew services"
    elif [[ "$os" == "linux" ]]; then
        if ! command -v systemctl >/dev/null; then
             print_error "Systemd (systemctl) no encontrado."
             return
        fi
        echo -e "${BOLD}Servicios Systemd (Principales):${NC}"
        systemctl list-units --type=service --state=running | grep -E "nginx|apache|mysql|mariadb|php|docker|redis|postgresql"
        local cmd_prefix="sudo systemctl"
    else
        print_warning "El Service Grid actualmente soporta macOS y Linux (systemd)."
        return
    fi
    
    echo -e "\n${YELLOW}Acciones:${NC}"
    echo "1) Iniciar servicio..."
    echo "2) Detener servicio..."
    echo "3) Reiniciar servicio/todos"
    echo "0) Volver"
    read -r op
    
    case $op in
        1) 
            echo "Nombre del servicio (ej: mysql):"
            read -r svc
            if [[ "$os" == "mac" ]]; then $cmd_prefix start "$svc"; else $cmd_prefix start "$svc"; fi
            ;;
        2)
            echo "Nombre del servicio:"
            read -r svc
            if [[ "$os" == "mac" ]]; then $cmd_prefix stop "$svc"; else $cmd_prefix stop "$svc"; fi
            ;;
        3)
            if [[ "$os" == "mac" ]]; then
                brew services restart --all
            else
                echo "Nombre del servicio a reiniciar:"
                read -r svc
                $cmd_prefix restart "$svc"
            fi
            ;;
    esac
}

#-------------------------------------------------------------------------------
# DOMAIN MANAGER
#-------------------------------------------------------------------------------

local_domain_manager() {
    print_header "🌐 GESTOR DE DOMINIOS LOCALES (/etc/hosts)"
    
    if [[ ! -w /etc/hosts ]]; then
        print_warning "Se requieren permisos de root para editar hosts."
        echo "Por favor ejecuta sudo ./manager.sh o ingresa contraseña cuando se pida."
    fi
    
    echo -e "hosts actuales apuntando a 127.0.0.1:"
    grep "127.0.0.1" /etc/hosts
    
    echo -e "\nAcciones:"
    echo "1) Agregar dominio (app.test -> 127.0.0.1)"
    echo "2) Eliminar dominio"
    echo "0) Volver"
    read -r op
    
    case $op in
        1)
            echo "Dominio a mapear (ej: mi-api.test):"
            read -r dom
            # Check if exists
            if grep -q "$dom" /etc/hosts; then
                print_error "El dominio ya existe."
            else
                if can_write_hosts="/etc/hosts"; [[ -w "/etc/hosts" ]] || has_sudo; then
                    echo "127.0.0.1 $dom" | run_priv tee -a /etc/hosts >/dev/null
                    print_success "$dom mapeado a 127.0.0.1"
                    # Flush DNS on mac
                    [[ "$(get_local_os)" == "mac" ]] && run_priv killall -HUP mDNSResponder
                else
                    print_warning "Sin permisos para editar /etc/hosts."
                    print_info "Agrega esta línea manualmente:"
                    echo -e "${BOLD}127.0.0.1 $dom${NC}"
                fi
            fi
            ;;
        2)
            echo "Dominio a eliminar:"
            read -r dom
            # Remove line containing domain (careful!)
            if can_write_hosts="/etc/hosts"; [[ -w "/etc/hosts" ]] || has_sudo; then
                run_priv sed -i.bak "/$dom/d" /etc/hosts
                print_success "$dom eliminado"
            else
                 print_warning "Sin permisos para editar /etc/hosts."
                 print_info "Borra manualmente la línea que contenga: $dom"
            fi
            ;;
    esac
}

#-------------------------------------------------------------------------------
# UTILITIES: SUPERPOWERS
#-------------------------------------------------------------------------------

local_port_exterminator() {
    print_header "🔫 EXTERMINADOR DE PUERTOS"
    echo -e "Esta herramienta encuentra y elimina procesos que bloquean un puerto.\n"
    
    echo -e -n "${YELLOW}Ingresa el puerto a liberar (ej: 3000, 8080): ${NC}"
    read -r port
    
    if [[ -z "$port" ]]; then
        print_error "Debes ingresar un puerto."
        return
    fi
    
    print_info "Buscando procesos en el puerto $port..."
    
    local pid=""
    local process_name=""
    local os=$(get_local_os)
    
    if [[ "$os" == "win" ]]; then
        # Windows logic (netstat + taskkill)
        # Note: Parsing netstat in git bash is tricky, simplifying for now
        local win_pid=$(netstat -ano | grep ":$port" | awk '{print $5}' | head -n 1)
        if [[ -n "$win_pid" && "$win_pid" != "0" ]]; then
            pid="$win_pid"
            process_name="Windows Process"
        fi
    else
        # Mac / Linux (lsof)
        if command -v lsof >/dev/null; then
            pid=$(lsof -t -i:$port)
            if [[ -n "$pid" ]]; then
                process_name=$(ps -p $pid -o comm= 2>/dev/null)
            fi
        else
            print_error "Comando 'lsof' no encontrado. Instálalo para usar esta función."
            return
        fi
    fi
    
    if [[ -z "$pid" ]]; then
        print_success "El puerto $port está libre."
        return
    fi
    
    echo -e "\n${RED}⚠️  PROCESO ENCONTRADO:${NC}"
    echo -e "  PID:     ${BOLD}$pid${NC}"
    echo -e "  Nombre:  ${BOLD}$process_name${NC}"
    echo -e "  Puerto:  $port"
    
    echo -e "\n¿Deseas MATAR este proceso? (s/n): "
    read -r kill_confirm
    
    if [[ "$kill_confirm" =~ ^[Ss]$ ]]; then
        if [[ "$os" == "win" ]]; then
            taskkill //PID "$pid" //F
        else
            kill -9 "$pid"
        fi
        print_success "Proceso eliminado. Puerto $port liberado."
    else
        print_warning "Operación cancelada."
    fi
}

local_log_watcher() {
    print_header "🕵️ VISOR DE LOGS (OJO DE HALCÓN)"
    
    local logs=()
    local labels=()
    
    # 1. Laravel Logs
    if [[ -f "storage/logs/laravel.log" ]]; then
        logs+=("storage/logs/laravel.log")
        labels+=("Laravel Project Log")
    fi
    
    # 2. NPM Debug
    if [[ -f "npm-debug.log" ]]; then
        logs+=("npm-debug.log")
        labels+=("NPM Debug Log")
    fi
    
    # 3. System Nginx/Apache (Common paths)
    if [[ -f "/var/log/nginx/error.log" ]]; then
        logs+=("/var/log/nginx/error.log")
        labels+=("System Nginx Error")
    fi
    
    if [[ -f "/var/log/apache2/error.log" ]]; then
        logs+=("/var/log/apache2/error.log")
        labels+=("System Apache Error")
    fi
    
    # 4. Custom
    logs+=("CUSTOM")
    labels+=("Ingresar ruta manual")
    
    echo -e "${BOLD}Logs detectados:${NC}"
    local i=1
    for label in "${labels[@]}"; do
        echo -e "${GREEN} $i)${NC} $label"
        ((i++))
    done
    echo -e "${RED} 0)${NC} Volver"
    
    echo -e -n "\n${YELLOW}Selecciona un log para ver (tail -f): ${NC}"
    read -r ch
    
    if [[ "$ch" == "0" ]]; then return; fi
    
    if [[ "$ch" =~ ^[0-9]+$ ]] && [ "$ch" -le "${#logs[@]}" ]; then
        local target_log="${logs[$((ch-1))]}"
        
        if [[ "$target_log" == "CUSTOM" ]]; then
            echo -e "Ingresa la ruta del archivo:"
            read -r target_log
        fi
        
        if [[ -f "$target_log" ]]; then
            print_header "Viendo: $target_log (Ctrl+C para salir)"
            tail -f "$target_log"
        else
            print_error "Archivo no encontrado: $target_log"
        fi
    else
        print_error "Opción inválida"
    fi
}

#-------------------------------------------------------------------------------
# LOCAL LAUNCHPAD (NATIVE & DOCKER)
#-------------------------------------------------------------------------------

launch_native_server() {
    print_header "⚡ MODO NATIVO (Auto-Detect)"
    print_info "Detectando tipo de proyecto en: $(pwd)"
    
    local cmd=""
    local frame=""
    
    if [[ -f "artisan" ]]; then
        frame="Laravel"
        cmd="php artisan serve"
    elif [[ -f "manage.py" ]]; then
        frame="Django"
        cmd="python3 manage.py runserver"
    elif [[ -f "package.json" ]]; then
        # Check scripts
        if grep -q "\"dev\":" "package.json"; then
            frame="Node.js (NPM)"
            cmd="npm run dev"
        elif grep -q "\"start\":" "package.json"; then
            frame="Node.js (NPM)"
            cmd="npm start"
        else
            print_warning "package.json detectado pero sin scripts 'dev' o 'start' conocidos."
        fi
    elif [[ -f "index.html" ]]; then
        frame="Static HTML"
        cmd="python3 -m http.server"
    fi
    
    if [[ -n "$cmd" ]]; then
        print_success "Proyecto detectado: $frame"
        print_info "Ejecutando: $cmd"
        print_separator
        eval "$cmd"
    else
        echo -e "\n${RED}✖ No se detectó un proyecto local activo aquí.${NC}"
        echo -e "Directorio: $(pwd)\n"
        echo -e "¿Qué deseas hacer?"
        echo -e "${GREEN} 1)${NC} Clonar un Repositorio (Git Clone)"
        echo -e "${GREEN} 2)${NC} Crear Nuevo Proyecto (Bootstrapper)"
        echo -e "${YELLOW} 0)${NC} Volver"
        
        read -r fallback
        case $fallback in
            1) 
               # Call Clone Logic via recursive menu or direct code
               # To reuse, we can just call the menu again, or jump to Option 3 logic.
               # Paradoxically, passing "3" to the menu function input is tricky without refactor.
               # Let's just recursively call the main menu so user can select 3.
               # BETTER: Just call the clone logic block? No, it's inside a case.
               # SIMPLEST: Call local_deploy_menu and tell user to select 3? No, bad UX.
               # Let's extract clone logic or just tell user to use Option 3?
               # User expects MAGIC.
               
               echo "URL del Repositorio:"
               read -r repo
               local default_name=$(basename "$repo" .git)
               echo "Ruta destino / Nombre carpeta (Enter para '$default_name'):"
               read -r target_dir
               [[ -z "$target_dir" ]] && target_dir="$default_name"
               
               if git clone "$repo" "$target_dir"; then
                   print_success "Clonado exitoso en: $target_dir"
                   print_info "Entrando a la carpeta..."
                   cd "$target_dir" || return
                   local_deploy_menu
               else
                   print_error "Fallo al clonar."
               fi
               ;;
            2) bootstrap_project ;;
            *) return ;;
        esac
    fi
}

local_deploy_menu() {
    print_header "🚀 DESPLIEGUE LOCAL (LAUNCHPAD)"
    print_info "Directorio actual: $(pwd)"
    echo -e "Elige cómo quieres correr tu proyecto actual:\n"
    
    echo -e "${GREEN} 1)${NC} 🐳 MODO DOCKER (Contenedores)"
    echo -e "      Genera Dockerfile/Compose y levanta todo aislado."
    echo -e "${GREEN} 2)${NC} ⚡ MODO NATIVO (Directo)"
    echo -e "      Usa tus herramientas locales (php artisan, npm run dev...)"
    echo -e "${GREEN} 3)${NC} 📦 CLONAR (Descargar desde Git)"
    echo -e "      Baja un repo nuevo y prepáralo."
    echo -e "${YELLOW} 4)${NC} 🛠️  SETUP (Laravel: .env, key, migrate, link)"
    echo -e "${RED} 0)${NC} Volver"
    
    echo -e -n "\nOpción: "
    read -r op
    
    case $op in
        1) local_dockerizer ;;
        2) launch_native_server ;;
        3) 
           echo "URL del Repositorio:"
           read -r repo
           local default_name=$(basename "$repo" .git)
           
           echo "Busca en el directorio actual o ingresa una ruta absoluta."
           echo -e "¿Dónde quieres clonar este repositorio?"
           echo -e "${GREEN} 1)${NC} En la carpeta actual ($(pwd)/$default_name)"
           echo -e "${GREEN} 2)${NC} Navegar y seleccionar carpeta (Visual)"
           echo -e "${GREEN} 3)${NC} Ingresar ruta manualmente"
           
           read -r dir_op
           
           target_dir=""
           
           case $dir_op in
               1) target_dir="$default_name" ;;
               2) 
                   local start_node="$HOME/Sites"
                   if [[ ! -d "$start_node" ]]; then start_node="$HOME"; fi
                   if directory_browser "$start_node"; then
                        print_info "Carpeta base: $BROWSER_RESULT"
                        echo "Nombre final de la carpeta (Enter para '$default_name'):"
                        read -r subname
                        [[ -z "$subname" ]] && subname="$default_name"
                        target_dir="$BROWSER_RESULT/$subname"
                   else
                        return # Cancelled
                   fi
                   ;;
               3)
                   echo "Ingresa la ruta absoluta o relativa:"
                   read -r manual_path
                   target_dir="$manual_path"
                   ;;
               *) target_dir="$default_name" ;;
           esac
           
           # --- SMART CLONE / UPDATE LOGIC ---
           local clone_success=false
           local is_update=false
           
           if [[ -d "$target_dir" ]]; then
               # Directory exists. Check if it's a git repo.
               if [[ -d "$target_dir/.git" ]]; then
                   echo -e "\n${YELLOW}⚠️  El directorio '$target_dir' ya existe y es un repositorio Git.${NC}"
                   
                   # Branch selection for existing repo
                   git_branch_selector "$target_dir"
                   local selected_branch="$SELECTED_BRANCH"
                                      echo -e "\n¿Deseas actualizar (${BOLD}git pull${NC}) en branch ${CYAN}$selected_branch${NC}? (s/n)"
                    read -r update_op
                    
                    if [[ "$update_op" =~ ^[Ss]$ ]]; then
                        print_info "Actualizando repositorio..."
                        cd "$target_dir" || return
                        echo -e "\n${CYAN}Actualizando código...${NC}"
                        
                        # Capture full git pull output
                        local pull_output=$(git pull origin "$selected_branch" 2>&1)
                        local pull_status=$?
                        
                        if [[ $pull_status -eq 0 ]]; then
                            echo "$pull_output" | grep -E 'file changed|Fast-forward|Already up to date|Updating' || echo "$pull_output"
                            print_success "✓ Repositorio actualizado"
                            clone_success=true
                            is_update=true
                        else
                            # Git pull failed - show error and options
                            print_error "✖ Git Pull falló"
                            
                            print_separator
                            print_header "🔍 ERROR DETECTADO"
                            echo -e "${DIM}$pull_output${NC}\n"
                            
                            # Analyze error type
                            local error_type=""
                            if echo "$pull_output" | grep -qE "would be overwritten|would be deleted"; then
                                error_type="conflicts"
                            elif echo "$pull_output" | grep -qE "Your local changes"; then
                                error_type="uncommitted"
                            elif echo "$pull_output" | grep -qE "Permission denied|Could not read"; then
                                error_type="permission"
                            elif echo "$pull_output" | grep -qE "Could not resolve host|Connection"; then
                                error_type="connection"
                            else
                                error_type="unknown"
                            fi
                            
                            print_separator
                            print_header "🛠️  OPCIONES DE RECUPERACIÓN"
                            
                            case $error_type in
                                conflicts|uncommitted)
                                    echo -e "${BOLD}Tienes cambios locales que bloquean el pull.${NC}\n"
                                    echo -e "${GREEN} 1)${NC} 🗑️  Descartar cambios locales ${DIM}(git reset --hard)${NC}"
                                    echo -e "${GREEN} 2)${NC} 📦 Guardar cambios temporalmente ${DIM}(git stash)${NC}"
                                    echo -e "${GREEN} 3)${NC} 📝 Ver status de Git"
                                    echo -e "${YELLOW} 0)${NC} ❌ Cancelar\n"
                                    ;;
                                permission)
                                    echo -e "${BOLD}Problema de permisos.${NC}\n"
                                    echo -e "${GREEN} 1)${NC} 🔧 Reparar permisos del directorio"
                                    echo -e "${GREEN} 2)${NC} 📝 Ver detalles del error"
                                    echo -e "${YELLOW} 0)${NC} ❌ Cancelar\n"
                                    ;;
                                connection)
                                    echo -e "${BOLD}Problema de conexión a GitHub/GitLab.${NC}\n"
                                    echo -e "${GREEN} 1)${NC} 🔄 Reintentar pull"
                                    echo -e "${GREEN} 2)${NC} 🔑 Configurar llaves SSH (Opción 22)"
                                    echo -e "${YELLOW} 0)${NC} ❌ Cancelar\n"
                                    ;;
                                *)
                                    echo -e "${GREEN} 1)${NC} 🔄 Reintentar pull"
                                    echo -e "${GREEN} 2)${NC} 📝 Ver git status"
                                    echo -e "${YELLOW} 0)${NC} ❌ Cancelar\n"
                                    ;;
                            esac
                            
                            echo -n "Opción: "
                            read -r recovery_opt
                            
                            case $error_type in
                                conflicts|uncommitted)
                                    case $recovery_opt in
                                        1)
                                            print_info "Descartando cambios locales..."
                                            git reset --hard "origin/$selected_branch"
                                            print_info "Reintentando pull..."
                                            if git pull origin "$selected_branch" 2>&1; then
                                                print_success "✓ Pull exitoso tras reset"
                                                clone_success=true
                                                is_update=true
                                            else
                                                print_error "Pull falló nuevamente"
                                            fi
                                            ;;
                                        2)
                                            print_info "Guardando cambios en stash..."
                                            git stash
                                            print_info "Reintentando pull..."
                                            if git pull origin "$selected_branch" 2>&1; then
                                                print_success "✓ Pull exitoso. Cambios guardados en stash."
                                                echo -e "${DIM}Recupera con: git stash pop${NC}"
                                                clone_success=true
                                                is_update=true
                                            else
                                                print_error "Pull falló nuevamente"
                                            fi
                                            ;;
                                        3)
                                            git status
                                            echo -e "\nPresiona Enter para continuar..."
                                            read -r
                                            ;;
                                        0|*)
                                            print_warning "Operación cancelada"
                                            return
                                            ;;
                                    esac
                                    ;;
                                permission)
                                    case $recovery_opt in
                                        1)
                                            print_info "Reparando permisos..."
                                            sudo chown -R "$(whoami)" "$target_dir"
                                            print_info "Reintentando..."
                                            git pull origin "$selected_branch" 2>&1 && print_success "✓ Pull exitoso" && clone_success=true && is_update=true
                                            ;;
                                        2)
                                            echo "$pull_output"
                                            echo -e "\nPresiona Enter para continuar..."
                                            read -r
                                            ;;
                                        0|*)
                                            return
                                            ;;
                                    esac
                                    ;;
                                connection)
                                    case $recovery_opt in
                                        1)
                                            print_info "Reintentando..."
                                            sleep 2
                                            git pull origin "$selected_branch" 2>&1 && print_success "✓ Pull exitoso" && clone_success=true && is_update=true
                                            ;;
                                        2)
                                            print_info "Ejecuta: ${CYAN}./manager.sh${NC} → Opción 22"
                                            return
                                            ;;
                                        0|*)
                                            return
                                            ;;
                                    esac
                                    ;;
                                *)
                                    case $recovery_opt in
                                        1)
                                            git pull origin "$selected_branch" 2>&1 && print_success "✓ Pull exitoso" && clone_success=true && is_update=true
                                            ;;
                                        2)
                                            git status
                                            echo -e "\nPresiona Enter para continuar..."
                                            read -r
                                            ;;
                                        0|*)
                                            return
                                            ;;
                                    esac
                                    ;;
                            esac
                        fi
                   else
                        print_warning "Operación cancelada."
                        return
                   fi
               else
                   print_error "El directorio '$target_dir' ya existe y NO es un repositorio Git."
                   print_info "Por favor elige otro nombre o borra la carpeta."
                   return
               fi
            else
                # Directory does not exist. Clone with progress.
                if git_clone_with_progress "$repo" "$target_dir"; then
                    cd "$target_dir" || return
                    clone_success=true
                    
                    # Branch selection for new clone
                    echo ""
                    git_branch_selector "$target_dir"
                else
                    print_error "Fallo al clonar."
                fi
            fi
           
           if [[ "$clone_success" == "true" ]]; then
               print_info "Entrando a la carpeta..."
               # We are already inside target_dir (cd executed above)
               
               if [[ -f "artisan" ]]; then
                   echo -e "\n${BOLD}⚡ ¡Proyecto Laravel detectado!${NC}"
                   
                   if [[ "$is_update" == "true" ]]; then
                        # UPDATE FLOW
                        echo -e "¿Deseas ejecutar ${GREEN}UPDATE${NC} (composer, migraciones) y ${GREEN}LANZAR${NC}? (s/n)"
                        read -r go_mode
                        if [[ "$go_mode" =~ ^[Ss]$ ]]; then
                            # Update logic mini-routine
                            composer install
                            php artisan migrate
                            launch_native_server
                            local_deploy_menu
                            return
                        fi
                   else
                        # FRESH INSTALL FLOW
                        echo -e "¿Deseas ejecutar el ${GREEN}SETUP COMPLETO${NC} (dependencias, .env, db) y ${GREEN}LANZAR${NC}? (s/n)"
                        read -r go_mode
                        if [[ "$go_mode" =~ ^[Ss]$ ]]; then
                             laravel_local_setup
                             launch_native_server
                             local_deploy_menu
                             return
                        fi
                   fi
               elif [[ -f "package.json" ]]; then
                   echo -e "\n${BOLD}⚡ ¡Proyecto Node detectado!${NC}"
                   echo -e "¿Ejecutar 'npm install' y 'npm run dev'? (s/n)"
                   read -r go_node
                   if [[ "$go_node" =~ ^[Ss]$ ]]; then
                       npm install
                       npm run dev
                       local_deploy_menu
                       return
                   fi
               fi
               
               # Recursion!
               local_deploy_menu
           fi
           ;;
        4) laravel_local_setup ;;
        0) return ;;
        *) print_error "Opción no válida" ;;
    esac
}

laravel_local_setup() {
    print_header "🛠️  LARAVEL LOCAL SETUP"
    echo -e "Este asistente te ayudará a configurar un proyecto recién clonado.\n"
    
    # 0. Prerequisites Check
    local php_v=$(php -v | head -n 1 | cut -d " " -f 2)
    print_info "PHP Version Detected: $php_v"
    
    if ! command -v php >/dev/null; then
        print_error "PHP no está instalado o no está en el PATH."
        return 1
    fi
    if ! command -v composer >/dev/null; then
        print_error "Composer no está instalado o no está en el PATH."
        return 1
    fi
    
    # Check if this looks like Laravel (Fail fast)
    if [[ ! -f "artisan" ]]; then
        print_warning "No se encontró el archivo 'artisan'. Asegúrate de estar en la raíz del proyecto Laravel."
        return 1
    fi

    # 1. .env & DB Wizard (CRITICAL: Do this BEFORE Composer Install to avoid Script Failures)
    if [[ ! -f ".env" ]]; then
        echo -e "¿Crear .env desde .env.example? (s/n)"
        read -r op
        if [[ "$op" =~ ^[Ss]$ ]]; then
             if [[ -f ".env.example" ]]; then
                 cp .env.example .env
                 print_success ".env creado."
                 
                 # --- DB INTERACTIVE CONFIG ---
                 echo -e "\n${BOLD}🗄️  CONFIGURACIÓN DE BASE DE DATOS${NC}"
                 echo -e "¿Deseas configurar las credenciales de BD en el .env ahora? (s/n)"
                 read -r db_conf
                 if [[ "$db_conf" =~ ^[Ss]$ ]]; then
                     echo "Selecciona el Motor de Base de Datos:"
                     echo -e "${GREEN} 1)${NC} MySQL / MariaDB (Recomendado)"
                     echo -e "${GREEN} 2)${NC} SQLite (Archivo Local)"
                     echo -e "${GREEN} 3)${NC} PostgreSQL"
                     echo -e "${GREEN} 4)${NC} SQL Server"
                     
                     read -r db_ch
                     local db_conn="mysql"
                     
                     case $db_ch in
                         1) db_conn="mysql" ;;
                         2) db_conn="sqlite" ;;
                         3) db_conn="pgsql" ;;
                         4) db_conn="sqlsrv" ;;
                         *) db_conn="mysql" ;;
                     esac
                     print_info "Seleccionado: $db_conn"
                     
                     echo "DB_HOST [127.0.0.1]:"
                     read -r db_host
                     [[ -z "$db_host" ]] && db_host="127.0.0.1"
                     
                     echo "DB_PORT [3306]:"
                     read -r db_port
                     [[ -z "$db_port" ]] && db_port="3306"
                     
                     echo "DB_DATABASE [laravel]:"
                     read -r db_name
                     [[ -z "$db_name" ]] && db_name="laravel"
                     
                     echo "DB_USERNAME [root]:"
                     read -r db_user
                     [[ -z "$db_user" ]] && db_user="root"
                     
                     echo "DB_PASSWORD [root]:"
                     read -r db_pass
                     # Password prompts shouldn't default to empty if variable is empty, but inputs are tricky.
                     # Let's verify input. 
                     [[ -z "$db_pass" ]] && db_pass="root" 
                     
                     # Magic SED to replace
                     # We use | delimiter to avoid slash issues
                     local os_sed=""
                     if [[ "$(uname)" == "Darwin" ]]; then os_sed="-i ''"; else os_sed="-i"; fi
                     
                     # Note: This simple sed assumes standard .env format.
                     sed $os_sed "s/^DB_CONNECTION=.*/DB_CONNECTION=$db_conn/" .env
                     sed $os_sed "s/^DB_HOST=.*/DB_HOST=$db_host/" .env
                     sed $os_sed "s/^DB_PORT=.*/DB_PORT=$db_port/" .env
                     sed $os_sed "s/^DB_DATABASE=.*/DB_DATABASE=$db_name/" .env
                     sed $os_sed "s/^DB_USERNAME=.*/DB_USERNAME=$db_user/" .env
                     sed $os_sed "s/^DB_PASSWORD=.*/DB_PASSWORD=$db_pass/" .env
                     
                     print_success "Credenciales actualizadas en .env"
                 fi
                 
                 # Generate random key now? No, wait for composer install because key:generate needs autoloader!
                 # Chicken and Egg again. key:generate needs Application -> needs Composer Autoload.
                 # So we configure .env DB first (so it doesn't crash on boot), THEN Composer, THEN Key Generate.
                 
             else
                 print_error "No existe .env.example para copiar."
             fi
        fi
    fi
    
    # 2. Composer Install
    if [[ ! -d "vendor" ]]; then
        echo -e "¿Ejecutar 'composer install'? (s/n)"
        read -r op
        [[ "$op" =~ ^[Ss]$ ]] && composer install
    fi

    # 3. Key Generate (NOW it is safe)
    if grep -q "APP_KEY=" .env && grep -q "APP_KEY=$" .env 2>/dev/null; then
         # Only if empty
         echo -e "¿Generar Key (key:generate)? (s/n)"
         read -r k
         [[ "$k" =~ ^[Ss]$ ]] && php artisan key:generate
    fi
    
    # 4. Database Migrations
    echo -e "¿Ejecutar migraciones (fresh)? (s/n)"
    read -r op
    [[ "$op" =~ ^[Ss]$ ]] && php artisan migrate:fresh
    
    # 4. Storage Link
    echo -e "¿Ejecutar 'storage:link'? (s/n)"
    read -r op
    [[ "$op" =~ ^[Ss]$ ]] && php artisan storage:link
    
    # 5. Frontend Dependencies (NPM)
    if [[ -f "package.json" ]]; then
        echo -e "\n${BOLD}📦 FRONTEND (Node.js)${NC}"
        echo -e "Detectado package.json. ¿Deseas instalar dependencias (npm install)? (s/n)"
        read -r npm_op
        if [[ "$npm_op" =~ ^[Ss]$ ]]; then
             if command -v npm >/dev/null; then
                 print_info "Ejecutando npm install..."
                 npm install
                 print_success "Dependencias de Node instaladas."
                 
                 echo -e "¿Deseas ejecutar 'npm run build' (Producción)? (s/n)"
                 read -r build_op
                 [[ "$build_op" =~ ^[Ss]$ ]] && npm run build
             else
                 print_error "NPM no encontrado. Saltando..."
             fi
        fi
    fi
    
    print_success "Setup finalizado."
}

bootstrap_project() {
    print_header "🚀 BOOTSTRAPPER"
    echo "1) Laravel"
    echo "2) Vite (Vue/React)"
    echo "3) Python Venv"
    read -r ch
    echo "Nombre carpeta:"
    read -r name
    
    case $ch in
        1) composer create-project laravel/laravel "$name" ;;
        2) npm create vite@latest "$name" ;;
        3) mkdir "$name"; cd "$name"; python3 -m venv venv; echo "Venv created." ;;
    esac
}
