#!/usr/bin/env bash

set -euo pipefail

CONFIG="${1:-}"
OUT="${2:-}"
INTERVAL="${3:-5}"

if [[ -z "$CONFIG" || -z "$OUT" ]]; then
    echo "用法: $0 <conf.json> <输出CSV> [采集间隔秒数]"
    exit 1
fi

[[ -f "$CONFIG" ]] || { echo "找不到配置文件: $CONFIG"; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "缺少 jq"; exit 1; }
command -v ipmitool >/dev/null 2>&1 || { echo "缺少 ipmitool"; exit 1; }

mapfile -t BMC < <(
    jq -r '[.bmc.HOST, .bmc.USERNAME, .bmc.PASSWORD, .bmc.INTERFACE] | @tsv' \
        "$CONFIG"
)

IFS=$'\t' read -r BMC_HOST BMC_USER BMC_PASSWORD BMC_INTERFACE <<< "${BMC[0]:-}"

if [[ -z "$BMC_HOST" || -z "$BMC_USER" || -z "$BMC_PASSWORD" ||
      "$BMC_HOST" == REPLACE_WITH_* ||
      "$BMC_USER" == REPLACE_WITH_* ||
      "$BMC_PASSWORD" == REPLACE_WITH_* ]]; then
    echo "请先填写 conf.json 中的 BMC 用户名和密码"
    exit 1
fi

BMC_INTERFACE="${BMC_INTERFACE:-lanplus}"
RAW_FILE="${OUT%.csv}_raw.log"
mkdir -p "$(dirname -- "$OUT")"

echo "timestamp_utc,elapsed_s,power_w,source,rc" > "$OUT"
: > "$RAW_FILE"

success=0
elapsed=0
STOP=0

trap 'STOP=1' INT TERM

echo "开始持续采集系统功耗"

while ((STOP == 0)); do
    TIMESTAMP="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    RC=0
    POWER=""
    SOURCE="ipmitool-error"

    BMC_OUT="$(
        IPMI_PASSWORD="$BMC_PASSWORD" \
            ipmitool -I "$BMC_INTERFACE" \
                -H "$BMC_HOST" \
                -U "$BMC_USER" \
                -E \
                dcmi power reading 2>&1
    )" || RC=$?

    {
        printf '\n### timestamp=%s elapsed=%s rc=%s\n' "$TIMESTAMP" "$elapsed" "$RC"
        printf '%s\n' "$BMC_OUT"
    } >> "$RAW_FILE"

    if ((RC == 0)); then
        POWER="$(
            sed -n \
                's/.*Instantaneous power reading[^0-9]*\([0-9.][0-9.]*\).*/\1/p' \
                <<< "$BMC_OUT" |
                head -n 1
        )"

        if [[ -n "$POWER" ]]; then
            SOURCE="bmc"
            success=$((success + 1))
        else
            SOURCE="no-reading"
        fi
    fi

    printf '%s,%s,%s,%s,%s\n' \
        "$TIMESTAMP" "$elapsed" "$POWER" "$SOURCE" "$RC" >> "$OUT"

    for ((second = 0; second < INTERVAL && STOP == 0; second++)); do
        sleep 1 || true
    done
    elapsed=$((elapsed + INTERVAL))
done

if ((success == 0)); then
    echo "没有采集到有效功耗: $RAW_FILE"
    exit 1
fi

echo "功耗采集完成: $OUT"
