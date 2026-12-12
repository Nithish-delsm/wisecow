#!/bin/bash
# Checks whether an app is UP or DOWN using its HTTP status code.
# Usage: ./app_health_check.sh [URL]

URL="${1:-https://16.113.37.149.sslip.io}"
TIMEOUT=5
LOG_FILE="$HOME/app_health.log"

STATUS=$(curl -k -s -o /dev/null -w "%{http_code}" --max-time "$TIMEOUT" "$URL")
NOW=$(date '+%Y-%m-%d %H:%M:%S')

if [[ "$STATUS" =~ ^[23][0-9][0-9]$ ]]; then
    RESULT="UP"
else
    RESULT="DOWN"
fi

echo "$NOW | $URL | HTTP $STATUS | $RESULT" | tee -a "$LOG_FILE"

if [ "$RESULT" = "UP" ]; then
    exit 0
else
    exit 1
fi
