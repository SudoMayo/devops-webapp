# DevOps WebApp Deployment (Fedora Linux)

Production-ready deployment setup for a Python Flask web application running on Fedora Linux behind an Nginx reverse proxy, hardened with SSH key authentication and `firewalld`, monitored via a shell script, and automated for single-command reproduction.

## Architecture

```text
[Client / Browser]
        |  HTTP (Port 80)
        v
+--------------------------------------------------------+
| Fedora Linux Server                                    |
|                                                        |
|  [firewalld: allows 22, 80, 443 only]                  |
|        |                                               |
|        v                                               |
|  [Nginx Reverse Proxy :80] --(SELinux permitted)-->    |
|        |  proxy_pass 127.0.0.1:8000                    |
|        v                                               |
|  [Gunicorn + Flask App :8000]  (systemd: webapp.service|
|        |                        user: webapp)          |
|        +-- reads config/app.conf & config/.env         |
|                                                        |
|  [cron (5 min)] -> scripts/health_check.sh             |
|                    -> logs to /opt/webapp/logs/health.log
+--------------------------------------------------------+
```

## Repository Layout

- `app/` — Flask application (`app.py`) with `/` and `/health` routes, plus `requirements.txt`.
- `config/` — External app config (`app.conf`), `.env.example`, `webapp.service`, Nginx configs, and OpenSSH hardening drop-in.
- `scripts/` — `setup.sh` (full Fedora VM provisioning) and `health_check.sh` (resource and endpoint monitor).
- `docs/` — Troubleshooting log (`troubleshooting.md`) and Git merge conflict walkthrough (`merge-conflict.md`).

## Quick Setup (Fresh Fedora VM)

1. Clone the repository:
   ```bash
   git clone [https://github.com/SudoMayo/devops-webapp.git](https://github.com/SudoMayo/devops-webapp.git)
   cd devops-webapp
   ```
2. Run the automated provisioning script:
   ```bash
   chmod +x scripts/setup.sh scripts/health_check.sh
   sudo ./scripts/setup.sh
   ```
3. Verify endpoints:
   ```bash
   curl -i http://localhost/
   curl -i http://localhost/health
   ```
4. Harden SSH after verifying SSH key login works:
   ```bash
   sudo cp config/01-ssh-hardening.conf /etc/ssh/sshd_config.d/
   sudo sshd -t && sudo systemctl reload sshd
   ```

## Operations

- **Provision server:** `sudo ./scripts/setup.sh`
- **Check service status:** `sudo systemctl status webapp.service nginx`
- **View app logs:** `tail -f /opt/webapp/logs/app.log /opt/webapp/logs/error.log`
- **Run health check manually:** `sudo /opt/webapp/scripts/health_check.sh`
- **View health log:** `tail -n 20 /opt/webapp/logs/health.log`
