#!/usr/bin/env bash
# Instala GLPI (mesa de ayuda) en Debian 13 o Ubuntu 24.04. Correr como root.
#   bash instalar-glpi.sh            instala GLPI
#   bash instalar-glpi.sh --dominio  confia en el certificado del DC para entrar con usuarios de AD
set -euo pipefail
VERSION="${GLPI_VERSION:-12.0.3}"
DC=dc01.lab.internal
[ "$(id -u)" -eq 0 ] || { echo "Correlo como root."; exit 1; }

if [ "${1:-}" = "--dominio" ]; then
    # El DC usa un certificado propio: compara la huella con la que muestra 07-conectar-glpi.ps1
    crt=/usr/local/share/ca-certificates/dc01.crt
    openssl s_client -connect "$DC:636" -servername "$DC" </dev/null 2>/dev/null | openssl x509 > "$crt"
    echo "Huella del certificado de $DC:"
    openssl x509 -in "$crt" -noout -fingerprint -sha1
    read -rp "Coincide con la del servidor? (s/n) " r
    [ "$r" = "s" ] || { rm -f "$crt"; echo "Cancelado."; exit 1; }
    update-ca-certificates >/dev/null
    grep -q '^TLS_CACERT' /etc/ldap/ldap.conf || echo 'TLS_CACERT /etc/ssl/certs/ca-certificates.crt' >> /etc/ldap/ldap.conf
    systemctl restart apache2
    echo "Listo. En GLPI usa el servidor ldaps://$DC y el puerto 636."
    exit 0
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -yq apache2 libapache2-mod-php mariadb-server curl openssl ca-certificates libldap-common \
    php-cli php-mysql php-curl php-gd php-intl php-mbstring php-xml php-bcmath php-zip php-bz2 php-ldap

if [ ! -d /var/www/glpi ]; then
    curl -fL --retry 3 -o /tmp/glpi.tgz \
        "https://github.com/glpi-project/glpi/releases/download/$VERSION/glpi-$VERSION.tgz"
    tar -xzf /tmp/glpi.tgz -C /var/www && rm /tmp/glpi.tgz
fi

chown -R www-data:www-data /var/www/glpi/{files,config,marketplace}

for ini in /etc/php/*/apache2/conf.d; do
    printf 'session.cookie_httponly = On\nsession.cookie_samesite = Lax\nmemory_limit = 256M\n' > "$ini/99-glpi.ini"
done
cat > /etc/apache2/sites-available/glpi.conf <<'CONF'
<VirtualHost *:80>
    ServerName mesa.lab.internal
    DocumentRoot /var/www/glpi/public
    <Directory /var/www/glpi/public>
        Require all granted
        RewriteEngine On
        RewriteCond %{HTTP:Authorization} ^(.+)$
        RewriteRule .* - [E=HTTP_AUTHORIZATION:%{HTTP:Authorization}]
        RewriteCond %{REQUEST_FILENAME} !-f
        RewriteRule ^(.*)$ index.php [QSA,L]
    </Directory>
</VirtualHost>
CONF
a2enmod -q rewrite; a2dissite -q 000-default || true; a2ensite -q glpi

cd /var/www/glpi
if [ ! -f config/config_db.php ]; then
    # La clave de la base se genera sola y queda solo en la configuracion de GLPI
    clave="$(openssl rand -hex 24)"
    mariadb <<SQL
CREATE DATABASE IF NOT EXISTS glpi CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'glpi'@'localhost';
ALTER USER 'glpi'@'localhost' IDENTIFIED BY '$clave';
GRANT ALL PRIVILEGES ON glpi.* TO 'glpi'@'localhost';
SQL
    runuser -u www-data -- php bin/console database:install --no-interaction \
        --db-host=localhost --db-name=glpi --db-user=glpi --db-password="$clave" --default-language=es_AR
fi
service apache2 restart
rm -f install/install.php
echo "GLPI $VERSION listo en http://mesa.lab.internal"
echo "Primer ingreso: usuario glpi, clave glpi. Cambia ya las claves de glpi, tech, normal y post-only."
