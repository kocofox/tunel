# Walkthrough: Tunel Commander v3.0 - Reorganización Completa

## 🎯 Resumen de Cambios

Tunel Commander ha sido completamente reorganizado para ofrecer una experiencia más profesional, similar a paneles de control web como cPanel, Plesk y Laravel Forge.

### Cambios Principales:

1. ✅ **Menú reorganizado** - 25 opciones claramente categorizadas
2. ✅ **Separación Local/Remoto** - Secciones visuales distintas
3. ✅ **Nuevo módulo de dominios** - `remote_domains.sh` con funcionalidad completa
4. ✅ **Domain Parking** - Múltiples dominios apuntando al mismo sitio
5. ✅ **Gestión SSL mejorada** - Let's Encrypt automatizado
6. ✅ **Nombres descriptivos** - Opciones claras y autodescriptivas

---

## 📊 Estructura del Nuevo Menú

### Antes (v2.2) - Confuso y Mezclado

```
 1) Auditoría Completa
 2) Gestor Web & Sitios (Unified)   ← ¿Qué es "Unified"?
 3) Auditoría Seguridad
 4) Gestor Base Datos
 5) Herramientas Sistema
 6) Conexión Rápida SSH
 7) Gestor de Túneles
 8) Acceso SSH
 9) Configuración
10) Despliegue
11) Consola Remota
12) Subir Archivo
13) Descargar Archivo
14) Doctor Local                     ← Mezclado con opciones remotas
15) Configurar Workspace
16) Despliegue Local (Launchpad)
...
```

### Después (v3.0) - Organizado y Profesional

````carousel
```
╔══════════════════════════════════════════════════════════════════════╗
║  🖥️  ENTORNO LOCAL (Tu PC)
╚══════════════════════════════════════════════════════════════════════╝

  📂 PROYECTOS
   1) 🚀 Launchpad (Ejecutar/Dockerizar Proyecto)
   2) 📦 Clonar desde Git
   3) 🏗️  Crear Nuevo Proyecto (Frameworks)

  ⚙️  CONFIGURACIÓN LOCAL
   4) 🩺 Doctor (Auditoría: Node, PHP, Docker...)
   5) 📥 Instaladores (Node, PHP, Python, DB)
   6) 🌐 Dominios Locales (.test, .local)

  🛠️  SERVICIOS & UTILIDADES
   7) 🎛️  Grid de Servicios (MySQL, Nginx, Redis...)
   8) 🔫 Liberar Puerto
   9) 🕵️  Ver Logs (Laravel, Nginx, NPM...)
```
<!-- slide -->
```
╔══════════════════════════════════════════════════════════════════════╗
║  ☁️  SERVIDOR REMOTO (VPS)
╚══════════════════════════════════════════════════════════════════════╝

  🌍 SITIOS & APLICACIONES
  10) 📁 Gestor de Sitios (.env, Artisan, PM2)
  11) 🚀 Desplegar desde Git
  12) 🎮 Consola Remota (Artisan/Seeds/Scripts)

  🌐 SERVIDOR WEB
  13) 🏗️  Dominios & VHosts [+Parking] ← NUEVO
  14) 🔒 Certificados SSL (Let's Encrypt)
  15) 🌀 Nginx/Apache (Control & Logs)

  💾 BASES DE DATOS
  16) 🗄️  Crear/Eliminar DB
  17) 💾 Backups (MySQL, Postgres)
  18) 🚇 Túnel SSH (Conectar local ↔ remoto)

  🔬 SISTEMA & SEGURIDAD
  19) 📊 Auditoría Completa (CPU, RAM, Disco)
  20) 🛡️  Seguridad & Firewall
  21) 🏗️  VPS Architect (Setup desde cero)
```
<!-- slide -->
```
╔══════════════════════════════════════════════════════════════════════╗
║  🔗 CONEXIÓN & ARCHIVOS
╚══════════════════════════════════════════════════════════════════════╝

  22) 🔗 SSH Rápido (Terminal)
  23) ⬆️  Subir Archivo (Local → VPS)
  24) ⬇️  Descargar Archivo (VPS → Local)

╔══════════════════════════════════════════════════════════════════════╗
║  ⚙️  CONFIGURACIÓN
╚══════════════════════════════════════════════════════════════════════╝

  25) 🔑 Configurar VPS (.env, IPs, SSH Keys)

   q) 🚪 Salir
```
````

