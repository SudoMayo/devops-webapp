# Incident Troubleshooting Write-Up

## Incident 1: Deliberate Outage — HTTP 502 Bad Gateway

### Summary
The backend application (`webapp.service`) was deliberately stopped while Nginx stayed active to simulate a production process crash.

### 1. Symptom

    $ sudo systemctl stop webapp.service
    $ curl -i http://127.0.0.1/health
    HTTP/1.1 502 Bad Gateway
    Server: nginx/1.30.9

### 2. Diagnosis
1. **Verified Nginx status:** `sudo systemctl status nginx --no-pager` confirmed `Active: active (running)`, ruling out a reverse proxy crash.
2. **Checked Nginx error log:** `sudo tail -n 5 /var/log/nginx/webapp_error.log` showed:

        2026/12/23 20:05:48 [error] 54125#54125: *13 connect() failed (111: Connection refused) while connecting to upstream, client: 127.0.0.1, server: _, request: "GET /health HTTP/1.1", upstream: "http://127.0.0.1:8000/health", host: "127.0.0.1"

3. **Checked listening sockets:** `sudo ss -tulpn | grep 8000` returned empty, confirming no process was bound to port 8000.
4. **Checked backend service:** `sudo systemctl status webapp.service --no-pager` showed `Active: inactive (dead)` (stopped at `20:05:48`).

### 3. Resolution & Verification
1. Restarted the service: `sudo systemctl start webapp.service`
2. Verified Gunicorn bound to loopback:

        $ sudo ss -tulpn | grep 8000
        tcp   LISTEN 0   2048   127.0.0.1:8000   0.0.0.0:*   users:(("python3",pid=55630,fd=7),("python3",pid=55609,fd=7),("python3",pid=55600,fd=7))

3. Verified recovery through Nginx:

        $ curl -i http://127.0.0.1/health
        HTTP/1.1 200 OK
        {"app":"DevOps-WebApp","status":"healthy","version":"1.0.0"}

---

## Incident 2: Real Fedora Deployment Issue — `status=209/STDOUT`

### Symptom
During the initial run of `scripts/setup.sh`, `webapp.service` entered a restart loop and `/health` returned `502 Bad Gateway`. `journalctl -u webapp.service` logged:

    webapp.service: Failed to set up standard output: Permission denied
    webapp.service: Failed at step STDOUT spawning /opt/webapp/venv/bin/gunicorn: Permission denied
    webapp.service: Main process exited, code=exited, status=209/STDOUT

### Root Cause & Fix
Under Fedora with SELinux enforcing, `systemd` was denied access to open `StandardOutput=append:/opt/webapp/logs/app.log` directly (files under `/opt` typically lack a log SELinux context). Updating `config/webapp.service` to use `StandardOutput=journal` and `StandardError=journal` while letting Gunicorn write its own logs via `--access-logfile` and `--error-logfile` resolved the issue (commit `752e6e5`).
