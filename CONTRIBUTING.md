# 🤝 Guía de Contribución

¡Gracias por tu interés en contribuir a **Tunel Commander**! Esta guía te ayudará a empezar.

---

## 📋 Tabla de Contenidos

- [Código de Conducta](#-código-de-conducta)
- [¿Cómo Puedo Contribuir?](#-cómo-puedo-contribuir)
- [Reportar Bugs](#-reportar-bugs)
- [Proponer Features](#-proponer-features)
- [Pull Requests](#-pull-requests)
- [Estándares de Código](#-estándares-de-código)
- [Estructura del Proyecto](#-estructura-del-proyecto)

---

## 📜 Código de Conducta

Este proyecto sigue el [Contributor Covenant](https://www.contributor-covenant.org/). Al participar, se espera que mantengas un ambiente respetuoso y profesional.

---

## 🛠️ ¿Cómo Puedo Contribuir?

Hay varias formas de ayudar:

### 1. 🐛 Reportar Bugs

¿Encontraste un error? Abre un [Issue](https://github.com/kocofox/tunel/issues) con:

- **Descripción clara** del problema
- **Pasos para reproducir** el bug
- **Comportamiento esperado** vs actual
- **Sistema operativo** (macOS, Linux, Windows+WSL)
- **Versión de Tunel Commander** (aparece en el menú)

**Ejemplo:**

```markdown
### Bug: Domain Parking no funciona con Apache

**Pasos:**

1. Ejecutar `./manager.sh`
2. Opción 13 → Gestionar Parking
3. Seleccionar sitio con Apache
4. Agregar dominio `alias.com`

**Esperado:** ServerAlias agregado
**Actual:** Error "sed: command not found"

**Sistema:** Ubuntu 22.04, Tunel v3.0
```

### 2. ✨ Proponer Features

¿Tienes una idea? Abre un [Discussion](https://github.com/kocofox/tunel/discussions) con:

- **Problema que resuelve** tu propuesta
- **Solución propuesta** (boceto, pseudocódigo)
- **Alternativas consideradas**
- **Impacto** en usuarios actuales

### 3. 📝 Mejorar Documentación

La documentación siempre puede mejorar:

- Corregir typos
- Agregar ejemplos
- Traducir a otros idiomas
- Mejorar la claridad

### 4. 💻 Contribuir Código

Ver sección [Pull Requests](#-pull-requests) abajo.

---

## 🐛 Reportar Bugs

### Antes de Reportar

1. **Busca en Issues existentes** - Alguien pudo haberlo reportado ya
2. **Actualiza a la última versión** - `git pull origin main`
3. **Verifica pre-requisitos** - Bash 4.0+, dependencias instaladas

### Template de Bug Report

```markdown
**Descripción:**
[Descripción clara y concisa del bug]

**Pasos para reproducir:**

1. ...
2. ...
3. ...

**Comportamiento esperado:**
[Qué debería pasar]

**Comportamiento actual:**
[Qué pasa en realidad]

**Screenshots/Logs:**
[Si es aplicable]

**Entorno:**

- OS: [macOS 14, Ubuntu 22.04, Windows 11+WSL]
- Bash version: [bash --version]
- Tunel version: [v3.0]

**Contexto adicional:**
[Cualquier otro detalle relevante]
```

---

## ✨ Proponer Features

### ¿Es un buen feature para Tunel?

Pregúntate:

✅ **Sí, si:**

- Mejora el flujo de trabajo DevOps local/remoto
- Es útil para al menos el 20% de usuarios
- No duplica funcionalidad existente
- Se alinea con la filosofía CLI (no GUI web)

❌ **No, si:**

- Es muy específico a tu caso de uso
- Requiere dependencias pesadas (>100MB)
- Rompe compatibilidad con versiones anteriores
- Convierte el CLI en un panel web

### Template de Feature Request

````markdown
**Problema:**
[Describe el problema que resolverías]

**Solución propuesta:**
[Describe tu solución]

**Alternativas:**
[Otras soluciones que consideraste]

**Beneficio:**
[Qué mejora para los usuarios]

**Ejemplo de uso:**

```bash
# Cómo se usaría el feature
./manager.sh
Opción X → Nueva funcionalidad
```
````

````

---

## 🔀 Pull Requests

### Proceso

1. **Fork** el repositorio
2. **Crea una rama** desde `main`:
   ```bash
   git checkout -b feature/nombre-descriptivo
````

3. **Haz commits** con mensajes claros:
   ```bash
   git commit -m "feat: agregar soporte para wildcard SSL"
   ```
4. **Push** a tu fork:
   ```bash
   git push origin feature/nombre-descriptivo
   ```
5. **Abre un PR** hacia `main`

### Checklist antes de enviar PR

- [ ] El código sigue los [estándares de código](#-estándares-de-código)
- [ ] Probaste en **al menos 2 sistemas** (macOS/Linux o Linux/WSL)
- [ ] No hay errores de sintaxis (`bash -n archivo.sh`)
- [ ] Actualizaste documentación si es necesario
- [ ] El commit message sigue el formato convencional
- [ ] No hay código comentado o debug prints

### Convención de Commits

Usamos [Conventional Commits](https://www.conventionalcommits.org/):

```
<tipo>(<scope>): <descripción>

[cuerpo opcional]

[footer opcional]
```

**Tipos:**

- `feat`: Nueva funcionalidad
- `fix`: Corrección de bug
- `docs`: Solo cambios en documentación
- `style`: Formato (espacios, semicolons, etc)
- `refactor`: Cambio de código que no corrige bug ni agrega feature
- `perf`: Mejora de performance
- `test`: Agregar tests
- `chore`: Cambios en build, CI, etc

**Ejemplos:**

```bash
feat(domains): agregar soporte para wildcard SSL
fix(tunnels): corregir reconexión automática en macOS
docs(readme): agregar sección de troubleshooting
refactor(remote_web): extraer lógica de VHost a nuevo módulo
```

---

## 📐 Estándares de Código

### Bash Style Guide

#### 1. Shebang

Siempre usa:

```bash
#!/usr/bin/env bash
```

#### 2. Set Options

Al inicio de scripts principales:

```bash
set -o errexit   # Exit on error
set -o pipefail  # Exit on pipe failure
set -o nounset   # Exit on undefined variable
```

#### 3. Naming Conventions

```bash
# Variables: snake_case
local user_name="kocofox"
local vps_ip="192.168.1.1"

# Funciones: snake_case
create_vhost() {
    # ...
}

# Constantes: UPPER_CASE
readonly MAX_RETRIES=3
readonly DEFAULT_PORT=22
```

#### 4. Funciones

```bash
# ✅ BIEN: Documentada, clara
#===============================================================================
# Crea un VHost de Nginx
# Args:
#   $1 - Domain name (ejemplo: app.com)
#   $2 - Root directory (ejemplo: /var/www/app)
# Returns:
#   0 - Success
#   1 - Error
#===============================================================================
create_nginx_vhost() {
    local domain="$1"
    local root_dir="$2"

    # Validar argumentos
    if [[ -z "$domain" ]]; then
        print_error "Domain es requerido"
        return 1
    fi

    # Lógica...
    print_success "VHost creado: $domain"
    return 0
}

# ❌ MAL: Sin documentación, sin validación
create_vhost() {
    echo "Creating $1"
    # ...
}
```

#### 5. Manejo de Errores

```bash
# ✅ BIEN: Verifica comandos críticos
if ! command -v nginx &>/dev/null; then
    print_error "Nginx no está instalado"
    return 1
fi

# ✅ BIEN: Usa || para manejar fallos
cp file1 file2 || {
    print_error "Error al copiar archivo"
    return 1
}

# ❌ MAL: No verifica resultados
cp file1 file2
echo "Copiado exitosamente"  # Asume que funcionó
```

#### 6. Strings

```bash
# ✅ BIEN: Usa comillas dobles
local name="John Doe"
echo "Hello, $name"

# ✅ BIEN: Usa comillas simples si no hay variables
echo 'Hello, World'

# ❌ MAL: Sin comillas
local name=John Doe  # Falla si hay espacios
```

#### 7. Arrays

```bash
# ✅ BIEN
local servers=("web1" "web2" "web3")

# Iterar
for server in "${servers[@]}"; do
    echo "Server: $server"
done

# ❌ MAL: Mezclar con strings
local servers="web1 web2 web3"
for server in $servers; do  # Falla con espacios
    echo "$server"
done
```

#### 8. Colores y Output

```bash
# ✅ BIEN: Usa funciones del utils.sh
print_success "Operación exitosa"
print_error "Algo salió mal"
print_warning "Ten cuidado"
print_info "FYI: esto es informativo"

# ❌ MAL: Hard-coded colors
echo -e "\033[0;32mÉxito\033[0m"
```

### Estructura de Módulos

Cada archivo en `lib/` debe seguir esta estructura:

```bash
#!/usr/bin/env bash

#===============================================================================
# NOMBRE DEL MÓDULO
# Breve descripción de qué hace este módulo
#===============================================================================

# Función pública 1
function_name_1() {
    # ...
}

# Función pública 2
function_name_2() {
    # ...
}

# Funciones privadas (prefijo con _)
_private_helper() {
    # ...
}
```

---

## 🏗️ Estructura del Proyecto

```text
tunel/
├── manager.sh              # Entrypoint principal
├── windows_launcher.ps1    # Launcher Windows
├── .env.example            # Template config
│
├── lib/                    # Módulos del sistema
│   ├── utils.sh            # Utilities (SSH, colores, OS detection)
│   ├── config.sh           # Configuración y .env
│   ├── tunnels.sh          # Túneles SSH
│   │
│   ├── local_*.sh          # Módulos locales
│   └── remote_*.sh         # Módulos remotos
│
├── docs/                   # Documentación extendida
│   ├── walkthrough.md
│   ├── industry_analysis.md
│   └── implementation_plan.md
│
├── README.md
├── CONTRIBUTING.md
└── LICENSE
```

### Agregar Nueva Funcionalidad

#### 1. Determinar el módulo correcto

- **Local:** `lib/local_*.sh`
- **Remoto (Sitios):** `lib/remote_sites.sh`
- **Remoto (Web/Dominios):** `lib/remote_domains.sh`
- **Remoto (Sistema):** `lib/remote_sys.sh`
- **Utilities:** `lib/utils.sh`

#### 2. Agregar función

```bash
# En el módulo apropiado
my_new_feature() {
    print_header "MI NUEVA FUNCIONALIDAD"

    # Tu lógica aquí

    print_success "Completado"
}
```

#### 3. Exponer en menú (si es necesario)

En `manager.sh`:

```bash
# Agregar opción en show_menu()
echo -e "  ${GREEN}26)${NC} 🆕 Mi Nueva Funcionalidad"

# Agregar en case statement
case $choice in
    # ...
    26) my_new_feature ;;
    # ...
esac
```

#### 4. Actualizar documentación

- `README.md` - Agregar a características
- `docs/walkthrough.md` - Explicar uso
- Comentarios en código

---

## 🧪 Testing

### Testing Manual

1. **Prueba en múltiples OS:**
   - macOS (preferible última versión)
   - Ubuntu 22.04 LTS
   - Windows 11 + WSL2

2. **Valida sintaxis:**

   ```bash
   bash -n lib/*.sh
   bash -n manager.sh
   ```

3. **Casos de borde:**
   - ¿Qué pasa si VPS no está configurado?
   - ¿Qué pasa si el usuario cancela (Ctrl+C)?
   - ¿Qué pasa con nombres de archivo con espacios?

### Testing de Integración

**Flujo completo típico:**

```bash
# 1. Configuración inicial
./manager.sh
Opción 25 → Configurar VPS

# 2. Crear VHost
Opción 13 → Crear VHost → example.com

# 3. Agregar SSL
Opción 14 → Instalar SSL → example.com

# 4. Verificar
curl -I https://example.com
```

---

## 📞 Contacto

¿Tienes preguntas sobre cómo contribuir?

- 💬 [Discussions](https://github.com/kocofox/tunel/discussions)
- 🐦 [Twitter @kocofox](https://twitter.com/kocofox)
- 📧 Email: [tu-email]

---

## 🎖️ Reconocimientos

Los contribuidores aparecerán en:

- `README.md` - Sección de créditos
- Release notes cuando se fusione su PR
- GitHub contributors list

¡Gracias por hacer Tunel Commander mejor! 🚀
