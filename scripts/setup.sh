#!/usr/bin/env bash
set -euo pipefail

trap 'echo "[ERROR] Setup failed on line $LINENO. Check the output above." >&2' ERR

if [ "$EUID" -ne 0 ]; then
    echo "[ERROR] Please run this script with sudo: sudo ./scripts/setup.sh" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
APP_DIR="/opt/webapp"
SERVICE_USER="webapp"

echo "==> 1. Installing required packages on Fedora..."
dnf install -y python3 python3-pip nginx firewalld cronie curl bind-utils iproute openssh-server

echo "==> 2. Creating dedicated service user ($SERVICE_USER)..."
if ! id -u "$SERVICE_USER" &>/dev/null; then
    useradd --system --shell /sbin/nologin --home-dir "$APP_DIR" "$SERVICE_USER"
fi

echo "==> 3. Creating directory structure under $APP_DIR..."
mkdir -p "$APP_DIR"/{app,config,logs,scripts}

echo "==> 4. Copying application files, configs, and scripts..."
cp "$REPO_DIR/app/app.py" "$APP_DIR/app/"
cp "$REPO_DIR/app/requirements.txt" "$APP_DIR/app/"
cp "$REPO_DIR/config/app.conf" "$APP_DIR/config/"
cp "$REPO_DIR/scripts/health_check.sh" "$APP_DIR/scripts/"

if [ ! -f "$APP_DIR/config/.env" ]; then
    cp "$REPO_DIR/config/.env.example" "$APP_DIR/config/.env"
fi

echo "==> 5. Setting up Python virtual environment..."
if [ ! -d "$APP_DIR/venv" ]; then
    python3 -m venv "$APP_DIR/venv"
fi
"$APP_DIR/venv/bin/pip" install --quiet --upgrade pip
"$APP_DIR/venv/bin/pip" install --quiet -r "$APP_DIR/app/requirements.txt"

echo "==> 6. Applying ownership and permissions..."
chown -R root:"$SERVICE_USER" "$APP_DIR"
chown -R "$SERVICE_USER":"$SERVICE_USER" "$APP_DIR/logs"
chmod 750 "$APP_DIR" "$APP_DIR/app" "$APP_DIR/config" "$APP_DIR/logs" "$APP_DIR/scripts"
chmod 640 "$APP_DIR/config/.env" "$APP_DIR/config/app.conf"
chmod 750 "$APP_DIR/scripts/health_check.sh"

echo "==> 7. Configuring systemd service..."
cp "$REPO_DIR/config/webapp.service" /etc/systemd/system/webapp.service
chmod 644 /etc/systemd/system/webapp.service
systemctl daemon-reload
systemctl enable webapp.service
systemctl restart webapp.service

echo "==> 8. Configuring Nginx reverse proxy and SELinux..."
if [ ! -f /etc/nginx/nginx.conf.orig ]; then
    cp /etc/nginx/nginx.conf /etc/nginx/nginx.conf.orig
fi
cp "$REPO_DIR/config/nginx.conf" /etc/nginx/nginx.conf
cp "$REPO_DIR/config/webapp.conf" /etc/nginx/conf.d/webapp.conf
chmod 644 /etc/nginx/nginx.conf /etc/nginx/conf.d/webapp.conf

if command -v restorecon &>/dev/null; then
    restorecon -R "$APP_DIR" /etc/nginx /etc/systemd/system/webapp.service || true
fi

if command -v selinuxenabled &>/dev/null && selinuxenabled; then
    setsebool -P httpd_can_network_connect 1
fi

nginx -t
systemctl enable nginx
systemctl restart nginx

echo "==> 9. Configuring firewalld (SSH, HTTP, HTTPS only)..."
systemctl enable --now firewalld
for svc in $(firewall-cmd --permanent --list-services || true); do
    if [[ "$svc" != "ssh" && "$svc" != "http" && "$svc" != "https" ]]; then
        firewall-cmd --permanent --remove-service="$svc" >/dev/null || true
    fi
done
for svc in ssh http https; do
    firewall-cmd --permanent --add-service="$svc" >/dev/null
done
for port in $(firewall-cmd --permanent --list-ports || true); do
    firewall-cmd --permanent --remove-port="$port" >/dev/null || true
done
firewall-cmd --reload >/dev/null

echo "==> 10. Scheduling automated health check every 5 minutes..."
systemctl enable --now crond
cat <<'CRONEOF' > /etc/cron.d/webapp-health
*/5 * * * * root /opt/webapp/scripts/health_check.sh >/dev/null 2>&1
CRONEOF
chmod 644 /etc/cron.d/webapp-health

echo "==> 11. Verifying live deployment..."
sleep 2
if curl -sf http://127.0.0.1/health >/dev/null; then
    echo "[SUCCESS] Deployment complete! App responded at http://127.0.0.1/health"
else
    echo "[ERROR] Deployment finished, but /health check failed." >&2
    exit 1
fi
