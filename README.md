# 🦊 VPS COMMANDER & LOCAL DEV STUDIO

```text
    |\__/|       VPS COMMANDER & LOCAL STUDIO v2.2
   /     \       ─────────────────────────────────
  /_.~ ~,_\      by kocofox
     \@/         Linux • Mac • Windows
```

> **Tu navaja suiza para DevOps Remoto y Desarrollo Local.**
> Gestiona servidores VPS, crea túneles SSH, dockeriza proyectos y administra tu entorno local desde un menú CLI profesional.

---

## ⚡ Características Principales

### 🌍 1. VPS Commander (Remoto)
Gestiona tus servidores Linux (Ubuntu/Debian/CentOS) sin tocar comandos complejos.
*   **🔬 Auditoría Full Stack**: Diagnóstico de CPU, RAM, Disco, Servicios corriendo.
*   **🛡️ Auditoría de Seguridad**: Detecta puertos abiertos, firewall (UFW) y usuarios root.
*   **🌐 Gestor Web**: Controla Nginx, Apache y Vhosts.
*   **💾 Gestor BD**: Crea/Respalda bases de datos MySQL/PostgreSQL.
*   **🔗 Túneles SSH**: Expón puertos locales (ej. 3000) públicamente o conecta a BDs remotas de forma segura.

### 💻 2. Local Dev Studio (Tu PC)
Herramientas potentes para tu flujo de trabajo diario (Mac/Linux/Windows).
*   **🏗️ Arquitecto de Entorno (Nuevo)**: Instala Node.js, PHP, Python y Frameworks (Laravel, React, Vue) mediante un asistente interactivo.
*   **🩺 Doctor Local**: Escanea tu máquina (NVM, Pip, Composer, Docker).
*   **🐳 The Dockerizer**: Genera `Dockerfile` y `docker-compose.yml` para tu proyecto (Laravel, Node, Python) en 1 clic.
*   **🔫 Exterminador de Puertos**: ¿Error `EADDRINUSE`? Mata el proceso que bloquea el puerto 3000/8080 al instante.
*   **🕵️ Visor de Logs**: Encuentra y observa logs (`tail -f`) de Laravel, Nginx o NPM automáticamente.

---

## 📥 Instalación y Uso

### 🍏 Mac / 🐧 Linux
Simplemente da permisos de ejecución y lanza el manager:

```bash
chmod +x manager.sh
./manager.sh
```

*(El script detectará si faltan dependencias como `sshpass` o `nc`)*

### 🪟 Windows (Recomendado)
Usa nuestro lanzador nativo que integra **WSL (Windows Subsystem for Linux)** automáticamente.

1.  Haz clic derecho en `windows_launcher.ps1`.
2.  Selecciona **"Ejecutar con PowerShell"**.
3.  El script verificará:
    *   Si WSL está instalado (si no, lo instala por ti).
    *   Si Docker Desktop está corriendo.
    *   Lanzará el `manager.sh` dentro del entorno Linux para máxima compatibilidad.

---

## � Guía Rápida de Uso

## 📚 Guía Rápida de Uso

### 🐳 1. Dockerizar un Proyecto (Local)
Transforma un proyecto legacy o nuevo en una arquitectura de contenedores moderna.

**Pasos:**
1.  Abre tu terminal en la raíz de tu proyecto (donde está el `package.json`, `composer.json` o `requirements.txt`).
2.  Ejecuta `./manager.sh` y selecciona la **Opción 15 (Dockerizer)**.
3.  Elige tu stack tecnológico:
    *   **Laravel**: Genera Nginx, PHP-FPM, MySQL 8 y Redis.
    *   **Node.js**: Genera contenedor para Express/Next.js.
    *   **Python**: Genera entorno para Flask/Django.
4.  El script detectará conflictos de puertos y generará los archivos `Dockerfile` y `docker-compose.yml`.
5.  **Finalizar**: Ejecuta `docker-compose up -d --build` para levantar tu entorno.

### 🚀 2. Desplegar a Producción (VPS)
Nuestro **Git Deployer** es compatible con servidores "difíciles" (CWP, cPanel, Plesk) y servidores limpios (Ubuntu/Debian).

**Pasos:**
1.  Asegúrate de haber configurado tu VPS en la **Opción 9** del menú principal.
2.  Ve a **10 (Git & Deploy)** -> **1 (Deploy)**.
3.  **Selecciona el destino inteligente**:
    *   **Opción 2 (CWP/cPanel)**: Automáticamente busca en `/home/USUARIO/public_html`.
    *   **Opción 3 (Plesk)**: Busca en `/var/www/vhosts/...`.
4.  Ingresa la URL de tu repositorio (HTTPS o SSH).
5.  **Post-Deploy**: El asistente te preguntará si quieres ejecutar acciones de producción:
    *   `composer install --optimize-autoloader --no-dev`
    *   `npm install && npm run build`
    *   Corrección de permisos (`chown`) para evitar errores 500/403.

### 🚇 3. Conectar a Base de Datos Remota (Túneles)
Accede a bases de datos de producción sin exponer el puerto 3306/5432 al internet público.

**Pasos:**
1.  Ve a **7 (Gestor de Túneles)**.
2.  Selecciona el motor: **1) PostgreSQL** o **2) MySQL**.
3.  El sistema establecerá un túnel SSH encriptado en segundo plano.
4.  **Conexión desde tu PC**:
    *   **Host**: `127.0.0.1` (Localhost)
    *   **Puerto**: `5433` (Postgres) o `3307` (MySQL) - *Nótese que usamos puertos alternos para no chocar con tus BD locales*.
    *   **Usuario/Pass**: Las credenciales reales de tu base de datos remota.
5.  Al terminar, usa la opción **4 (Cerrar Túneles)** para liberar los recursos.

---

## �🛠️ Estructura del Proyecto

```text
├── manager.sh              # Script Principal (Entrypoint)
├── windows_launcher.ps1    # Puente para usuarios Windows
├── .env.example            # Plantilla de configuración
├── lib/
│   ├── config.sh           # Gestión de .env y Keys SSH
│   ├── local_studio.sh     # Herramientas Locales (Docker, Exterminator)
│   ├── local_installers.sh # Instaladores (Apt/Brew/Winget)
│   ├── remote_sys.sh       # Auditorías VPS
│   └── ...
```

## 🤝 Compatibilidad
| Sistema | Soporte | Notas |
| :--- | :---: | :--- |
| **macOS** | ⭐⭐⭐⭐⭐ | Soporte Nativo + Homebrew + Valet |
| **Linux** | ⭐⭐⭐⭐⭐ | Soporte Nativo (Debian/Ubuntu/Fedora) |
| **Windows** | ⭐⭐⭐⭐⭐ | Vía WSL Launcher (Incluido) |

---

## ✨ Créditos

**Desarrollado por:** [kocofox](https://kocofox.com)

**Powered by:**
*   🚀 **Antigravity** (Google Deepmind) - *AI Co-Pilot & Architect*
*   Bash & PowerShell - *The backbone of automation*

---
**Version**: 2.2