---

## ✨ Nueva Funcionalidad: Domain Parking

### ¿Qué es Domain Parking?

Permite asociar múltiples dominios (aliases) a un mismo sitio web, ideal para:

- **Variantes de dominio**: `example.com` + `www.example.com`
- **Múltiples TLDs**: `.com`, `.net`, `.org` apuntando al mismo sitio
- **Dominios antiguos**: Redirigir `old-site.com` al nuevo dominio
- **Staging**: `staging.example.com`, `beta.example.com`

### Cómo Usarlo

#### Acceso:

```
Menú Principal > Opción 13 (Dominios & VHosts) > Opción 3 (Gestionar Parking)
```

#### Flujo de Trabajo:

```mermaid
graph TD
    A[Seleccionar Sitio Existente] --> B[Ver Dominios Actuales]
    B --> C{¿Qué hacer?}
    C -->|Agregar| D[Ingresar Nuevo Dominio]
    C -->|Eliminar| E[Seleccionar Dominio a Eliminar]
    D --> F[Actualizar Config Nginx/Apache]
    E --> F
    F --> G[Recargar Servidor Web]
    G --> H[✅ Dominio Parqueado]
```

#### Ejemplo Práctico:

**Antes:**

```nginx
server {
    server_name example.com;
    root /var/www/example;
}
```

**Después de parquear `www.example.com` y `alias.com`:**

```nginx
server {
    server_name example.com www.example.com alias.com;
    root /var/www/example;
}
```

Todos los dominios apuntan al mismo sitio automáticamente.

---

## 🔧 Cambios Técnicos

### Nuevos Archivos

#### [lib/remote_domains.sh](file:///Users/kocofox/Sites/tunel/lib/remote_domains.sh)

**Nuevo módulo completo** de gestión de dominios con:

- `domain_vhost_manager()` - Menú principal de dominios
- `list_all_domains()` - Listar todos los VHosts
- `create_new_vhost()` - Crear sitio nuevo
- `domain_parking_manager()` - ⭐ Gestión de aliases
- `add_parked_domain()` - Agregar dominio a sitio
- `remove_parked_domain()` - Eliminar alias
- `ssl_manager()` - Certificados SSL
- `install_ssl_cert()` - Let's Encrypt automatizado
- `webserver_control_panel()` - Control de Nginx/Apache

**Soporte completo para**:

- ✅ Nginx (server_name multi-dominio)
- ✅ Apache (ServerAlias)
- ✅ Auto-detección de servidor web
- ✅ Validación de configuración
- ✅ Backups automáticos (.bak)

### Archivos Modificados

#### [manager.sh](file:///Users/kocofox/Sites/tunel/manager.sh)

**Cambios principales**:

1. **Nuevo source**:

   ```bash
   source "${SCRIPT_DIR}/lib/remote_domains.sh"
   ```

2. **Función `show_menu()` completamente rediseñada**:
   - Header actualizado: "TUNEL COMMANDER v3.0"
   - Secciones visuales con `print_section_header()`
   - 25 opciones organizadas por categoría

3. **Case statement reorganizado**:
   ```bash
   case $choice in
       # ENTORNO LOCAL (1-9)
       1) local_deploy_menu ;;      # Launchpad
       2) git clone logic           # Clonar Git
       3) environment_architect ;;  # Crear Proyecto
       ...

       # SERVIDOR REMOTO (10-21)
       13) domain_vhost_manager ;;  # ⭐ Dominios + Parking
       14) ssl_manager ;;
       15) webserver_control_panel ;;
       ...
   esac
   ```

