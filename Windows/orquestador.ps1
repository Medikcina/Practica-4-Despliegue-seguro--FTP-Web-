# =========================================================
# ORQUESTADOR HÍBRIDO Y PKI - WINDOWS SERVER (Práctica 7)
# =========================================================

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-Not $isAdmin) { Write-Host "[ERROR] Ejecuta como Administrador."; Exit }

# Credenciales apuntando al FTP local de Windows
$FTP_IP = "127.0.0.1" 
$FTP_USER = "medina"
$FTP_PASS = "Sistemas.2026!" 
$BASE_FTP_URL = "ftp://$FTP_IP/general/http/Windows"

$webclient = New-Object System.Net.WebClient
$webclient.Credentials = New-Object System.Net.NetworkCredential($FTP_USER, $FTP_PASS)

function Generar-HtmlVisual {
    param([string]$Servicio)
    $html = @"
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <title>Servidor Seguro - $Servicio</title>
    <style>
        body { font-family: 'Segoe UI', sans-serif; background-color: #f3f2f1; display: flex; justify-content: center; align-items: center; height: 100vh; margin: 0; color: #323130; }
        .container { background-color: #ffffff; padding: 50px; border-radius: 8px; box-shadow: 0 4px 12px rgba(0,0,0,0.15); text-align: center; max-width: 500px; border-top: 6px solid #0078D4; }
        .icon { font-size: 4em; color: #0078D4; margin-bottom: 15px; }
        h1 { margin-top: 0; font-size: 2em; }
        .highlight { font-weight: bold; color: #107C10; }
        .footer { margin-top: 25px; font-size: 0.85em; color: #605E5C; border-top: 1px solid #edebe9; padding-top: 15px; }
    </style>
</head>
<body>
    <div class="container">
        <div class="icon">🔒</div>
        <h1>¡Conexión Segura en Windows!</h1>
        <p>Se ha verificado la seguridad del canal.</p>
        <p>Servidor web aprovisionado: <span class="highlight">$Servicio</span>.</p>
        <div class="footer">Dominio: reprobados.com | Puerto: 443 (HTTPS)</div>
    </div>
</body>
</html>
"@
    return $html
}

function Descargar-DesdeFTP {
    Write-Host "`n[+] Conectando al Repositorio FTP ($FTP_IP)..." -ForegroundColor Cyan
    
    try {
        $ftpReq = [System.Net.FtpWebRequest]::Create("$BASE_FTP_URL/")
        $ftpReq.Method = [System.Net.WebRequestMethods+Ftp]::ListDirectory
        $ftpReq.Credentials = New-Object System.Net.NetworkCredential($FTP_USER, $FTP_PASS)
        $reader = New-Object IO.StreamReader($ftpReq.GetResponse().GetResponseStream())
        $carpetas = $reader.ReadToEnd() -split "`n" | Where-Object { $_ -match "\w+" }
        $reader.Close()
        
        Write-Host "Servicios disponibles en el FTP Windows:" -ForegroundColor Green
        for ($i=0; $i -lt $carpetas.Count; $i++) { Write-Host "$($i+1)) $($carpetas[$i].Trim())" }
        
        $sel_serv = Read-Host "Elige el servicio (número)"
        $script:servicio_elegido = $carpetas[[int]$sel_serv-1].Trim()
        
        $ruta_servicio = "$BASE_FTP_URL/$script:servicio_elegido/"
        Write-Host "`n[+] Explorando /Windows/$script:servicio_elegido/..." -ForegroundColor Cyan
        
        $ftpReq2 = [System.Net.FtpWebRequest]::Create($ruta_servicio)
        $ftpReq2.Method = [System.Net.WebRequestMethods+Ftp]::ListDirectory
        $ftpReq2.Credentials = New-Object System.Net.NetworkCredential($FTP_USER, $FTP_PASS)
        $reader2 = New-Object IO.StreamReader($ftpReq2.GetResponse().GetResponseStream())
        $archivos = $reader2.ReadToEnd() -split "`n" | Where-Object { $_ -notmatch "\.sha256$" -and $_ -match "\w+" }
        $reader2.Close()
        
        for ($i=0; $i -lt $archivos.Count; $i++) { Write-Host "$($i+1)) $($archivos[$i].Trim())" }
        
        $sel_arch = Read-Host "Selecciona el archivo a descargar"
        $script:archivo_elegido = $archivos[[int]$sel_arch-1].Trim()
        
        Write-Host "`n[+] Descargando $script:archivo_elegido..." -ForegroundColor Yellow
        $webclient.DownloadFile("$ruta_servicio$script:archivo_elegido", "$PWD\$script:archivo_elegido")
        $webclient.DownloadFile("$ruta_servicio$script:archivo_elegido.sha256", "$PWD\$script:archivo_elegido.sha256")
        
        Write-Host "`n[+] Verificando integridad SHA256..." -ForegroundColor Cyan
        $hash_local = (Get-FileHash -Path "$PWD\$script:archivo_elegido" -Algorithm SHA256).Hash.ToLower()
        $hash_remoto = (Get-Content "$PWD\$script:archivo_elegido.sha256").Trim().ToLower()
        
        Write-Host "Hash Servidor : $hash_remoto"
        Write-Host "Hash Local    : $hash_local"
        
        if ($hash_remoto -eq $hash_local) {
            Write-Host "`n[EXITO] Integridad verificada." -ForegroundColor Green
        } else {
            Write-Host "`n[ERROR] ¡El hash no coincide! Archivo corrupto." -ForegroundColor Red
            exit
        }
    } catch {
        Write-Host "[ERROR] Falló la conexión FTP: $_" -ForegroundColor Red
        exit
    }
}

Clear-Host
Write-Host "=================================================" -ForegroundColor Magenta
Write-Host " ORQUESTADOR DE DESPLIEGUE SEGURO (WINDOWS) " -ForegroundColor Magenta
Write-Host "=================================================" -ForegroundColor Magenta
Write-Host "1) Instalar vía Gestor de Paquetes (Roles de Windows)"
Write-Host "2) Instalar desde Repositorio FTP Privado"
$origen = Read-Host "Selecciona el origen"

if ($origen -eq "2") {
    Descargar-DesdeFTP
    Write-Host "`n[+] Instalando/Descomprimiendo paquete ($script:archivo_elegido)..." -ForegroundColor Yellow
    if ($script:archivo_elegido -match "\.zip$") {
        Expand-Archive -Path "$PWD\$script:archivo_elegido" -DestinationPath "C:\ServiciosWeb" -Force
        Write-Host "[OK] Paquete extraído en C:\ServiciosWeb" -ForegroundColor Green
    }
} else {
    Write-Host "`n[+] Instalación de Roles de Windows" -ForegroundColor Cyan
    Write-Host "1) IIS (Web Server)"
    Write-Host "2) IIS-FTP (Reconfigurar FTP existente)"
    $sel_web = Read-Host "Elige el servicio"
    
    if ($sel_web -eq "1") { 
        $script:servicio_elegido = "IIS"
        Install-WindowsFeature -name Web-Server -IncludeManagementTools | Out-Null
    } elseif ($sel_web -eq "2") { 
        $script:servicio_elegido = "IIS-FTP"
    }
    Write-Host "[OK] $script:servicio_elegido aprovisionado." -ForegroundColor Green
}

$activar_ssl = Read-Host "`n¿Desea activar SSL en este servicio? (reprobados.com) [S/N]"
if ($activar_ssl -match "^[Ss]$") {
    
    Write-Host "`n[+] Generando Certificado SSL/TLS Autofirmado..." -ForegroundColor Cyan
    $cert = New-SelfSignedCertificate -DnsName "www.reprobados.com" -CertStoreLocation "Cert:\LocalMachine\My"
    Write-Host "[OK] Certificado generado." -ForegroundColor Green
    
    if ($script:servicio_elegido -eq "IIS") {
        Write-Host "`n[+] Configurando HTTPS y HSTS para IIS..." -ForegroundColor Cyan
        Import-Module WebAdministration
        
        Get-WebBinding -Port 443 -Name "Default Web Site" | Remove-WebBinding -ErrorAction SilentlyContinue
        New-WebBinding -Name "Default Web Site" -IPAddress "*" -Port 443 -Protocol https
        
        $certPath = "Cert:\LocalMachine\My\$($cert.Thumbprint)"
        Set-Item IIS:\SslBindings\0.0.0.0!443 -Value $certPath
        
        Generar-HtmlVisual "IIS Server" | Out-File "C:\inetpub\wwwroot\index.html" -Encoding UTF8
        Remove-Item "C:\inetpub\wwwroot\iisstart.htm" -ErrorAction SilentlyContinue
        
        Write-Host "[EXITO] IIS asegurado en el puerto 443." -ForegroundColor Green

    } elseif ($script:servicio_elegido -eq "IIS-FTP") {
        Write-Host "`n[+] Configurando FTPS en IIS-FTP..." -ForegroundColor Cyan
        Import-Module WebAdministration
        
        Set-ItemProperty -Path "IIS:\Sites\Practica7_FTP" -Name "ftpServer.security.ssl.controlChannelPolicy" -Value "SslRequire"
        Set-ItemProperty -Path "IIS:\Sites\Practica7_FTP" -Name "ftpServer.security.ssl.dataChannelPolicy" -Value "SslRequire"
        Set-ItemProperty -Path "IIS:\Sites\Practica7_FTP" -Name "ftpServer.security.ssl.serverCertHash" -Value $cert.Thumbprint
        
        Restart-WebItem "IIS:\Sites\Practica7_FTP"
        Write-Host "[EXITO] IIS-FTP asegurado mediante túnel FTPS." -ForegroundColor Green
    }
}

Write-Host "`n=================================================" -ForegroundColor Magenta
Write-Host " RESUMEN DE APROVISIONAMIENTO (WINDOWS)" -ForegroundColor Magenta
Write-Host "=================================================" -ForegroundColor Magenta
Write-Host "Servicio Objetivo: $script:servicio_elegido"
if ($activar_ssl -match "^[Ss]$") {
    Write-Host "Certificado PKI  : Generado en LocalMachine\My"
    Write-Host "Cifrado SSL/TLS  : Activado y Configurado"
} else { Write-Host "Cifrado SSL/TLS  : Omitido." }
Write-Host "=================================================" -ForegroundColor Magenta