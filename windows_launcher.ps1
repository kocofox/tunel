<#
.SYNOPSIS
    Lanzador de VPS Commander & Local Studio para Windows.
    Analiza el entorno (WSL, Docker) y lanza el script bash en el subsistema Linux.
.DESCRIPTION
    Este script actúa como un puente entre Windows y WSL.
    Verifica si WSL está instalado y activo.
    Verifica si Docker Desktop está corriendo.
    Lanza ./manager.sh dentro de WSL.
.AUTHOR
    kocofox
#>

$host.UI.RawUI.WindowTitle = "VPS Commander Launcher Bridge"

function Show-Header {
    Clear-Host
    Write-Host "    |\__/|       " -NoNewline -ForegroundColor Yellow
    Write-Host "VPS COMMANDER & LOCAL STUDIO v2.2" -ForegroundColor White
    
    Write-Host "   /     \       " -NoNewline -ForegroundColor Yellow
    Write-Host "---------------------------------" -ForegroundColor Cyan
    
    Write-Host "  /_.~ ~,_\      " -NoNewline -ForegroundColor Yellow
    Write-Host "by kocofox" -ForegroundColor Magenta
    
    Write-Host "     \@/         " -NoNewline -ForegroundColor Yellow
    Write-Host "Linux • Mac • Windows" -ForegroundColor Gray
    Write-Host ""
}

function Check-Requirements {
    Write-Host "🔍 Analizando sistema..." -ForegroundColor Yellow
    
    # 1. Check WSL
    $wslStatus = Get-Command wsl -ErrorAction SilentlyContinue
    if ($wslStatus) {
        Write-Host "  [✔] WSL (Subsistema Linux) detectado." -ForegroundColor Green
    } else {
        Write-Host "  [✖] WSL NO encontrado." -ForegroundColor Red
        return $false
    }

    # 2. Check Distro
    $distro = wsl --list --quiet 2>$null
    if ($distro) {
        Write-Host "  [✔] Distribución Linux detectada." -ForegroundColor Green
    } else {
        Write-Host "  [!] No se detectó ninguna distribución Linux instalada." -ForegroundColor Yellow
        Write-Host "      Se recomienda instalar Ubuntu." -ForegroundColor DarkGray
    }

    # 3. Check Docker
    $dockerStatus = Get-Command docker -ErrorAction SilentlyContinue
    if ($dockerStatus) {
        $dockerInfo = docker info 2>$null
        if ($LASTEXITCODE -eq 0) {
             Write-Host "  [✔] Docker Desktop corriendo." -ForegroundColor Green
        } else {
             Write-Host "  [!] Docker instalado pero el demonio no responde." -ForegroundColor Yellow
             Write-Host "      Asegúrate de iniciar Docker Desktop." -ForegroundColor DarkGray
        }
    } else {
        Write-Host "  [!] Docker no instalado (Requerido para Dockerizer)." -ForegroundColor Yellow
    }
    
    Write-Host ""
    return $true
}

function Install-WSL {
    Write-Host "📦 Iniciando instalador de WSL..." -ForegroundColor Cyan
    Write-Host "Se abrirá una ventana de UAC pidiendo permisos." -ForegroundColor Gray
    Start-Process powershell -Verb RunAs -ArgumentList "wsl --install"
    Write-Host "Una vez termine, por favor REINICIA tu computadora." -ForegroundColor Red
    Pause
}

function Install-Ubuntu {
    Write-Host "📦 Instalando Ubuntu en WSL..." -ForegroundColor Cyan
    wsl --install -d Ubuntu
    Write-Host "Instalación iniciada. Sigue las instrucciones en la nueva ventana." -ForegroundColor Green
    Pause
}

function Launch-Manager {
    Write-Host "🚀 Lanzando VPS Commander dentro de WSL..." -ForegroundColor Cyan
    
    # Convert line endings just in case (dos2unix emulation)
    # Using bash to launch the script
    # We check if manager.sh exists
    if (-not (Test-Path "manager.sh")) {
        Write-Host "Error: manager.sh no encontrado en el directorio actual." -ForegroundColor Red
        Pause
        return
    }

    # Launch
    # We use 'bash -c' to ensure we are in a bash shell
    # Windows paths are mounted in /mnt/c/... so we can just run it
    
    Write-Host "Conectando al Kernel Linux..." -ForegroundColor DarkGray
    wsl bash -c "sed -i 's/\r$//' manager.sh && chmod +x manager.sh && ./manager.sh"
}

# Main Loop
do {
    Show-Header
    $checks = Check-Requirements

    Write-Host "Opciones:" -ForegroundColor Cyan
    Write-Host "  1) 🚀 Iniciar VPS Commander (WSL)" -ForegroundColor Green
    
    if (-not $checks) {
        Write-Host "  2) 📥 Instalar WSL (Requerido)" -ForegroundColor Yellow
    } else {
        Write-Host "  2) 🔧 Reparar/Instalar Ubuntu" -ForegroundColor White
    }
    
    Write-Host "  0) 🚪 Salir" -ForegroundColor Red
    Write-Host ""
    
    $choice = Read-Host "Selecciona una opción"
    
    switch ($choice) {
        "1" { 
            if ($checks) {
                Launch-Manager
                # If manager exits, we wait before clearing
                Write-Host "Sesión finalizada." -ForegroundColor Gray
                Pause 
            } else {
                Write-Host "Primero debes instalar WSL." -ForegroundColor Red
                Pause
            }
        }
        "2" {
            if (-not $checks) {
                Install-WSL
            } else {
                Install-Ubuntu
            }
        }
        "0" { exit }
    }
} while ($true)
