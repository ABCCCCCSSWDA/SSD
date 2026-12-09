#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
DEV="${1:-}"
SLOT="${2:-}"
OUT="${3:-}"
FIO_FILE="${4:-}"

if [[ -z "$DEV" || -z "$SLOT" || -z "$OUT" ]]; then
    echo "用法: $0 <设备> <槽位> <结果目录> [FIO配置]"
    exit 1
fi

FIO_JOB="$SCRIPT_DIR/steady-state-endurance.fio"
BASELINE_SECONDS="${BASELINE_SECONDS:-60}"
POST_SECONDS="${POST_SECONDS:-60}"
TEMP_INTERVAL="${TEMP_INTERVAL:-5}"
FIO_BIN="${FIO_BIN:-fio}"
CSV_FILE="$OUT/temperature.csv"
RUN_START="$(date +%s)"
MONITOR_PID=""
FIO_DONE_FILE="$OUT/.fio_done"

mkdir -p "$OUT"

print_header() {
    echo "timestamp_utc,elapsed_s,phase,slot,device,temp_c,nvme_temperature,sensors" > "$CSV_FILE"
}

record_temperature() {
    local phase="$1"
    local now elapsed temp nvme_text sensors_text

    now="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    elapsed=$(( $(date +%s) - RUN_START ))

    nvme_text="$(
        nvme smart-log "$DEV" 2>/dev/null |
            grep -i temperature |
            tr '\n' ';' |
            sed 's/"/""/g' || true
    )"

    temp="$(
        printf '%s\n' "$nvme_text" |
            awk -F: '
                tolower($1) ~ /temperature[[:space:]]*$/ {
                    value = $2
                    sub(/^[[:space:]]*/, "", value)
                    split(value, parts, " ")
                    print parts[1]
                    exit
                }
            ' || true
    )"

    sensors_text="$(
        sensors 2>/dev/null |
            tr '\n' ';' |
            sed 's/"/""/g' || true
    )"

    printf '%s,%s,%s,%s,%s,%s,"%s","%s"\n' \
        "$now" "$elapsed" "$phase" "$SLOT" "$DEV" "$temp" "$nvme_text" "$sensors_text" \
        >> "$CSV_FILE"
}

stop_monitor() {
    if [[ -n "$MONITOR_PID" ]]; then
        kill -TERM "$MONITOR_PID" 2>/dev/null || true
        wait "$MONITOR_PID" 2>/dev/null || true
        MONITOR_PID=""
    fi
}

trap stop_monitor EXIT
trap 'exit 130' INT TERM

print_header

rm -f "$FIO_DONE_FILE"

echo "[$SLOT] 开始采集 ${BASELINE_SECONDS} 秒基线温度"
for ((elapsed = 0; elapsed <= BASELINE_SECONDS; elapsed += TEMP_INTERVAL)); do
    record_temperature "baseline"
    if ((elapsed < BASELINE_SECONDS)); then
        sleep "$TEMP_INTERVAL"
    fi
done

if [[ -z "$FIO_FILE" ]]; then
    FIO_FILE="$OUT/${SLOT}.fio"
    awk -v dev="$DEV" '
        /^filename[[:space:]]*=/ { print "filename=" dev; next }
        { print }
    ' "$FIO_JOB" > "$FIO_FILE"
fi

echo "[$SLOT] 启动 FIO: $DEV"

(
    while true; do
        if [[ -e "$FIO_DONE_FILE" ]]; then
            record_temperature "after_fio"
        else
            record_temperature "fio"
        fi
        sleep "$TEMP_INTERVAL"
    done
) &
MONITOR_PID=$!

cd "$OUT"

FIO_RC=0
if "$FIO_BIN" "$FIO_FILE" > fio.log 2>&1; then
    FIO_RC=0
else
    FIO_RC=$?
fi

touch "$FIO_DONE_FILE"
record_temperature "after_fio"

echo "[$SLOT] FIO 已结束，继续采集 ${POST_SECONDS} 秒温度"
sleep "$POST_SECONDS"

stop_monitor

if ((FIO_RC == 0)); then
    echo "[$SLOT] FIO 完成"
else
    echo "[$SLOT] FIO 失败，退出码 $FIO_RC"
fi

exit "$FIO_RC"
