# =========================================================
# GESTOR AUTOMATIZADO FTP Y REPOSITORIO - WINDOWS
# =========================================================

# 1. VERIFICACIÓN DE PRIVILEGIOS
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-Not $isAdmin) { Write-Host "[ERROR] Ejecuta PowerShell como Administrador." -ForegroundColor Red; Exit }

Write-Host "`n--- 1. INSTALANDO ROL DE SERVIDOR FTP (IIS) ---" -ForegroundColor Cyan
Install-WindowsFeature Web-Ftp-Server, Web-Ftp-Service, Web-Mgmt-Console | Out-Null
Import-Module WebAdministration

Write-Host "`n--- 2. CREANDO USUARIO Y PERMISOS ---" -ForegroundColor Cyan
# Crear usuario local 'medina' si no existe
if (-Not (Get-LocalUser -Name "medina" -ErrorAction SilentlyContinue)) {
    $Password = ConvertTo-SecureString "Sistemas.2026!" -AsPlainText -Force
    New-LocalUser -Name "medina" -Password $Password -FullName "Usuario FTP Practica" -Description "Usuario para descargas FTP" | Out-Null
    Write-Host "[OK] Usuario 'medina' creado con éxito." -ForegroundColor Green
}

# Crear estructura de carpetas
$RepoDir = "C:\ftp_root\general\http\Windows"
New-Item -Path "$RepoDir\IIS" -ItemType Directory -Force | Out-Null
New-Item -Path "$RepoDir\Nginx" -ItemType Directory -Force | Out-Null
New-Item -Path "$RepoDir\Tomcat" -ItemType Directory -Force | Out-Null

# Dar permisos NTFS al usuario medina sobre la carpeta raíz
$Acl = Get-Acl "C:\ftp_root"
$Ar = New-Object System.Security.AccessControl.FileSystemAccessRule("medina", "Modify", "ContainerInherit,ObjectInherit", "None", "Allow")
$Acl.SetAccessRule($Ar)
Set-Acl "C:\ftp_root" $Acl
Write-Host "[OK] Estructura de carpetas y permisos NTFS configurados." -ForegroundColor Green

Write-Host "`n--- 3. CONFIGURANDO SITIO FTP EN IIS ---" -ForegroundColor Cyan
if (Get-WebSite -Name "Practica7_FTP" -ErrorAction SilentlyContinue) { Remove-WebSite -Name "Practica7_FTP" }
New-WebFtpSite -Name "Practica7_FTP" -Port 21 -PhysicalPath "C:\ftp_root" -Force | Out-Null

# Habilitar Autenticación Básica y Permisos de Lectura/Escritura
Set-ItemProperty "IIS:\Sites\Practica7_FTP" -Name "ftpServer.security.authentication.basicAuthentication.enabled" -Value $true
Add-WebConfiguration -Filter /system.ftpServer/security/authorization -PSPath IIS:\ -Location "Practica7_FTP" -Value @{accessType="Allow";users="medina";permissions="Read, Write"}
Restart-WebItem "IIS:\Sites\Practica7_FTP"
Write-Host "[OK] Sitio FTP 'Practica7_FTP' activo y escuchando en el puerto 21." -ForegroundColor Green

Write-Host "`n--- 4. POBLANDO REPOSITORIO Y CALCULANDO HASHES ---" -ForegroundColor Cyan
# Descargar Nginx para Windows
Write-Host "Descargando Nginx..." -ForegroundColor Yellow
Invoke-WebRequest -Uri "https://nginx.org/download/nginx-1.24.0.zip" -OutFile "$RepoDir\Nginx\nginx.zip"
$HashNginx = (Get-FileHash "$RepoDir\Nginx\nginx.zip" -Algorithm SHA256).Hash.ToLower()
$HashNginx | Out-File "$RepoDir\Nginx\nginx.zip.sha256" -Encoding ASCII

# Generar un archivo dummy para simular el instalador de IIS (ya que IIS se instala por Roles, no por .exe)
Write-Host "Generando paquete para IIS..." -ForegroundColor Yellow
"Instalador Simulado de IIS" | Out-File "$RepoDir\IIS\iis_setup.txt"
$HashIIS = (Get-FileHash "$RepoDir\IIS\iis_setup.txt" -Algorithm SHA256).Hash.ToLower()
$HashIIS | Out-File "$RepoDir\IIS\iis_setup.txt.sha256" -Encoding ASCII

Write-Host "`n[EXITO] Repositorio FTP de Windows construido y poblado perfectamente." -ForegroundColor Green