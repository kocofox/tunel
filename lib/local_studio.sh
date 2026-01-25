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
    
    echo -e "${BOLD}¿Cuál es tu rol principal de desarrollo?${NC}"
    echo -e "${BLUE}────────────────────────────────────────${NC}"
    echo -e "${GREEN} 1)${NC} 🟡 Frontend Master (Node.js, React, Vue)"
    echo -e "${GREEN} 2)${NC} 🐘 Backend Architect (PHP, Laravel, Composer)"
    echo -e "${GREEN} 3)${NC} 🐍 Python Data/Scripting"
    echo -e "${GREEN} 4)${NC} 🔥 Full Stack God (Instalar TODO)"
    echo -e "${RED} 0)${NC} Cancelar"
    echo ""
    echo -e -n "${YELLOW}Selecciona tu perfil [1-4]: ${NC}"
    read -r profile
    
    case $profile in
        1) # Frontend
            print_header "🟡 PERFIL FRONTEND"
            echo -e "¿Qué versión de Node prefieres como predeterminada?"
            echo -e "1) LTS (Recomendado)  2) Latest  3) v18"
            read -r n_ver
            local node_arg="--lts"
            [[ "$n_ver" == "2" ]] && node_arg="node"
            [[ "$n_ver" == "3" ]] && node_arg="18"
            
            install_local_node "$node_arg"
            
            echo -e "\n${BOLD}¿Deseas instalar herramientas globales (CLIs)?${NC}"
            echo -e "Selecciona las opciones separadas por espacio (ej: 1 3):"
            echo -e "${GREEN} 1)${NC} create-vite (Vite)"
            echo -e "${GREEN} 2)${NC} create-react-app"
            echo -e "${GREEN} 3)${NC} @vue/cli (Vue.js)"
            echo -e "${GREEN} 4)${NC} @angular/cli (Angular)"
            echo -e "${GREEN} 5)${NC} typescript (Global)"
            echo -e "${YELLOW} 0)${NC} Ninguna"
            read -r tools_ch
            
            for t in $tools_ch; do
                case $t in
                    1) npm install -g create-vite; print_success "create-vite instalado" ;;
                    2) npm install -g create-react-app; print_success "create-react-app instalado" ;;
                    3) npm install -g @vue/cli; print_success "Vue CLI instalado" ;;
                    4) npm install -g @angular/cli; print_success "Angular CLI instalado" ;;
                    5) npm install -g typescript; print_success "TypeScript instalado" ;;
                esac
            done
            ;;
            
        2) # Backend
            print_header "🐘 PERFIL BACKEND (PHP)"
            echo -e "¿Qué versión de PHP necesitas?"
            echo -e "1) 8.3  2) 8.2  3) 8.1"
            read -r p_ver
            local php_arg="8.2"
            [[ "$p_ver" == "1" ]] && php_arg="8.3"
            [[ "$p_ver" == "3" ]] && php_arg="8.1"
            
            install_local_php "$php_arg"
            
            # Frameworks
            echo -e "\n${BOLD}¿Instaladores de Frameworks?${NC}"
            echo -e "Selecciona las opciones separadas por espacio (ej: 1):"
            echo -e "${GREEN} 1)${NC} Laravel Installer"
            echo -e "${GREEN} 2)${NC} WP-CLI (WordPress)"
            echo -e "${YELLOW} 0)${NC} Ninguno"
            read -r fw_ch
            
            for t in $fw_ch; do
                case $t in
                    1) 
                       print_info "Instalando Laravel Installer..."
                       composer global require laravel/installer
                       print_success "Laravel CLI instalado"
                       ;;
                    2)
                       print_info "Instalando WP-CLI..."
                        if [[ "$(get_local_os)" == "mac" ]] && command -v brew >/dev/null; then
                           brew install wp-cli
                       else
                           curl -O https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar
                           chmod +x wp-cli.phar
                           sudo mv wp-cli.phar /usr/local/bin/wp
                       fi
                       print_success "WP-CLI instalado"
                       ;;
                esac
            done
            
            # Offer Valet on Mac
            if [[ "$(get_local_os)" == "mac" ]]; then
                 echo -e "\n¿Deseas instalar Laravel Valet (Entorno ligero Nginx)? (s/n)"
                 read -r install_valet
                 if [[ "$install_valet" =~ ^[Ss]$ ]]; then
                     composer global require laravel/valet
                     valet install
                     print_success "Laravel Valet instalado."
                 fi
            fi
            ;;
            
        3) # Python
            print_header "🐍 PERFIL PYTHON"
            install_local_python
            print_info "Instalando virtualenv..."
            pip3 install virtualenv
            ;;
            
        4) # Full Stack
            print_header "🔥 PERFIL FULL STACK"
            print_info "Esto instalará Node.js, PHP y Python..."
            
            # Node defaults to LTS
            install_local_node "--lts"
            
            # PHP defaults to 8.2 (most common)
            install_local_php "8.2"
            
            # Python standard
            install_local_python
            
            if [[ "$(get_local_os)" == "mac" ]]; then
                echo -e "\n¿Instalar Laravel Valet? (s/n)"
                read -r v_ch
                [[ "$v_ch" =~ ^[Ss]$ ]] && { composer global require laravel/valet; valet install; }
            fi
            ;;
            
        0) return ;;
        *) print_error "Opción no válida" ;;
    esac
    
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
                echo "127.0.0.1 $dom" | sudo tee -a /etc/hosts >/dev/null
                print_success "$dom mapeado a 127.0.0.1"
                # Flush DNS on mac
                [[ "$(get_local_os)" == "mac" ]] && sudo killall -HUP mDNSResponder
            fi
            ;;
        2)
            echo "Dominio a eliminar:"
            read -r dom
            # Remove line containing domain (careful!)
            sudo sed -i.bak "/$dom/d" /etc/hosts
            print_success "$dom eliminado"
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
# BOOTSTRAPPER
#-------------------------------------------------------------------------------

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
