#!/bin/bash
# =========================================================
# ORQUESTADOR HÍBRIDO Y PKI - LINUX (Práctica 7)
# Dominio: reprobados.com
# =========================================================

# ==========================================
# VERIFICACIÓN DE PRIVILEGIOS
# ==========================================
if [[ $EUID -ne 0 ]]; then
   echo -e "\n[ERROR CRÍTICO] Este script debe ejecutarse como root. Usa: sudo ./orquestador.sh"
   exit 1
fi

# Credenciales de tu repositorio FTP local
FTP_IP="192.168.56.113" 
FTP_USER="medina"
FTP_PASS="1234" 
# Ruta corregida 
BASE_FTP_URL="ftp://$FTP_IP/ftp_root/general/http/Linux"

# ==========================================
# 1. GENERACIÓN DE CERTIFICADOS
# ==========================================
generar_ssl() {
    echo -e "\n[+] Generando Certificado SSL/TLS Autofirmado para reprobados.com..."
    mkdir -p /etc/ssl/private /etc/ssl/certs
    
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
        -keyout /etc/ssl/private/reprobados.key \
        -out /etc/ssl/certs/reprobados.crt \
        -subj "/C=MX/ST=Sinaloa/L=Los Mochis/O=UAS/OU=Ingenieria de Software/CN=www.reprobados.com" >/dev/null 2>&1
        
    echo "[OK] Certificado y llave generados exitosamente en /etc/ssl/"
}

