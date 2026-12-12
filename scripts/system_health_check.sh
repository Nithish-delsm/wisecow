#!/bin/bash
# Checks CPU, memory, disk and processes. Alerts go to the console and a log file.
# Limits can be changed when running, e.g.: CPU_LIMIT=50 ./system_health_check.sh

CPU_LIMIT="${CPU_LIMIT:-80}"
MEM_LIMIT="${MEM_LIMIT:-80}"
DISK_LIMIT="${DISK_LIMIT:-80}"
PROC_LIMIT="${PROC_LIMIT:-300}"
REQUIRED_PROCS=("dockerd" "k3s server")
LOG_FILE="$HOME/system_health.log"

NOW=$(date '+%Y-%m-%d %H:%M:%S')
ALERTS=0

ok()    { echo "$NOW | OK    | $1" | tee -a "$LOG_FILE"; }
alert() { echo "$NOW | ALERT | $1" | tee -a "$LOG_FILE"; ALERTS=$((ALERTS + 1)); }

# --- CPU: compare /proc/stat readings one second apart ---
read -r _ u1 n1 s1 i1 w1 q1 sq1 st1 _ < /proc/stat
sleep 1
read -r _ u2 n2 s2 i2 w2 q2 sq2 st2 _ < /proc/stat
total=$(( (u2+n2+s2+i2+w2+q2+sq2+st2) - (u1+n1+s1+i1+w1+q1+sq1+st1) ))
idle=$(( (i2+w2) - (i1+w1) ))
if [ "$total" -gt 0 ]; then CPU=$(( 100 * (total - idle) / total )); else CPU=0; fi

if [ "$CPU" -gt "$CPU_LIMIT" ]; then alert "CPU usage is ${CPU}% (limit ${CPU_LIMIT}%)"; else ok "CPU usage ${CPU}%"; fi

# --- Memory: used = total minus available ---
MEM=$(free | awk '/^Mem:/ {printf "%d", ($2-$7)*100/$2}')
if [ "$MEM" -gt "$MEM_LIMIT" ]; then alert "Memory usage is ${MEM}% (limit ${MEM_LIMIT}%)"; else ok "Memory usage ${MEM}%"; fi

# --- Disk: root filesystem ---
DISK=$(df / --output=pcent | tail -1 | tr -dc '0-9')
if [ "$DISK" -gt "$DISK_LIMIT" ]; then alert "Disk usage on / is ${DISK}% (limit ${DISK_LIMIT}%)"; else ok "Disk usage ${DISK}%"; fi

# --- Processes: total count, and are the important ones running? ---
PROCS=$(ps -e --no-headers | wc -l)
if [ "$PROCS" -gt "$PROC_LIMIT" ]; then alert "$PROCS processes running (limit ${PROC_LIMIT})"; else ok "$PROCS processes running"; fi

for p in "${REQUIRED_PROCS[@]}"; do
    if pgrep -f "$p" > /dev/null; then ok "Process '$p' is running"; else alert "Process '$p' is NOT running"; fi
done

# --- If anything is wrong, show the 3 hungriest processes ---
if [ "$ALERTS" -gt 0 ]; then
    echo "Top 3 processes by CPU:" | tee -a "$LOG_FILE"
    ps -eo pid,comm,%cpu,%mem --sort=-%cpu --no-headers | head -3 | tee -a "$LOG_FILE"
    exit 1
fi
exit 0
