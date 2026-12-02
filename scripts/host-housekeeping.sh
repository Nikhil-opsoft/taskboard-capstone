#!/usr/bin/env bash
# Host health check and cleanup, run by cron every 15 minutes.
# Logs disk, memory and Docker state; frees space when the disk is over the threshold.
set -uo pipefail
LOG=/var/log/capstone-housekeeping.log
THRESHOLD=80   # percent of / in use that triggers cleanup

ts()   { date '+%F %T'; }
disk() { df --output=pcent / | tail -1 | tr -dc '0-9'; }

used=$(disk)
mem_avail=$(free -m | awk '/^Mem:/ {print $7}')
docker_state=$(systemctl is-active docker 2>/dev/null || true)
echo "$(ts) disk=${used}% mem_available=${mem_avail}MB docker=${docker_state}" >> "$LOG"

if [ "$used" -ge "$THRESHOLD" ]; then
  echo "$(ts) disk over ${THRESHOLD}%: pruning unused Docker images and old journal logs" >> "$LOG"
  docker image prune -af --filter "until=24h" >> "$LOG" 2>&1
  journalctl --vacuum-time=3d >> "$LOG" 2>&1
  echo "$(ts) disk after cleanup=$(disk)%" >> "$LOG"
fi