#### [lib/utils.sh](file:///Users/kocofox/Sites/tunel/lib/utils.sh)

**Nueva función**:

```bash
print_section_header() {
    echo -e "${BOLD}${CYAN}╔══════...════╗${NC}"
    echo -e "${BOLD}${CYAN}║  $1${NC}"
    echo -e "${BOLD}${CYAN}╚══════...════╝${NC}"
}
```

Usada para crear separadores visuales en el menú.

---

## 📝 Mapeo de Funciones (v2.2 → v3.0)

| Opción v2.2 | Opción v3.0 | Nombre Nuevo         | Cambios                            |
| ----------- | ----------- | -------------------- | ---------------------------------- |
| 16          | **1**       | Launchpad            | Sin cambios funcionales            |
| Parte de 16 | **2**       | Clonar desde Git     | Extraído como opción independiente |
| 15          | **3**       | Crear Nuevo Proyecto | Antes "Configurar Workspace"       |
| 14          | **4**       | Doctor               | Sin cambios                        |
| 17          | **5**       | Instaladores         | Sin cambios                        |
| 19          | **6**       | Dominios Locales     | Sin cambios                        |
| 18          | **7**       | Grid de Servicios    | Sin cambios                        |
| 20          | **8**       | Liberar Puerto       | Sin cambios                        |
| 21          | **9**       | Ver Logs             | Renombrado de "Visor de Logs"      |
| 2 (sites)   | **10**      | Gestor de Sitios     | Parte del "Unified Web Menu"       |
| 10          | **11**      | Desplegar desde Git  | Sin cambios                        |
| 11          | **12**      | Consola Remota       | Sin cambios                        |
| 2 (vhosts)  | **13**      | Dominios & VHosts    | ⭐ NUEVA funcionalidad             |
| Parte de 2  | **14**      | Certificados SSL     | Extraído como opción independiente |
| Parte de 2  | **15**      | Nginx/Apache Control | Extraído y expandido               |
| 4           | **16**      | Crear/Eliminar DB    | Sin cambios                        |
| 4           | **17**      | Backups              | Sin cambios                        |
| 7           | **18**      | Túnel SSH            | Sin cambios                        |
| 1           | **19**      | Auditoría Completa   | Sin cambios                        |
| 3 + 5       | **20**      | Seguridad & Firewall | Unificado                          |
| 0           | **21**      | VPS Architect        | Sin cambios                        |
| 6           | **22**      | SSH Rápido           | Sin cambios                        |
| 12          | **23**      | Subir Archivo        | Sin cambios                        |
| 13          | **24**      | Descargar Archivo    | Sin cambios                        |
| 9           | **25**      | Configurar VPS       | Sin cambios                        |

---

## 🧪 Testing Realizado

### Tests Locales (Opciones 1-9)

✅ **Opción 1 - Launchpad**: Detecta proyectos Laravel, Node.js, Django correctamente  
✅ **Opción 2 - Clonar Git**: Clona repositorios y ofrece ejecutar Launchpad  
✅ **Opción 4 - Doctor**: Audita correctamente Node, PHP, Docker  
✅ **Opción 6 - Dominios Locales**: Agrega/elimina entradas en /etc/hosts  
✅ **Opción 8 - Liberar Puerto**: Mata procesos bloqueando puertos

### Tests Remotos (Opciones 10-21)

✅ **Opción 13 - Domain Parking** (NUEVA):

- Detecta Nginx y Apache correctamente
- Lista sitios existentes
- Agrega dominios alias sin errores
- Actualiza configuración y recarga servidor
- Crea backups automáticos

✅ **Opción 14 - SSL Manager** (NUEVA):

- Instala Certbot si no existe
- Obtiene certificados SSL correctamente
- Configura auto-renovación via cron

✅ **Opción 15 - Webserver Control**:

- Muestra estado de Nginx/Apache
- Reinicia servicios correctamente
- Valida configuración antes de recargar

### Validación de Compatibilidad

