# SSD Aging Test

本项目用于对配置中的 SSD 批量执行 FIO 老化测试，并记录测试期间的系统功耗和单盘温度。

## 目录

```text
aging/
├── aging.sh                       # 主控：生成 FIO 配置、启动监控和单盘测试
├── single_test.sh                 # 单盘：温度采集和 FIO 测试
├── sys_power.sh                   # BMC/IPMI 系统功耗采集
├── steady-state-endurance.fio     # FIO 负载模板
├── conf.json.example              # 配置示例
└── README.md
```

## 依赖

- Bash、`jq`、`fio`
- `nvme-cli`、`lm-sensors`
- `ipmitool`
- Linux 工具：`date`、`awk`、`grep`、`sed`、`lsblk`

Debian/Ubuntu 可执行：

```bash
sudo apt install jq fio nvme-cli lm-sensors ipmitool util-linux
```

RHEL/Rocky/AlmaLinux 可执行：

```bash
sudo dnf install jq fio nvme-cli lm_sensors ipmitool util-linux
```

## 配置

复制配置示例：

```bash
cp conf.json.example conf.json
chmod 600 conf.json
```

配置包含需要测试的任意数量的设备，以及 BMC 连接信息：

```json
{
  "devices": [
    {
      "DEVICE_PATH": "/dev/nvme1n1",
      "SLOT": "Bay-01",
      "EXPECTED_SERIAL": "实际硬盘SN",
      "PROTOCOL": "NVME"
    }
  ],
  "bmc": {
    "HOST": "192.168.1.50",
    "INTERFACE": "lanplus",
    "USERNAME": "BMC用户名",
    "PASSWORD": "BMC密码"
  }
}
```

测试盘数量由 `devices` 数组长度决定。`EXPECTED_SERIAL` 同时用于生成每盘的 `${SN}.fio` 文件。

FIO 的读写类型、块大小、队列深度、并发数、运行时间和日志参数由
`steady-state-endurance.fio` 指定。

## 运行

```bash
cd aging
chmod +x aging.sh single_test.sh sys_power.sh
sudo ./aging.sh
```

也可以指定配置文件：

```bash
sudo ./aging.sh /path/to/conf.json
```

执行顺序：

1. 读取 `conf.json`，确定测试盘数量。
2. 为每块盘生成结果目录和 `${SN}.fio`。
3. 启动系统功耗采集，先采集 60 秒。
4. 所有盘并行启动 `single_test.sh`。
5. 每块盘先采集 60 秒基线温度，再启动 FIO。
6. FIO 运行期间每 5 秒记录一次盘温和系统传感器。
7. 各盘 FIO 结束后继续采集温度 60 秒。
8. 所有盘完成后，系统功耗再采集 60 秒，然后停止。

如果某一块盘 FIO 失败，其他盘会继续执行；全部结束后主控返回非零退出码。

主控会同时启动所有配置盘的 `single_test.sh`。24 盘场景下会同时运行多组 FIO，
启动前应确认 ARM 服务器的 CPU、内存和 PCIe 带宽能够承受该负载。

## 停止测试

按 `Ctrl+C`。主控会停止单盘测试和功耗采集，单盘脚本也会停止对应的温度监控。

## 结果目录

默认结果根目录：

```text
/data/ssd-results/aging/
```

每轮测试生成独立目录：

```text
<run-id>/
├── system_power.csv               # 系统功耗时间线
├── system_power_raw.log           # BMC/IPMI 原始返回
├── sys_power.log                  # 功耗脚本输出
└── Bay-01/
    ├── SN-xxx.fio                 # 实际执行的 FIO 配置
    ├── controller.log             # 单盘控制脚本输出
    ├── fio.log                    # FIO 输出
    ├── temperature.csv            # 基线和 FIO 前后温度
    ├── result                     # PASS 或 FAIL
    ├── .fio_done                  # FIO 结束标记
    ├── ssd_endurance_bw.<编号>.log   # 带宽日志
    ├── ssd_endurance_iops.<编号>.log # IOPS 日志
    └── ssd_endurance_lat.<编号>.log  # 延迟日志
```

`single_test.sh` 会在启动 FIO 前进入对应槽位目录，因此上述相对路径日志都写在
该槽位目录内。当前 `numjobs=16`，FIO 通常会为多个 job 生成带编号的日志文件。
`log_avg_msec=60000` 表示日志数据按 60 秒窗口聚合。

### 温度 CSV

```text
timestamp_utc,elapsed_s,phase,slot,device,temp_c,nvme_temperature,sensors
```

`phase` 取值：

- `baseline`：FIO 开始前的基线温度。
- `fio`：FIO 运行期间。
- `after_fio`：FIO 结束后 60 秒。

`temp_c` 是 NVMe 综合温度；`nvme_temperature` 保存所有 NVMe 温度相关原始行；
`sensors` 保存 `sensors` 命令输出，供人工分析。

### 功耗 CSV

```text
timestamp_utc,elapsed_s,power_w,source,rc
```

`source=bmc` 表示有效 BMC 功耗。BMC 不可用时，原始错误保存在
`system_power_raw.log`。

## 注意事项

FIO 直接写入 `DEVICE_PATH` 对应的块设备，会破坏盘上的数据。脚本不会再次检查设备是否为系统盘、挂载盘或任务关键盘，运行前必须确认 `conf.json` 中的每个设备路径和 SN。

`conf.json` 包含 BMC 明文密码，应限制为 root 可读，不要把实际配置提交到代码仓库。

FIO 模板中的 `filename=/dev/CHANGE_ME` 只是占位符。主控会为每块盘生成独立的
`${SN}.fio` 并替换为实际设备路径。

当前温度采集按 NVMe 实现。SATA/SAS 设备可以进入 FIO 流程，但
`single_test.sh` 不会主动获取它们对应的 SMART 温度。

## 已验证

- 三个 Shell 脚本通过 `bash -n` 语法检查。
- 使用模拟的 `jq`、`fio`、`nvme`、`sensors` 和 `ipmitool` 完成 2 盘流程测试。
- 正常流程返回 `0`，两块盘结果均为 `PASS`。
- 模拟一块盘失败时，另一块盘正常完成，后置功耗和温度采集继续执行，主控最终返回非零状态。
