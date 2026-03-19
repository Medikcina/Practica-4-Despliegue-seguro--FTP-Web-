#!/bin/bash

# ==========================================
# GESTOR AUTOMATIZADO VSFTPD
# ==========================================

instalar_vsftpd() {
    echo -e "\n--- INSTALANDO Y CONFIGURANDO VSFTPD ---"
    apt-get update > /dev/null 2>&1
    apt-get install -y vsftpd > /dev/null 2>&1

    # Crear grupos
    groupadd -f reprobados
    groupadd -f recursadores

    # Crear estructura base oculta (la real)
    mkdir -p /srv/ftp_real/{general,reprobados,recursadores}
    
    # Permisos de la estructura base
    chmod 777 /srv/ftp_real/general
    chgrp reprobados /srv/ftp_real/reprobados
    chmod 770 /srv/ftp_real/reprobados
    chgrp recursadores /srv/ftp_real/recursadores
    chmod 770 /srv/ftp_real/recursadores

    # Configurar el acceso anónimo
    mkdir -p /srv/ftp_anon/general
    # Montamos la carpeta general real en la vista del anónimo
    if ! mountpoint -q /srv/ftp_anon/general; then
        mount --bind /srv/ftp_real/general /srv/ftp_anon/general
    fi
    chown root:root /srv/ftp_anon
    chmod 755 /srv/ftp_anon

    # Configurar vsftpd.conf
    cp /etc/vsftpd.conf /etc/vsftpd.conf.bak
    cat > /etc/vsftpd.conf <<EOF
listen=NO
listen_ipv6=YES
anonymous_enable=YES
anon_root=/srv/ftp_anon
local_enable=YES
write_enable=YES
local_umask=022
dirmessage_enable=YES
use_localtime=YES
xferlog_enable=YES
connect_from_port_20=YES
chroot_local_user=YES
allow_writeable_chroot=YES
secure_chroot_dir=/var/run/vsftpd/empty
pam_service_name=vsftpd
rsa_cert_file=/etc/ssl/certs/ssl-cert-snakeoil.pem
rsa_private_key_file=/etc/ssl/private/ssl-cert-snakeoil.key
ssl_enable=NO
pasv_min_port=40000
pasv_max_port=50000
EOF

# Permitir acceso FTP a usuarios sin shell de consola
    if ! grep -q "/usr/sbin/nologin" /etc/shells; then
        echo "/usr/sbin/nologin" >> /etc/shells
    fi

    systemctl restart vsftpd
    echo "Servicio vsftpd configurado e iniciado."
}