# ==========================================
# PLANTILLA HTML VISUAL (NUEVO)
# ==========================================
# Esta función genera un HTML moderno con CSS embebido
generar_html_visual() {
    LOCAL_SERVICE=$1 # Recibe Apache, Nginx o Tomcat
    cat <<EOF
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Servidor Seguro - $LOCAL_SERVICE</title>
    <style>
        body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #e9ecef; display: flex; justify-content: center; align-items: center; height: 100vh; margin: 0; color: #495057; }
        .container { background-color: #ffffff; padding: 50px; border-radius: 15px; box-shadow: 0 10px 25px rgba(0,0,0,0.1); text-align: center; max-width: 500px; width: 90%; border-top: 6px solid #28a745; }
        .icon { font-size: 4em; color: #28a745; margin-bottom: 15px; }
        h1 { font-size: 2.2em; margin-top: 0; color: #212529; }
        p { font-size: 1.1em; line-height: 1.6; }
        .highlight { font-weight: bold; color: #007bff; }
        .footer { margin-top: 30px; font-size: 0.85em; color: #6c757d; border-top: 1px solid #dee2e6; padding-top: 15px; }
    </style>
</head>
<body>
    <div class="container">
        <div class="icon">🔒</div>
        <h1>¡Conexión Exitosa!</h1>
        <p>Se ha verificado la seguridad del canal.</p>
        <p>Estás visualizando la página predeterminada del servidor web <span class="highlight">$LOCAL_SERVICE</span>.</p>
        <div class="footer">
            Dominio: reprobados.com | Puerto: 443 (HTTPS) <br>
            Cifrado SSL/TLS activado correctamente.
        </div>
    </div>
</body>
</html>
EOF
}

# ==========================================
# EL CADENERO DE PUERTOS (Versión Agresiva)
# ==========================================
liberar_puertos() {
    echo -e "\n[*] Liberando puertos 80 y 443 (Asesinando competencia)..."
    systemctl stop apache2 nginx tomcat9 tomcat10 >/dev/null 2>&1
    fuser -k 80/tcp >/dev/null 2>&1
    fuser -k 443/tcp >/dev/null 2>&1
}

# ==========================================
# 2. CLIENTE FTP DINÁMICO Y VALIDACIÓN HASH
# ==========================================
descargar_desde_ftp() {
    echo -e "\n[+] Conectando al Repositorio FTP Privado ($FTP_IP)..."
    
    echo "Servicios disponibles en el repositorio para Linux:"
    servicios=$(curl -s -l -u "$FTP_USER:$FTP_PASS" "$BASE_FTP_URL/")
    
    if [ -z "$servicios" ]; then
        echo "[ERROR] No se pudo conectar al FTP o la ruta está vacía."
        exit 1
    fi

    servicios_arr=($servicios)
    for i in "${!servicios_arr[@]}"; do
        echo "$((i+1))) ${servicios_arr[$i]}"
    done

    read -p "Elige el servicio a explorar: " sel_serv
    servicio_elegido="${servicios_arr[$((sel_serv-1))]}"
    
    ruta_servicio="$BASE_FTP_URL/$servicio_elegido/"
    echo -e "\n[+] Explorando /Linux/$servicio_elegido/..."
    archivos=$(curl -s -l -u "$FTP_USER:$FTP_PASS" "$ruta_servicio" | grep -v '\.sha256$')
    
    archivos_arr=($archivos)
    for i in "${!archivos_arr[@]}"; do
        echo "$((i+1))) ${archivos_arr[$i]}"
    done

    read -p "Selecciona el instalador a descargar: " sel_arch
    archivo_elegido="${archivos_arr[$((sel_arch-1))]}"
    
    echo -e "\n[+] Descargando $archivo_elegido..."
    curl -s -u "$FTP_USER:$FTP_PASS" -O "$ruta_servicio$archivo_elegido"
    
    echo "[+] Descargando firma de integridad ($archivo_elegido.sha256)..."
    curl -s -u "$FTP_USER:$FTP_PASS" -O "$ruta_servicio$archivo_elegido.sha256"

    echo -e "\n[+] Verificando integridad del archivo..."
    hash_remoto=$(cat "$archivo_elegido.sha256" | awk '{print $1}')
    hash_local=$(sha256sum "$archivo_elegido" | awk '{print $1}')

    echo "Hash Servidor : $hash_remoto"
    echo "Hash Local    : $hash_local"

    if [ "$hash_remoto" == "$hash_local" ]; then
        echo -e "\n[EXITO] Integridad verificada. El archivo no está corrupto."
        
        # Estandarizar el nombre del servicio para que el SSL funcione correctamente
        case ${servicio_elegido,,} in
            apache*) servicio_elegido="Apache" ;;
            nginx*)  servicio_elegido="Nginx" ;;
            tomcat*) servicio_elegido="Tomcat" ;;
            vsftpd*) servicio_elegido="Vsftpd" ;;
        esac
        return 0
    else
        echo -e "\n[ALERTA CRÍTICA] ¡El hash no coincide! El archivo está corrupto."
        rm -f "$archivo_elegido" "$archivo_elegido.sha256"
        exit 1
    fi
}

# ==========================================
# MENÚ PRINCIPAL
# ==========================================
clear
echo "================================================="
echo " ORQUESTADOR DE DESPLIEGUE SEGURO (PRÁCTICA 7) "
echo "================================================="
echo "1) Instalar desde Repositorio Web (APT/Oficial)"
echo "2) Instalar desde Repositorio FTP (Privado)"
read -p "Selecciona el origen de instalación: " origen

if [ "$origen" == "2" ]; then
    descargar_desde_ftp
    echo -e "\n[+] Instalando paquete validado ($archivo_elegido)..."
    dpkg -i "$archivo_elegido" >/dev/null 2>&1 || apt-get install -f -y >/dev/null 2>&1
else
    echo -e "\n[+] Instalación vía Repositorio Web (APT Oficial)"
    echo "1) Apache"
    echo "2) Nginx"
    echo "3) Tomcat"
    echo "4) Vsftpd (Servidor FTP)"
    read -p "Elige el servicio a configurar/asegurar: " sel_web

    case $sel_web in
        1) servicio_elegido="Apache"; apt-get install -y apache2 >/dev/null 2>&1 ;;
        2) servicio_elegido="Nginx"; apt-get install -y nginx >/dev/null 2>&1 ;;
        3) servicio_elegido="Tomcat"; apt-get install -y tomcat9 >/dev/null 2>&1 || apt-get install -y tomcat10 >/dev/null 2>&1 ;;
        4) servicio_elegido="Vsftpd"; apt-get install -y vsftpd >/dev/null 2>&1 ;;
        *) echo "[ERROR] Opción inválida"; exit 1 ;;
    esac
    echo "[OK] $servicio_elegido verificado/instalado desde la Web."
