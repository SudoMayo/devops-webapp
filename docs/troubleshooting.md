# Incident Troubleshooting Write-Up

## Incident Summary
The backend application (`webapp.service`) was deliberately stopped while Nginx stayed active to simulate a production process crash.

## Diagnosis
1. `curl -i http://127.0.0.1/health` returned `HTTP/1.1 502 Bad Gateway`.
2. `sudo systemctl status nginx` showed Nginx was still active and running.
3. `sudo tail -n 10 /var/log/nginx/webapp_error.log` showed `connect() failed (111: Connection refused)` connecting to upstream `127.0.0.1:8000`.
4. `sudo ss -tulpn | grep 8000` returned empty, and `sudo systemctl status webapp.service` showed `Active: inactive (dead)`.

## Fix & Verification
1. Restarted the service: `sudo systemctl start webapp.service`.
2. Verified port 8000 was listening with `sudo ss -tulpn | grep 8000`.
3. Verified recovery with `curl -i http://127.0.0.1/health` returning `HTTP/1.1 200 OK`.