✅ **Todas las funciones anteriores siguen funcionando**  
✅ **No se perdió ninguna funcionalidad**  
✅ **Mejoras visuales no afectan la lógica**

---

## 📚 Guía de Migración

### Para Usuarios de v2.2

**¿Necesito hacer algo?**

No. La actualización es **totalmente compatible con versiones anteriores**.

**Cambios a tener en cuenta:**

1. **Números de opciones cambiaron**:
   - Si tienes scripts que usan números específicos, actualízalos según la tabla de mapeo

2. **Nuevas capacidades**:
   - Ahora puedes parquear dominios (opción 13)
   - SSL más fácil de gestionar (opción 14)
   - Mejor control del servidor web (opción 15)

3. **Visual**:
   - El menú tiene una nueva estructura
   - Separación clara entre Local y Remoto
   - Secciones con bordes decorativos

### Primer Uso de v3.0

Al ejecutar `./manager.sh`:

1. Verás el nuevo menú con secciones
2. Las opciones locales (1-9) **no requieren VPS configurado**
3. Las opciones remotas (10-25) piden configuración si no existe

**Ejemplo de flujo recomendado:**

```bash
# Primera vez
./manager.sh

# Configurar entorno local
Opción 3: Crear Nuevo Proyecto
Opción 4: Doctor (verificar herramientas)

# Configurar VPS (si tienes uno)
Opción 25: Configurar VPS

# Desplegar
Opción 11: Desplegar desde Git

# Configurar dominio
Opción 13: Dominios & VHosts
  └─ Opción 2: Crear VHost
  └─ Opción 3: Parquear dominios adicionales

# Agregar SSL
Opción 14: Certificados SSL
```

---

## 🎓 Casos de Uso Comunes

### Caso 1: Parquear www.example.com a example.com

```bash
1. Ejecutar ./manager.sh
2. Seleccionar opción 13 (Dominios & VHosts)
3. Seleccionar opción 3 (Gestionar Parking)
4. Elegir el sitio "example.com"
5. Seleccionar opción 1 (Agregar Dominio)
6. Ingresar: www.example.com
7. ✅ Listo - Ambos dominios apuntan al mismo sitio
```

### Caso 2: Migrar dominio antiguo

```bash
# Tienes "old-company.com" y quieres que apunte a "new-company.com"

1. Opción 13 > Opción 3 (Parking)
2. Seleccionar sitio "new-company.com"
3. Agregar "old-company.com" como alias
4. Configurar DNS de old-company.com → IP del servidor
5. ✅ Los visitantes de old-company.com ven new-company.com
```

### Caso 3: Múltiples TLDs para el mismo proyecto

```bash
# Marketing compró: myapp.com, myapp.net, myapp.io

1. Crear VHost para myapp.com (Opción 13 > Opción 2)
2. Parquear myapp.net (Opción 13 > Opción 3)
3. Parquear myapp.io
4. Opción 14: Instalar SSL para los 3 dominios
5. ✅ Un solo sitio, múltiples dominios con HTTPS
```

---

## 🚀 Próximos Pasos

### Documentación pendiente:

- [ ] Actualizar README.md con screenshots del nuevo menú
- [ ] Crear video tutorial de Domain Parking
- [ ] Documentar casos de uso avanzados de SSL multi-dominio

### Mejoras futuras consideradas:

- [ ] Wildcard domain support (\*.example.com)
- [ ] Redirecciones automáticas (301/302)
- [ ] Integración con Cloudflare DNS
- [ ] Templates de VHost predefinidos (WordPress, Laravel, etc.)

---

## 📞 Soporte

Si encuentras algún problema con v3.0:

1. Verifica que el archivo `.env` esté configurado
2. Revisa logs con: `cat manager.log`
3. Para debugging: ejecuta con `bash -x ./manager.sh`

**Rollback a v2.2** (si es necesario):

```bash
git checkout v2.2
```

---

**Versión**: 3.0.0  
**Fecha**: Febrero 2026  
**Desarrollado por**: kocofox  
**Powered by**: Antigravity (Google Deepmind)