gestionar_usuarios() {
    read -p "¿Cuántos usuarios deseas crear/gestionar? " num_users
    for (( i=1; i<=num_users; i++ )); do
        echo -e "\n--- Usuario $i ---"
        read -p "Nombre de usuario: " usr
        read -s -p "Contraseña: " pass
        echo "" # Salto de línea estético
        read -p "Grupo (ej. reprobados o recursadores): " grp

        # Si el grupo que escribes no existe, lo crea automáticamente para evitar errores
        if ! getent group "$grp" > /dev/null; then
            groupadd -f "$grp"
        fi

        # Crear usuario si no existe, o actualizarlo si ya existe
        if ! id "$usr" &>/dev/null; then
            useradd -m -s /usr/sbin/nologin -G "$grp" "$usr"
            echo "$usr:$pass" | chpasswd
            echo "Usuario $usr creado en el grupo $grp."
        else
            echo "El usuario ya existe. Actualizando grupo y contraseña..."
            usermod -g "$grp" "$usr"
            echo "$usr:$pass" | chpasswd
            # Desmontar grupos viejos por si lo cambiaste de grupo
            umount /home/$usr/ftp_root/* 2>/dev/null
        fi

        # --- ESTRUCTURA GARANTIZADA DE LA JAULA ---
        # 1. Crear directorios explícitamente uno por uno
        mkdir -p "/home/$usr/ftp_root/general"
        mkdir -p "/home/$usr/ftp_root/$grp"
        mkdir -p "/home/$usr/ftp_root/$usr" # <--- LA CARPETA PERSONAL GARANTIZADA
        
        # 2. Permisos estrictos de vsftpd para la raíz de la jaula
        chown root:root "/home/$usr/ftp_root"
        chmod 755 "/home/$usr/ftp_root"

        # 3. Permisos para que el usuario sea el dueño absoluto de su propia carpeta
        chown "$usr:$grp" "/home/$usr/ftp_root/$usr"
        chmod 700 "/home/$usr/ftp_root/$usr"

        # 4. Montar de forma segura (verifica si ya estaba montado para no duplicar)
        if ! mountpoint -q "/home/$usr/ftp_root/general"; then
            mount --bind /srv/ftp_real/general "/home/$usr/ftp_root/general"
        fi
        if ! mountpoint -q "/home/$usr/ftp_root/$grp"; then
            mount --bind /srv/ftp_real/$grp "/home/$usr/ftp_root/$grp"
        fi
        
        # Hacer que vsftpd aterrice al usuario dentro de su jaula
        usermod -d "/home/$usr/ftp_root" "$usr"
        
        echo "Estructura configurada exitosamente: general, $grp y $usr."
    done
}
preparar_repositorio_p7() {
    echo -e "\n--- CONSTRUYENDO REPOSITORIO AUTOMATIZADO (PRÁCTICA 7) ---"
    
    REPO_DIR="/srv/ftp_real/general/http"
    
    echo "Creando árbol de directorios para Linux y Windows..."
    mkdir -p "$REPO_DIR/Linux/"{Apache,Nginx,Tomcat}
    mkdir -p "$REPO_DIR/Windows/"{IIS,Apache,Nginx,Tomcat}

    # --- APACHE ---
    echo "Aprovisionando binario de Apache2 (Linux)..."
    cd "$REPO_DIR/Linux/Apache" || exit
    rm -f *.deb *.sha256 # Limpieza previa
    apt-get download apache2 > /dev/null 2>&1
    mv apache2*.deb apache_2.4.deb
    sha256sum apache_2.4.deb > apache_2.4.deb.sha256

    # --- NGINX ---
    echo "Aprovisionando binario de Nginx (Linux)..."
    cd "$REPO_DIR/Linux/Nginx" || exit
    rm -f *.deb *.sha256 # Limpieza previa
    apt-get download nginx > /dev/null 2>&1
    mv nginx*.deb nginx_1.22.deb
    sha256sum nginx_1.22.deb > nginx_1.22.deb.sha256

    # --- TOMCAT ---
    echo "Aprovisionando binario de Tomcat (Linux)..."
    cd "$REPO_DIR/Linux/Tomcat" || exit
    rm -f *.deb *.sha256 # Limpieza previa
    # Intenta bajar el 9, si falla (como en tu Debian), baja el 10 automáticamente
    apt-get download tomcat9 > /dev/null 2>&1 || apt-get download tomcat10 > /dev/null 2>&1
    mv tomcat*.deb tomcat.deb
    sha256sum tomcat.deb > tomcat.deb.sha256

    chmod -R 755 "$REPO_DIR"
    
    echo -e "\n[OK] Repositorio dinámico limpiado, creado y poblado con éxito."
    echo "Evidencia del árbol generado:"
    ls -R "$REPO_DIR/Linux"
}
# --- MENU PRINCIPAL ---
while true; do
    echo -e "\n============================="
    echo " MENU FTP LINUX (VSFTPD)"
    echo "============================="
    echo "1) Instalar y Preparar Entorno"
    echo "2) Gestionar Usuarios (Crear/Cambiar Grupo)"
    echo "3) Generar Repositorio Automático (Práctica 7)"
    echo "4) Salir"
    read -p "Opción: " opc

    case $opc in
        1) instalar_vsftpd ;;
        2) gestionar_usuarios ;;
        3) preparar_repositorio_p7 ;;
        4) break ;;
        *) echo "Opción inválida." ;;
    esac
done