fi

echo ""
read -p "¿Desea activar SSL en este servicio? (reprobados.com) [S/N]: " activar_ssl
if [[ "$activar_ssl" =~ ^[Ss]$ ]]; then
    generar_ssl
    
    if [ "$servicio_elegido" == "Apache" ]; then
        echo -e "\n[+] Configurando VirtualHost SSL y HSTS para Apache..."
        
        # --- PÁGINA PERSONALIZADA APACHE (ACTUALIZADA) ---
        generar_html_visual "Apache" > /var/www/html/index.html
        
        a2enmod ssl headers rewrite >/dev/null 2>&1
        cat > /etc/apache2/sites-available/reprobados.conf <<EOF
<VirtualHost *:80>
    ServerName www.reprobados.com
    Redirect permanent / https://www.reprobados.com/
</VirtualHost>
<VirtualHost *:443>
    ServerName www.reprobados.com
    DocumentRoot /var/www/html
    SSLEngine on
    SSLCertificateFile /etc/ssl/certs/reprobados.crt
    SSLCertificateKeyFile /etc/ssl/private/reprobados.key
    Header always set Strict-Transport-Security "max-age=31536000; includeSubDomains"
</VirtualHost>
EOF
        a2ensite reprobados.conf >/dev/null 2>&1
        a2dissite 000-default.conf >/dev/null 2>&1

        liberar_puertos
        systemctl restart apache2
        echo "[EXITO] Apache asegurado en el puerto 443 con HSTS y nuevo diseño."

    elif [ "$servicio_elegido" == "Nginx" ]; then
        echo -e "\n[+] Configurando Server Block SSL y HSTS para Nginx..."
        
        # --- PÁGINA PERSONALIZADA NGINX (ACTUALIZADA) ---
        generar_html_visual "Nginx" > /var/www/html/index.html
        
        cat > /etc/nginx/sites-available/default <<EOF
server {
    listen 80 default_server;
    server_name www.reprobados.com;
    return 301 https://\$host\$request_uri;
}
server {
    listen 443 ssl default_server;
    server_name www.reprobados.com;
    root /var/www/html;
    ssl_certificate /etc/ssl/certs/reprobados.crt;
    ssl_certificate_key /etc/ssl/private/reprobados.key;
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
}
EOF
        liberar_puertos
        systemctl restart nginx
        echo "[EXITO] Nginx asegurado en el puerto 443 con HSTS y nuevo diseño."

    elif [ "$servicio_elegido" == "Tomcat" ]; then
        echo -e "\n[+] Configurando Puerto 443, SSL y HSTS para Tomcat..."
        
        if [ -d "/etc/tomcat10" ]; then TC_VER="tomcat10"; else TC_VER="tomcat9"; fi

        # RESPALDO DE SEGURIDAD PARA TOMCAT
        cp /etc/$TC_VER/server.xml /etc/$TC_VER/server.xml.bak

        # --- PÁGINA PERSONALIZADA TOMCAT (ACTUALIZADA) ---
        mkdir -p /var/lib/$TC_VER/webapps/ROOT
        generar_html_visual "Tomcat" > /var/lib/$TC_VER/webapps/ROOT/index.html

        groupadd -f ssl-cert
        usermod -a -G ssl-cert tomcat
        chown root:ssl-cert /etc/ssl/private/reprobados.key
        chmod 640 /etc/ssl/private/reprobados.key

        apt-get install -y authbind >/dev/null 2>&1
        touch /etc/authbind/byport/443 /etc/authbind/byport/80
        chmod 500 /etc/authbind/byport/443 /etc/authbind/byport/80
        chown tomcat: /etc/authbind/byport/443 /etc/authbind/byport/80
        
        if [ -f "/etc/default/$TC_VER" ]; then
            sed -i 's/#AUTHBIND=no/AUTHBIND=yes/g' /etc/default/$TC_VER
            if ! grep -q "AUTHBIND=yes" /etc/default/$TC_VER; then echo "AUTHBIND=yes" >> /etc/default/$TC_VER; fi
        fi

        sed -i 's/port="8080"/port="80"/g' /etc/$TC_VER/server.xml
        sed -i 's/redirectPort="8443"/redirectPort="443"/g' /etc/$TC_VER/server.xml

        cat <<EOF > /tmp/tomcat_connector.xml
    <Connector port="443" protocol="org.apache.coyote.http11.Http11NioProtocol"
               maxThreads="150" SSLEnabled="true" scheme="https" secure="true" defaultSSLHostConfigName="www.reprobados.com">
        <SSLHostConfig hostName="www.reprobados.com">
            <Certificate certificateFile="/etc/ssl/certs/reprobados.crt"
                         certificateKeyFile="/etc/ssl/private/reprobados.key" type="RSA" />
        </SSLHostConfig>
    </Connector>
