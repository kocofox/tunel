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

## 🛠️ Estructura del Proyecto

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
