#!/usr/bin/env bash
set -uo pipefail

DISK_THRESHOLD="${DISK_THRESHOLD:-80}"
MEM_THRESHOLD="${MEM_THRESHOLD:-80}"
CPU_THRESHOLD="${CPU_THRESHOLD:-80}"
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1/health}"
LOG_FILE="${LOG_FILE:-/opt/webapp/logs/health.log}"

mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || {
    echo "ERROR: Cannot create log directory for $LOG_FILE" >&2
    exit 1
}

timestamp() { date "+%Y-%m-%d %H:%M:%S"; }

log_msg() {
    local line="[$(timestamp)] [$1] $2"
    echo "$line" | tee -a "$LOG_FILE"
}

get_cpu_usage() {
    local user nice system idle iowait irq softirq steal
    local total1 idle1 total2 idle2 diff_total diff_idle
    read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
    total1=$((user + nice + system + idle + iowait + irq + softirq + steal))
    idle1=$((idle + iowait))
    sleep 1
    read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
    total2=$((user + nice + system + idle + iowait + irq + softirq + steal))
    idle2=$((idle + iowait))
    diff_total=$((total2 - total1))
    diff_idle=$((idle2 - idle1))
    if [ "$diff_total" -le 0 ]; then echo 0; else echo $(( (100 * (diff_total - diff_idle)) / diff_total )); fi
}

status_code=0

disk_usage=$(df -P / | awk 'NR==2 {gsub("%",""); print $5}')
if [ "$disk_usage" -ge "$DISK_THRESHOLD" ]; then
    log_msg "WARNING" "Disk usage is high: ${disk_usage}% (threshold: ${DISK_THRESHOLD}%)"
    status_code=1
else
    log_msg "OK" "Disk usage: ${disk_usage}%"
fi

mem_usage=$(free | awk '/^Mem:/ {printf "%.0f", ($3/$2)*100}')
if [ "$mem_usage" -ge "$MEM_THRESHOLD" ]; then
    log_msg "WARNING" "Memory usage is high: ${mem_usage}% (threshold: ${MEM_THRESHOLD}%)"
    status_code=1
else
    log_msg "OK" "Memory usage: ${mem_usage}%"
fi

cpu_usage=$(get_cpu_usage)
if [ "$cpu_usage" -ge "$CPU_THRESHOLD" ]; then
    log_msg "WARNING" "CPU usage is high: ${cpu_usage}% (threshold: ${CPU_THRESHOLD}%)"
    status_code=1
else
    log_msg "OK" "CPU usage: ${cpu_usage}%"
fi

http_status=$(curl -sS -o /dev/null -w "%{http_code}" --max-time 5 "$HEALTH_URL" 2>/dev/null || echo "000")
if [ "$http_status" != "200" ]; then
    log_msg "WARNING" "Health endpoint $HEALTH_URL failed (HTTP status: ${http_status})"
    status_code=1
else
    log_msg "OK" "Health endpoint $HEALTH_URL responded with HTTP 200"
fi

exit "$status_code"