EOF
        sed -i '/<\/Service>/d' /etc/$TC_VER/server.xml
        sed -i '/<\/Server>/d' /etc/$TC_VER/server.xml
        cat /tmp/tomcat_connector.xml >> /etc/$TC_VER/server.xml
        echo "</Service>" >> /etc/$TC_VER/server.xml
        echo "</Server>" >> /etc/$TC_VER/server.xml

        liberar_puertos
        systemctl restart $TC_VER
        echo "[EXITO] Tomcat asegurado en el puerto 443 con redirección, HSTS y nuevo diseño."

    elif [ "$servicio_elegido" == "Vsftpd" ]; then
        echo -e "\n[+] Configurando Túnel FTPS para VSFTPD..."
        
        sed -i 's/ssl_enable=NO/ssl_enable=YES/g' /etc/vsftpd.conf
        sed -i 's/rsa_cert_file=.*/rsa_cert_file=\/etc\/ssl\/certs\/reprobados.crt/g' /etc/vsftpd.conf
        sed -i 's/rsa_private_key_file=.*/rsa_private_key_file=\/etc\/ssl\/private\/reprobados.key/g' /etc/vsftpd.conf
        
        if ! grep -q "allow_anon_ssl=NO" /etc/vsftpd.conf; then
            cat >> /etc/vsftpd.conf <<EOF
allow_anon_ssl=NO
force_local_data_ssl=YES
force_local_logins_ssl=YES
ssl_tlsv1=YES
ssl_sslv2=NO
ssl_sslv3=NO
require_ssl_reuse=NO
ssl_ciphers=HIGH
EOF
        fi
        
        systemctl restart vsftpd
        echo "[EXITO] Servidor FTP asegurado mediante túnel FTPS."
    fi
fi

# ==========================================
# RESUMEN AUTOMATIZADO (REQUERIDO EN RÚBRICA)
# ==========================================
echo -e "\n================================================="
echo " RESUMEN DE APROVISIONAMIENTO"
echo "================================================="
echo "Servicio Objetivo: $servicio_elegido"
if [[ "$activar_ssl" =~ ^[Ss]$ ]]; then
    echo "Certificado PKI  : Generado (reprobados.com)"
    echo "Cifrado SSL/TLS  : Activado y Configurado"
    if [ "$servicio_elegido" == "Vsftpd" ]; then
        echo "Canal Seguro     : Túnel FTPS (Control y Datos)"
    else
        echo "Puertos Web      : 80 (Redirección), 443 (Cifrado)"
        echo "Política HSTS    : Inyectada (31536000 segundos)"
    fi
else
    echo "Cifrado SSL/TLS  : Omitido por el usuario."
fi
echo "================================================="