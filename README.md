<div align="center">

```text
    |\__/|       TUNEL COMMANDER v3.0
   /     \       ────────────────────────
  /_.~ ~,_\      Professional DevOps CLI
     \@/         by kocofox
```

[![Version](https://img.shields.io/badge/version-3.0-blue.svg)](https://github.com/kocofox/tunel)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Bash](https://img.shields.io/badge/bash-5.0+-orange.svg)](https://www.gnu.org/software/bash/)
[![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20macOS%20%7C%20Windows-lightgrey.svg)](#compatibilidad)

**Tu navaja suiza para DevOps remoto y desarrollo local.**  
Gestiona servidores VPS, dominios, SSL, bases de datos y dockeriza proyectos desde un CLI profesional.

[Características](#-características-principales) •
[Instalación](#-instalación-rápida) •
[Guía de Uso](#-guía-de-uso) •
[Documentación](#-documentación)

</div>

---

## 📑 Tabla de Contenidos

- [Qué es Tunel Commander](#-qué-es-tunel-commander)
- [Características Principales](#-características-principales)
- [Instalación Rápida](#-instalación-rápida)
- [Guía de Uso](#-guía-de-uso)
- [Estructura del Menú](#-estructura-del-menú-v30)
- [Casos de Uso](#-casos-de-uso-comunes)
- [Compatibilidad](#-compatibilidad)
- [Documentación](#-documentación)
- [Roadmap](#-roadmap)
- [Créditos](#-créditos)

---

## 🎯 Qué es Tunel Commander

**Tunel Commander** es un CLI profesional que unifica la gestión de **entornos locales y servidores remotos** en una sola herramienta. Inspirado en paneles como cPanel, Plesk y Laravel Forge, pero **100% vía terminal**.

### ¿Por qué usar Tunel Commander?

✅ **Todo en uno**: Desde desarrollo local hasta producción en VPS  
✅ **Automatización**: Menos comandos manuales, más productividad  
✅ **Multi-plataforma**: Mac, Linux, Windows (vía WSL)  
✅ **Control total**: Sin terceros, sin paneles web lentos  
✅ **Gratis y Open Source**: Sin costos mensuales como Forge ($12/mes)

---

## ⚡ Características Principales

### ☁️ Gestión de Servidor Remoto (VPS)

<table>
<tr>
<td width="50%">

#### 🌍 Sitios & Aplicaciones

- **Gestor de Sitios**: .env, Artisan, PM2
- **Deploy Git**: Clone/Pull automático
- **Consola Remota**: Seeds, migraciones

#### 🌐 Servidor Web

- **VHosts**: Nginx/Apache
- **🅿️ Domain Parking** ✨ _NEW_
- **SSL**: Let's Encrypt auto
- **Control**: Logs, restart, config

</td>
<td width="50%">

#### 💾 Bases de Datos

- **Crear/Eliminar**: MySQL, PostgreSQL
- **Backups**: Automáticos y manuales
- **Túneles SSH**: Acceso remoto seguro

#### 🔬 Sistema & Seguridad

- **Auditoría**: CPU, RAM, disco
- **Firewall**: UFW, puertos
- **VPS Architect**: Setup LEMP

</td>
</tr>
</table>

### 🖥️ Entorno de Desarrollo Local

<table>
<tr>
<td width="33%">

#### 📂 Proyectos

- **Launchpad**: Auto-run
- **Clonar Git**: Setup auto
- **Crear**: Wizards

</td>
<td width="33%">

#### ⚙️ Configuración

- **Doctor**: Auditoría tools
- **Instaladores**: Node, PHP
- **Dominios**: .test, .local

</td>
<td width="33%">

#### 🛠️ Utilidades

- **Service Grid**: Control
- **Port Killer**: EADDRINUSE
- **Log Viewer**: Tail auto

</td>
</tr>
</table>

---

## 🚀 Instalación Rápida

### Linux / macOS

```bash
# 1. Clonar el repositorio
git clone https://github.com/kocofox/tunel.git
cd tunel

# 2. Dar permisos de ejecución
chmod +x manager.sh

# 3. Ejecutar
./manager.sh
```

### Windows (WSL)

```powershell
# 1. Ejecutar launcher (auto-instala WSL si es necesario)
.\windows_launcher.ps1
```

### Primera Ejecución

El script te guiará en un wizard inicial para configurar:

- ✅ Credenciales de tu VPS (IP, usuario, puerto SSH)
- ✅ Claves SSH (crea o usa existentes)
- ✅ Variables de entorno (guarda en `.env`)

---

## 📖 Guía de Uso

### Flujo de Trabajo Típico

```mermaid
graph LR
    A[Desarrollo Local] -->|Opción 1| B[Launchpad]
    B -->|Opción 6| C[Domain .test]
    C -->|Opción 11| D[Deploy a VPS]
    D -->|Opción 13| E[VHost + Domain]
    E -->|Opción 14| F[SSL Cert]
    F -->|Opción 10| G[Gestionar Sitio]
```

### Ejemplos Rápidos

#### 1️⃣ Dockerizar un Proyecto Laravel

```bash
./manager.sh
# Opción 1 → The Dockerizer → Laravel
# Genera: Dockerfile, docker-compose.yml, Nginx config
```

**Resultado:**

```yaml
# docker-compose.yml generado
services:
  app:
    build: .
    ports: ["8000:80"]
  db:
    image: mysql:8
  redis:
    image: redis:alpine
```

#### 2️⃣ Parquear Múltiples Dominios (Nuevo v3.0)

```bash
./manager.sh
# Opción 13 → Dominios & VHosts → Gestionar Parking
# Seleccionar sitio: example.com
# Agregar: www.example.com, old-domain.com
```

**Antes:**

```nginx
server_name example.com;
```

**Después:**

```nginx
server_name example.com www.example.com old-domain.com;
```

Todos apuntan al mismo sitio web automáticamente.

#### 3️⃣ Conectar a Base de Datos Remota

```bash
./manager.sh
# Opción 18 → Túnel SSH → MySQL
# Conectar desde local: 127.0.0.1:3307
```

Acceso seguro sin exponer puerto 3306 al público.

#### 4️⃣ Desplegar desde Git

```bash
./manager.sh
# Opción 11 → Git Deploy Wizard
# Repo: https://github.com/user/proyecto.git
# Post-deploy: composer install, npm build
```

---

## 🗂️ Estructura del Menú (v3.0)

```text
╔══════════════════════════════════════════════════════════════════════╗
║  🖥️  ENTORNO LOCAL (Tu PC)
╚══════════════════════════════════════════════════════════════════════╝

  📂 PROYECTOS
   1) 🚀 Launchpad (Ejecutar/Dockerizar)
   2) 📦 Clonar desde Git
   3) 🏗️  Crear Nuevo Proyecto

  ⚙️  CONFIGURACIÓN LOCAL
   4) 🩺 Doctor (Auditoría)
   5) 📥 Instaladores
   6) 🌐 Dominios Locales

  🛠️  SERVICIOS & UTILIDADES
   7) 🎛️  Grid de Servicios
   8) 🔫 Liberar Puerto
   9) 🕵️  Ver Logs

────────────────────────────────────────────────────────────────────────

╔══════════════════════════════════════════════════════════════════════╗
║  ☁️  SERVIDOR REMOTO (VPS)
╚══════════════════════════════════════════════════════════════════════╝

  🌍 SITIOS & APLICACIONES
  10) 📁 Gestor de Sitios
  11) 🚀 Desplegar desde Git
  12) 🎮 Consola Remota

  🌐 SERVIDOR WEB
  13) 🏗️  Dominios & VHosts [+Parking] ✨
  14) 🔒 Certificados SSL
  15) 🌀 Nginx/Apache

  💾 BASES DE DATOS
  16) 🗄️  Crear/Eliminar DB
  17) 💾 Backups
  18) 🚇 Túnel SSH

  🔬 SISTEMA & SEGURIDAD
  19) 📊 Auditoría Completa
  20) 🛡️  Seguridad & Firewall
  21) 🏗️  VPS Architect

────────────────────────────────────────────────────────────────────────

╔══════════════════════════════════════════════════════════════════════╗
║  🔗 CONEXIÓN & ARCHIVOS
╚══════════════════════════════════════════════════════════════════════╝

  22) 🔗 SSH Rápido
  23) ⬆️  Subir Archivo
  24) ⬇️  Descargar Archivo

╔══════════════════════════════════════════════════════════════════════╗
║  ⚙️  CONFIGURACIÓN
╚══════════════════════════════════════════════════════════════════════╝

  25) 🔑 Configurar VPS

   q) 🚪 Salir
```

---

## 💡 Casos de Uso Comunes

### Caso 1: Desarrollador Freelance

**Problema:** Gestiono 5 proyectos Laravel en diferentes VPS  
**Solución:**

- Opción 10: Gestor de Sitios (editar .env de cualquier proyecto)
- Opción 12: Ejecutar `php artisan migrate` sin SSH manual
- Opción 18: Conectar a BD remota con DBeaver vía túnel

### Caso 2: Startup con Múltiples Dominios

**Problema:** Tengo app.com, app.net, app.io apuntando al mismo sitio  
**Solución:**

- Opción 13 → Domain Parking → Agregar todos los dominios
- Opción 14 → SSL para cada dominio
- Resultado: 1 solo sitio, 3 dominios con HTTPS

### Caso 3: Migración de Servidor

**Problema:** Mover 10 sitios de VPS antiguo a nuevo  
**Solución:**

- Opción 17 → Backup de todas las BD
- Opción 24 → Descargar archivos del VPS antiguo
- Opción 21 → VPS Architect en servidor nuevo (setup LEMP)
- Opción 13 → Recriar VHosts
- Opción 14 → Reinstalar SSL

### Caso 4: Testing Local

**Problema:** Probar proyecto antes de deploy  
**Solución:**

- Opción 1 → Launchpad → Dockerizar
- Opción 6 → Crear dominio `myapp.test`
- Opción 4 → Doctor (verificar que todo está OK)
- `docker-compose up` → Probando en http://myapp.test

---

## 🛠️ Estructura del Proyecto

```text
tunel/
├── manager.sh                 # 🎯 Script principal (entrypoint)
├── windows_launcher.ps1       # 🪟 Launcher para Windows/WSL
├── .env.example               # 📋 Template de configuración
│
├── lib/                       # 📚 Módulos del sistema
│   ├── utils.sh               # Utilidades generales (SSH, colores, etc.)
│   ├── config.sh              # Gestión de .env y claves SSH
│   ├── tunnels.sh             # Túneles SSH persistentes
│   │
│   ├── local_studio.sh        # 🖥️ Herramientas locales
│   ├── local_audit.sh         # Doctor, auditoría local
│   ├── local_installers.sh    # Instaladores (Node, PHP, etc.)
│   │
│   ├── remote_sys.sh          # ☁️ Auditorías y sistema VPS
│   ├── remote_sites.sh        # Gestor de sitios remotos
│   ├── remote_domains.sh      # 🌐 VHosts, SSL, Domain Parking ✨
│   ├── remote_web.sh          # Servidor web (Nginx/Apache)
│   ├── remote_dev.sh          # Deploy, Git, Consola remota
│   └── remote_architect.sh    # VPS Architect (setup)
│
└── README.md                  # 📖 Este archivo
```

---

## 🖥️ Compatibilidad

| Sistema Operativo         | Soporte    | Notas                                 |
| ------------------------- | ---------- | ------------------------------------- |
| **macOS**                 | ⭐⭐⭐⭐⭐ | Nativo + Homebrew + Docker Desktop    |
| **Linux (Ubuntu/Debian)** | ⭐⭐⭐⭐⭐ | Soporte completo con APT              |
| **Linux (Fedora/CentOS)** | ⭐⭐⭐⭐⭐ | Soporte completo con DNF/YUM          |
| **Windows 10/11**         | ⭐⭐⭐⭐⭐ | Vía WSL (auto-instalado por launcher) |

### Requisitos

**Locales (opcionales según uso):**

- `bash` 4.0+ (5.0+ recomendado)
- `git` (para clonar proyectos)
- `docker` (solo si usas Dockerizer)
- `sshpass` o claves SSH (para conexión VPS)

**Remotos (VPS):**

- Ubuntu 18.04+, Debian 10+, CentOS 7+, o Rocky Linux
- Acceso SSH (root o sudo)
- Puerto 22 abierto (o personalizado)

---

## 📚 Documentación

### Guías Detalladas

- 📘 **[Walkthrough Completo](docs/walkthrough.md)** - Explicación de v3.0 y nuevas features
- 📊 **[Análisis de Industria](docs/industry_analysis.md)** - Comparación con cPanel, Plesk, Forge
- 🗺️ **[Plan de Implementación](docs/implementation_plan.md)** - Arquitectura y decisiones técnicas

### FAQ

<details>
<summary><b>¿Puedo usar esto con servidores que ya tienen cPanel/CWP?</b></summary>

Sí. El Git Deployer detecta automáticamente cPanel/Plesk y busca en las rutas correctas (`/home/user/public_html`, `/var/www/vhosts`).

</details>

<details>
<summary><b>¿Domain Parking funciona con SSL?</b></summary>

Sí. Después de parquear dominios (Opción 13), usa Opción 14 para instalar certificados SSL para cada uno. Certbot genera certificados multi-dominio automáticamente.

</details>

<details>
<summary><b>¿Qué pasa si mi VPS tiene Nginx Y Apache?</b></summary>

El sistema detecta automáticamente cuál está activo y genera la configuración correcta. Si ambos están corriendo, prioriza Nginx.

</details>

<details>
<summary><b>¿Puedo usar claves SSH existentes?</b></summary>

Sí. En la configuración (Opción 25), el wizard detecta claves en `~/.ssh/` y te permite elegirlas o crear nuevas.

</details>

<details>
<summary><b>¿Funciona con deployment continuo (CI/CD)?</b></summary>

Actualmente el deploy es manual (Opción 11). Para CI/CD recomendamos GitHub Actions o GitLab CI que ejecuten comandos SSH. v3.1 considerará webhooks.

</details>

---

## 🗺️ Roadmap

### v3.1 (Q3 2026)

- [ ] Zero-downtime deployment (symlinks)
- [ ] Cron Job Manager
- [ ] Wildcard SSL support
- [ ] IP Whitelist/Blacklist
- [ ] Database import/export UI

### v3.2 (Q4 2026)

- [ ] DNS Management (Cloudflare API)
- [ ] Webhook support para auto-deploy
- [ ] Monitoring con alertas (Telegram/Slack)
- [ ] Multi-server management

### v4.0 (2027)

- [ ] Web UI opcional (sin reemplazar CLI)
- [ ] Plugins system
- [ ] Marketplace de templates

---

## 🤝 Contribuciones

¡Las contribuciones son bienvenidas! Si encuentras un bug o quieres proponer una feature:

1. 🐛 **Reportar bug**: Abre un [Issue](https://github.com/kocofox/tunel/issues)
2. ✨ **Proponer feature**: Abre un [Discussion](https://github.com/kocofox/tunel/discussions)
3. 🔧 **Pull Request**: Fork → Desarrolla → PR

---

## 📜 Licencia

**MIT License** - Libre de usar, modificar y distribuir.

Ver [LICENSE](LICENSE) para más detalles.

---

## ✨ Créditos

<div align="center">

**Desarrollado con ❤️ por [kocofox](https://kocofox.com)**

**Powered by:**

- 🚀 **Antigravity** (Google Deepmind) - AI Co-Pilot & Architect
- 🐚 **Bash & PowerShell** - The backbone of automation

---

**Version**: 3.0  
**Fecha**: Febrero 2026

[![GitHub](https://img.shields.io/github/stars/kocofox/tunel?style=social)](https://github.com/kocofox/tunel)
[![Twitter](https://img.shields.io/twitter/follow/kocofox?style=social)](https://twitter.com/kocofox)

</div>
