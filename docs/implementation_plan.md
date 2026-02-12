# Plan de Implementación: Reorganización Completa de Tunel Commander

## Resumen Ejecutivo

Refactorización total del sistema de menús para lograr una organización profesional similar a paneles de control web (cPanel, Plesk, Forge), con separación clara entre entornos LOCAL y REMOTO, y agregando la funcionalidad de Domain Parking.

---

## Cambios Propuestos

### 📊 Mapeo de Funcionalidades (Antes → Después)

| Nueva #                 | Nombre Nuevo            | Función Anterior                          | Cambio                                        |
| ----------------------- | ----------------------- | ----------------------------------------- | --------------------------------------------- |
| **ENTORNO LOCAL**       |
| 1                       | 🚀 Launchpad            | `local_deploy_menu()`                     | Renombrar a `local_launchpad()`               |
| 2                       | 📦 Clonar desde Git     | Parte de opción 16                        | Extraer a `local_git_clone()`                 |
| 3                       | 🏗️ Crear Proyecto       | `environment_architect()`                 | Renombrar a `local_project_bootstrap()`       |
| 4                       | 🩺 Doctor               | `local_doctor()`                          | Sin cambios                                   |
| 5                       | 📥 Instaladores         | `local_installers_menu()`                 | Sin cambios                                   |
| 6                       | 🌐 Dominios Locales     | `local_domain_manager()`                  | Sin cambios                                   |
| 7                       | 🎛️ Grid de Servicios    | `local_service_grid()`                    | Sin cambios                                   |
| 8                       | 🔫 Liberar Puerto       | `local_port_exterminator()`               | Sin cambios                                   |
| 9                       | 🕵️ Ver Logs             | `local_log_watcher()`                     | Renombrar a `local_log_viewer()`              |
| **SERVIDOR REMOTO**     |
| 10                      | 📁 Gestor de Sitios     | `site_manager_menu()`                     | Sin cambios                                   |
| 11                      | 🚀 Desplegar desde Git  | `git_deploy_wizard()`                     | Sin cambios                                   |
| 12                      | 🎮 Consola Remota       | `remote_console_wizard()`                 | Sin cambios                                   |
| 13                      | 🏗️ Dominios & VHosts    | `web_server_menu()`                       | **NUEVA**: `domain_vhost_manager()` + parking |
| 14                      | 🔒 Certificados SSL     | Submenu de opción 2                       | Extraer a `ssl_manager()`                     |
| 15                      | 🌀 Nginx/Apache         | `check_web_server_status()`               | Expandir a `webserver_control_panel()`        |
| 16                      | 🗄️ Crear/Eliminar DB    | `create_db_wizard()`                      | Sin cambios                                   |
| 17                      | 💾 Backups              | `db_backup_menu()`                        | Sin cambios                                   |
| 18                      | 🚇 Túnel SSH            | `db_tunnel_menu()`                        | Sin cambios                                   |
| 19                      | 📊 Auditoría Completa   | `full_stack_audit()`                      | Sin cambios                                   |
| 20                      | 🛡️ Seguridad & Firewall | `security_audit()` + `firewall_manager()` | Unificar en `security_control_panel()`        |
| 21                      | 🏗️ VPS Architect        | `vps_architect_menu()`                    | Sin cambios                                   |
| **CONEXIÓN & ARCHIVOS** |
| 22                      | 🔗 SSH Rápido           | `quick_connect()`                         | Sin cambios                                   |
| 23                      | ⬆️ Subir Archivo        | `upload_file()`                           | Sin cambios                                   |
| 24                      | ⬇️ Descargar Archivo    | `download_file()`                         | Sin cambios                                   |
| **CONFIGURACIÓN**       |
| 25                      | 🔑 Configurar VPS       | `run_configuration()`                     | Sin cambios                                   |

---

## Cambios Estructurales

### 1. Nuevo Módulo: `lib/remote_domains.sh`

Concentrará toda la gestión de dominios y VHosts:

```bash
# Funciones a incluir:
- domain_vhost_manager()          # Menu principal (opción 13)
- list_domains()                  # Listar todos los dominios configurados
- create_vhost()                  # Crear nuevo VHost
- domain_parking_manager()        # ✨ NUEVA: Gestionar alias de dominios
- add_parked_domain()            # Agregar dominio a sitio existente
- remove_parked_domain()         # Eliminar dominio parqueado
- list_parked_domains()          # Ver dominios por sitio
- update_nginx_server_names()    # Actualizar server_name con alias
- update_apache_server_alias()   # Actualizar ServerAlias
- ssl_manager()                  # Gestión de certificados (opción 14)
- webserver_control_panel()      # Nginx/Apache control (opción 15)
```

