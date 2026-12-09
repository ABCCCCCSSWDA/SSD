#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
CONFIG="${1:-$SCRIPT_DIR/conf.json}"
FIO_TEMPLATE="$SCRIPT_DIR/steady-state-endurance.fio"
SINGLE_TEST="$SCRIPT_DIR/single_test.sh"
SYS_POWER="$SCRIPT_DIR/sys_power.sh"
RESULT_ROOT="${RESULT_ROOT:-/data/ssd-results/aging}"
RUN_DIR="$RESULT_ROOT/$(date +%Y%m%d_%H%M%S)_$$"
PRE_SECONDS="${PRE_SECONDS:-60}"
POST_SECONDS="${POST_SECONDS:-60}"
POWER_INTERVAL="${POWER_INTERVAL:-5}"

[[ -f "$CONFIG" ]] || {
    echo "找不到配置文件: $CONFIG"
    exit 1
}

# 读取测试盘列表
mapfile -t ROWS < <(
    jq -r '.devices[] | [.DEVICE_PATH, .SLOT, .EXPECTED_SERIAL, .PROTOCOL] | @tsv' \
        "$CONFIG"
)

COUNT=${#ROWS[@]}
if ((COUNT == 0)); then
    echo "配置中没有测试盘"
    exit 1
fi

echo "需要测试 $COUNT 块盘"
mkdir -p "$RUN_DIR"

# 为每块盘创建 ${SN}.fio
for row in "${ROWS[@]}"; do
    IFS=$'\t' read -r DEV SLOT SN PROTOCOL <<< "$row"
    DEVICE_DIR="$RUN_DIR/$SLOT"
    mkdir -p "$DEVICE_DIR"

    awk -v dev="$DEV" '
        /^filename[[:space:]]*=/ { print "filename=" dev; next }
        { print }
    ' "$FIO_TEMPLATE" > "$DEVICE_DIR/${SN}.fio"
done

# 先启动功耗监控，提前 60 秒开始采集
pids=()
slots=()
POWER_PID=""

stop_tests() {
    ((${#pids[@]} > 0)) || return 0
    kill "${pids[@]}" 2>/dev/null || true
    wait "${pids[@]}" 2>/dev/null || true
}

stop_power() {
    local rc=0
    if [[ -n "$POWER_PID" ]]; then
        kill -TERM "$POWER_PID" 2>/dev/null || true
        wait "$POWER_PID" || rc=$?
        POWER_PID=""
    fi
    return "$rc"
}

trap 'stop_tests; stop_power || true; exit 130' INT TERM

"$SYS_POWER" "$CONFIG" "$RUN_DIR/system_power.csv" "$POWER_INTERVAL" \
    > "$RUN_DIR/sys_power.log" 2>&1 &
POWER_PID=$!

echo "功耗预采集 ${PRE_SECONDS} 秒"
sleep "$PRE_SECONDS"

if ! kill -0 "$POWER_PID" 2>/dev/null ||
   ! jobs -pr | grep -Fxq "$POWER_PID"; then
    wait "$POWER_PID" || true
    POWER_PID=""
    echo "功耗采集失败，请查看 $RUN_DIR/sys_power.log"
    exit 1
fi

# 每块盘启动一个 single_test.sh

for row in "${ROWS[@]}"; do
    IFS=$'\t' read -r DEV SLOT SN PROTOCOL <<< "$row"
    DEVICE_DIR="$RUN_DIR/$SLOT"

    echo "启动测试: $SLOT $DEV"
    "$SINGLE_TEST" "$DEV" "$SLOT" "$DEVICE_DIR" "$DEVICE_DIR/${SN}.fio" \
        > "$DEVICE_DIR/controller.log" 2>&1 &

    pids+=("$!")
    slots+=("$SLOT")
done

failed=0
for i in "${!pids[@]}"; do
    if wait "${pids[$i]}"; then
        echo "${slots[$i]} 完成"
        echo "PASS" > "$RUN_DIR/${slots[$i]}/result"
    else
        echo "${slots[$i]} 失败"
        echo "FAIL" > "$RUN_DIR/${slots[$i]}/result"
        failed=$((failed + 1))
    fi
done

echo "FIO 已结束，继续采集功耗 ${POST_SECONDS} 秒"
sleep "$POST_SECONDS"

if ! stop_power; then
    echo "功耗采集异常"
    failed=$((failed + 1))
fi

echo "结果目录: $RUN_DIR"

if ((failed > 0)); then
    echo "失败 $failed 块盘"
    exit 1
fi

echo "全部完成"