### 2. Refactorización de `manager.sh`

#### Nuevo Header del Menú:

```bash
show_menu() {
    clear
    echo -e "${YELLOW}    |\\__/|       ${BOLD}${WHITE}TUNEL COMMANDER v3.0${NC}"
    echo -e "${YELLOW}   /     \\       ${CYAN}──────────────────────────${NC}"
    echo -e "${YELLOW}  /_.~ ~,_\\      ${MAGENTA}Entorno Full-Stack${NC}"
    echo -e "${YELLOW}     \\@/         ${WHITE}Local ⟷ Remoto${NC}"
    echo ""
    echo -e "Servidor: ${GREEN}${VPS_USER}@${VPS_IP}${NC}  "
    show_connection_status
    echo ""

    # SECCIÓN LOCAL
    print_section_header "🖥️  ENTORNO LOCAL"
    echo ""
    echo -e "${CYAN}  📂 PROYECTOS${NC}"
    echo -e "   ${GREEN}1)${NC} 🚀 Launchpad (Ejecutar/Dockerizar)"
    echo -e "   ${GREEN}2)${NC} 📦 Clonar desde Git"
    echo -e "   ${GREEN}3)${NC} 🏗️  Crear Nuevo Proyecto"
    echo ""
    echo -e "${CYAN}  ⚙️  CONFIGURACIÓN LOCAL${NC}"
    echo -e "   ${GREEN}4)${NC} 🩺 Doctor (Auditoría)"
    echo -e "   ${GREEN}5)${NC} 📥 Instaladores (Node, PHP, Python)"
    echo -e "   ${GREEN}6)${NC} 🌐 Dominios Locales (.test)"
    echo ""
    echo -e "${CYAN}  🛠️  SERVICIOS & UTILIDADES${NC}"
    echo -e "   ${GREEN}7)${NC} 🎛️  Grid de Servicios"
    echo -e "   ${GREEN}8)${NC} 🔫 Liberar Puerto"
    echo -e "   ${GREEN}9)${NC} 🕵️  Ver Logs"

    print_separator

    # SECCIÓN REMOTA
    print_section_header "☁️  SERVIDOR REMOTO (VPS)"
    echo ""
    echo -e "${CYAN}  🌍 SITIOS & APLICACIONES${NC}"
    echo -e "  ${GREEN}10)${NC} 📁 Gestor de Sitios"
    echo -e "  ${GREEN}11)${NC} 🚀 Desplegar desde Git"
    echo -e "  ${GREEN}12)${NC} 🎮 Consola Remota"
    echo ""
    echo -e "${CYAN}  🌐 SERVIDOR WEB${NC}"
    echo -e "  ${GREEN}13)${NC} 🏗️  Dominios & VHosts ${YELLOW}[+Parking]${NC}"
    echo -e "  ${GREEN}14)${NC} 🔒 Certificados SSL"
    echo -e "  ${GREEN}15)${NC} 🌀 Nginx/Apache Control"
    echo ""
    echo -e "${CYAN}  💾 BASES DE DATOS${NC}"
    echo -e "  ${GREEN}16)${NC} 🗄️  Crear/Eliminar DB"
    echo -e "  ${GREEN}17)${NC} 💾 Backups"
    echo -e "  ${GREEN}18)${NC} 🚇 Túnel SSH"
    echo ""
    echo -e "${CYAN}  🔬 SISTEMA & SEGURIDAD${NC}"
    echo -e "  ${GREEN}19)${NC} 📊 Auditoría Completa"
    echo -e "  ${GREEN}20)${NC} 🛡️  Seguridad & Firewall"
    echo -e "  ${GREEN}21)${NC} 🏗️  VPS Architect"

    print_separator

    # SECCIÓN CONEXIÓN
    print_section_header "🔗 CONEXIÓN & ARCHIVOS"
    echo -e "  ${GREEN}22)${NC} 🔗 SSH Rápido"
    echo -e "  ${GREEN}23)${NC} ⬆️  Subir Archivo"
    echo -e "  ${GREEN}24)${NC} ⬇️  Descargar Archivo"
    echo ""

    # CONFIGURACIÓN
    print_section_header "⚙️  CONFIGURACIÓN"
    echo -e "  ${GREEN}25)${NC} 🔑 Configurar VPS"
    echo ""
    print_separator
    echo -e "   ${RED}q)${NC} 🚪 Salir"
    echo ""
}
```

---

## Nueva Funcionalidad: Domain Parking

### Descripción

Permite asociar múltiples dominios (aliases) a un mismo sitio web en el VPS, útil para:

- Dominios con/sin www (example.com + www.example.com)
- Múltiples TLDs (.com, .net, .org)
- Dominios antiguos redirigiendo al nuevo
- Staging domains (staging.example.com)

### Implementación Técnica

#### Para Nginx:

```nginx
server {
    listen 80;
    server_name example.com www.example.com old-domain.com *.staging.com;
    root /var/www/example;
    # ...
}
```

#### Para Apache:

```apache
<VirtualHost *:80>
    ServerName example.com
    ServerAlias www.example.com old-domain.com *.staging.com
    DocumentRoot /var/www/example
    # ...
</VirtualHost>
```

### Flujo de Usuario:

```
Opción 13: Dominios & VHosts
├─ 1) 📋 Listar Dominios/Sitios
├─ 2) ➕ Crear Nuevo VHost
├─ 3) 🅿️  Gestionar Parking (Alias)
│   ├─ Seleccionar sitio
│   ├─ Ver dominios actuales
│   ├─ Agregar nuevo alias
│   ├─ Eliminar alias
│   └─ Aplicar cambios (reload Nginx/Apache)
├─ 4) 🗑️  Eliminar VHost
└─ 0) Volver
```

### Funciones a Crear:

```bash
domain_parking_manager() {
    # Menu principal de parking
    # 1. Select site
    # 2. Show current aliases
    # 3. Add/Remove
    # 4. Apply changes
}

add_parked_domain() {
    # Input: domain name
    # Validate domain format
    # Update server_name/ServerAlias
    # Reload web server
    # Optional: Create SSL cert
}

list_parked_domains() {
    # Parse Nginx/Apache configs
    # Extract server_name lines
    # Display in table format
}
```

---

## User Review Required

> [!IMPORTANT]
> **Cambios Importantes**
>
> Esta reorganización implica:
>
> 1. **Cambio de numeración**: Todas las opciones del menú cambiarán de número
> 2. **Nuevos nombres**: Funciones más descriptivas pero diferentes a las actuales
> 3. **Nueva estructura visual**: Menú dividido en secciones claras
> 4. **Nueva funcionalidad**: Domain Parking (opción 13)
>
> **No se perderá ninguna funcionalidad existente**, solo se reorganiza.

> [!WARNING]
> **Compatibilidad**
>
> Si tienes scripts o workflows que usan números específicos del menú, necesitarán actualizarse.

---

## Verificación Plan

### Automated Tests

No aplica (proyecto Bash/CLI interactivo)

### Manual Verification

1. **Probar cada opción del menú** después de refactorización
2. **Verificar conexión SSH** (opciones 10-21)
3. **Probar Domain Parking** en VPS de prueba
4. **Validar que funciones locales** (1-9) funcionan sin VPS configurado

---

## Timeline Estimado

| Fase                    | Tiempo Estimado | Complejidad |
| ----------------------- | --------------- | ----------- |
| 1. Planificación        | ✅ Completado   | -           |
| 2. Refactorización Menú | 30 min          | Media       |
| 3. Módulos Locales      | 20 min          | Baja        |
| 4. Módulos Remotos      | 40 min          | Media       |
| 5. Domain Parking       | 60 min          | Alta        |
| 6. Conexión             | 10 min          | Baja        |
| 7. Testing              | 30 min          | Media       |
| 8. Documentación        | 20 min          | Baja        |
| **TOTAL**               | **~3.5 horas**  | -           |

---

## Próximos Pasos

1. ✅ Aprobar este plan
2. Ejecutar Fase 2: Refactorizar `manager.sh`
3. Ejecutar Fase 3-4: Refactorizar módulos
4. Ejecutar Fase 5: Implementar Domain Parking
5. Testing completo
6. Actualizar README.md
