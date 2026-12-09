# SSD 全方位测试用例汇总

> 汇总依据：当前目录中的 `SSD全方位测试指南.md`、`disk_tools测试脚本分析.md`、`ESSD调试工具disk_tools设计说明书.docx`，以及工作区的 [硬盘超详细分析](/d:/【DIag】/【规范文档】/硬盘超详细分析.md) 和 [硬件测试项目与命令详解](/d:/【DIag】/【规范文档】/硬件测试项目与命令详解.md)。本文不采用任何项目 Python/Shell 测试入口，所有测试项均直接使用底层系统、协议、厂商工具或设备命令；厂商原始 Vendor 命令必须以目标固件协议为准。

## 0. 安全规则与测试变量

### 严禁事项

- **禁止对系统盘、数据盘或已挂载设备执行 fio、dd、坏块写模式、安全擦除、Format/Sanitize、TRIM/blkdiscard。**
- 任何整盘写入、擦除、FT1、BIST、DDR 初始化、固件升级前必须确认设备 SN、槽位、接口和容量。
- 不要使用示例中的 `/dev/nvme0n1`、`/dev/sda` 前直接执行测试，先复制实际块设备路径。
- 盘端 FT/BIST/diskinit 互斥且不可重入；下电、固件升级和厂商维护操作会改变盘端状态。
- 原始 vendor `admin-passthru`/`sg_raw` 参数必须与盘型和固件匹配，禁止凭猜测替换 opcode。

### 推荐变量

```bash
# NVMe 示例
DEV=/dev/nvme0n1
NAMESPACE=/dev/nvme0

# SAS/SATA 示例
DEV=/dev/sda

# 通用变量
INTERFACE=NVME                 # 可为 NVME / SAS / SATA
DEV_SIZE=1G                     # 小规模边界和功能测试范围
TEST_RUNTIME=600                # 性能测试秒数
SLOT=1                          # disk_tools 机箱槽位
SN=<目标盘序列号>
```

### 接口选择矩阵

| 接口 | 识别/状态命令 | 性能命令 | 擦除/维护命令 | 特殊风险 |
|---|---|---|---|---|
| NVMe PCIe | `nvme list`、`nvme id-ctrl`、`nvme smart-log` | fio 块设备或 namespace | `nvme format`、`nvme sanitize`、`nvme fw-*` | Namespace 可能不是整盘；确认 controller、namespace、容量和挂载关系 |
| SAS | `sg_map -x`、`lsblk`、`sg_inq`、`sg_logs`、`smartctl -d scsi` | fio 块设备 | `sg_format`、`sg_sanitize`、`sg_write_buffer`/厂商工具 | SAS 地址、expander、HBA 固件和逻辑/直通模式影响结果 |
| SATA | `lsblk`、`smartctl -i/-a`、`hdparm -I` | fio 块设备 | ATA Secure Erase、`blkdiscard` | 直通 RAID 卡可能屏蔽 SMART；确认非活动盘和是否为系统盘 |
| RAID | `mdadm`、`storcli`、`megacli`、厂商 HBA/阵列工具 | 测试真实阵列成员、逻辑盘或二者 | 阵列初始化、故障注入、重建、VD 变更 | 必须区分成员盘与逻辑盘，严禁误格式化业务阵列 |

### 按接口确认设备

```bash
# 通用枚举
lsblk -e7 -o NAME,PATH,TYPE,SIZE,MODEL,SERIAL,TRAN,FSTYPE,MOUNTPOINTS
```bash
(py310) root@test-CS8260F:/# lsblk -e7 -o NAME,PATH,TYPE,SIZE,MODEL,SERIAL,TRAN,FSTYPE,MOUNTPOINTS
NAME        PATH           TYPE   SIZE MODEL               SERIAL               TRAN   FSTYPE MOUNTPOINTS
sda         /dev/sda       disk 894.3G HWE62ST3XXXXXXXN    _03_5526888-20080228 sata          
nvme0n1     /dev/nvme0n1   disk   5.8T INTEL SSDPF2KE064T1 PHAX3413057V7P6DGN   nvme          
├─nvme0n1p1 /dev/nvme0n1p1 part   512M                                          nvme   vfat   /boot/efi
└─nvme0n1p2 /dev/nvme0n1p2 part   5.8T                                          nvme   ext4   /
nvme1n1     /dev/nvme1n1   disk 894.3G INTEL SSDPF2KX960HZ PHAO349102MX960AGN   nvme          
├─nvme1n1p1 /dev/nvme1n1p1 part   512M                                          nvme   vfat   
└─nvme1n1p2 /dev/nvme1n1p2 part 446.6G                                          nvme   ext4 
```

# NVMe：DEV 应指 namespace，NAMESPACE 应指 controller
nvme list
nvme list-subsys
ls -l /dev/disk/by-id | grep nvme
```bash
(py310) root@test-CS8260F:/# nvme list
Node                  SN                   Model                                    Namespace Usage                      Format           FW Rev  
--------------------- -------------------- ---------------------------------------- --------- -------------------------- ---------------- --------
/dev/nvme0n1          PHAX3413057V7P6DGN   INTEL SSDPF2KE064T1                      1           6.40  TB /   6.40  TB    512   B +  0 B   9CV10450
/dev/nvme1n1          PHAO349102MX960AGN   INTEL SSDPF2KX960HZ                      1         960.20  GB / 960.20  GB    512   B +  0 B   YCV10200
(py310) root@test-CS8260F:/# nvme list-subsys
nvme-subsys0 - NQN=nqn.2023-10.com.intel:PHAX3413057V7P6DGN  
\
 +- nvme0 pcie 0000:4a:00.0 live 
nvme-subsys1 - NQN=nqn.2023-12.com.intel:PHAO349102MX960AGN  
\
 +- nvme1 pcie 0000:4c:00.0 live 
(py310) root@test-CS8260F:/# ls -l /dev/disk/by-id | grep nvme
lrwxrwxrwx 1 root root 13 Dec  1 10:36 nvme-eui.01000000000000005cd2e45d55665651 -> ../../nvme1n1
lrwxrwxrwx 1 root root 15 Dec  1 10:36 nvme-eui.01000000000000005cd2e45d55665651-part1 -> ../../nvme1n1p1
lrwxrwxrwx 1 root root 15 Dec  1 10:36 nvme-eui.01000000000000005cd2e45d55665651-part2 -> ../../nvme1n1p2
lrwxrwxrwx 1 root root 13 Nov 24 15:31 nvme-eui.01000000000000005cd2e478c65a5651 -> ../../nvme0n1
lrwxrwxrwx 1 root root 15 Nov 24 15:31 nvme-eui.01000000000000005cd2e478c65a5651-part1 -> ../../nvme0n1p1
lrwxrwxrwx 1 root root 15 Nov 24 15:31 nvme-eui.01000000000000005cd2e478c65a5651-part2 -> ../../nvme0n1p2
lrwxrwxrwx 1 root root 13 Nov 24 15:31 nvme-INTEL_SSDPF2KE064T1_PHAX3413057V7P6DGN -> ../../nvme0n1
lrwxrwxrwx 1 root root 13 Nov 24 15:31 nvme-INTEL_SSDPF2KE064T1_PHAX3413057V7P6DGN_1 -> ../../nvme0n1
lrwxrwxrwx 1 root root 15 Nov 24 15:31 nvme-INTEL_SSDPF2KE064T1_PHAX3413057V7P6DGN_1-part1 -> ../../nvme0n1p1
lrwxrwxrwx 1 root root 15 Nov 24 15:31 nvme-INTEL_SSDPF2KE064T1_PHAX3413057V7P6DGN_1-part2 -> ../../nvme0n1p2
lrwxrwxrwx 1 root root 15 Nov 24 15:31 nvme-INTEL_SSDPF2KE064T1_PHAX3413057V7P6DGN-part1 -> ../../nvme0n1p1
lrwxrwxrwx 1 root root 15 Nov 24 15:31 nvme-INTEL_SSDPF2KE064T1_PHAX3413057V7P6DGN-part2 -> ../../nvme0n1p2
lrwxrwxrwx 1 root root 13 Dec  1 10:36 nvme-INTEL_SSDPF2KX960HZ_PHAO349102MX960AGN -> ../../nvme1n1
lrwxrwxrwx 1 root root 13 Dec  1 10:36 nvme-INTEL_SSDPF2KX960HZ_PHAO349102MX960AGN_1 -> ../../nvme1n1
lrwxrwxrwx 1 root root 15 Dec  1 10:36 nvme-INTEL_SSDPF2KX960HZ_PHAO349102MX960AGN_1-part1 -> ../../nvme1n1p1
lrwxrwxrwx 1 root root 15 Dec  1 10:36 nvme-INTEL_SSDPF2KX960HZ_PHAO349102MX960AGN_1-part2 -> ../../nvme1n1p2
lrwxrwxrwx 1 root root 15 Dec  1 10:36 nvme-INTEL_SSDPF2KX960HZ_PHAO349102MX960AGN-part1 -> ../../nvme1n1p1
lrwxrwxrwx 1 root root 15 Dec  1 10:36 nvme-INTEL_SSDPF2KX960HZ_PHAO349102MX960AGN-part2 -> ../../nvme1n1p2
```

# SAS：确认盘、SAS 地址、HBA 和 expander
sudo sg_map -x
sudo lsscsi -g
sudo sg_inq -p 0x80 "$DEV"
sudo sg_vpd --quiet --page=di "$DEV"
sudo smartctl -d scsi -a "$DEV"

# SATA：确认 ATA 设备和挂载关系
sudo hdparm -I "$DEV" | grep -E 'Serial Number|Firmware Revision|Security|TRIM'
```bash
(py310) root@test-CS8260F:/# sudo hdparm -I /dev/sda | grep -E 'Serial Number|Firmware Revision|Security|TRIM'
        Serial Number:      (03)5526888-20080228
        Firmware Revision:  6070
                Security Mode feature set
           *    Data Set Management TRIM supported (limit 8 blocks)
           *    Deterministic read ZEROs after TRIM
Security: 
```

sudo smartctl -i -a "$DEV"

# RAID：先只查看，不执行创建、删除或初始化
cat /proc/mdstat
sudo mdadm --detail --scan
sudo storcli /call show 2>/dev/null || true
sudo megacli -AdpAllInfo -aAll 2>/dev/null || true
```

### 依赖安装

```bash
# Debian/Ubuntu
sudo apt update
sudo apt install -y nvme-cli fio smartmontools hdparm sg3-utils pciutils numactl sysstat

# RHEL/Rocky/AlmaLinux
sudo dnf install -y nvme-cli fio smartmontools hdparm sg3_utils pciutils numactl sysstat

nvme --version
fio --version
smartctl --version
```

### 首先确认目标盘

```bash
lsblk -e7 -p -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT,MODEL,SERIAL,TRAN
[root@worker ~]# lsblk -e7 -p -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT,MODEL,SERIAL,TRAN
NAME                        SIZE TYPE FSTYPE      MOUNTPOINT MODEL                                    SERIAL             TRAN
/dev/sr0                   1024M rom                         IPMI CDROM0                              AAAABBBBCCCC1      usb
/dev/nvme2n1              894.3G disk                        INTEL SSDPF2KX960HZ                      PHAO3486079G960AGN nvme
├─/dev/nvme2n1p1            600M part vfat        /boot/efi                                                              nvme
├─/dev/nvme2n1p2              1G part xfs         /boot                                                                  nvme
└─/dev/nvme2n1p3          892.7G part LVM2_member                                                                        nvme
  ├─/dev/mapper/rhel-root    70G lvm  xfs         /                                                                      
  ├─/dev/mapper/rhel-swap     4G lvm  swap        [SWAP]                                                                 
  └─/dev/mapper/rhel-home 818.7G lvm  xfs         /home                                                                  
/dev/nvme3n1                1.5T disk                        INTEL SSDPF2KE016T1                      PHAX327001B81P9BGN nvme
/dev/nvme0n1              894.3G disk                        Micron_7450_MTFDKBA960TFR                22473CEF44A4       nvme
├─/dev/nvme0n1p1            1.1G part vfat                                                                               nvme
└─/dev/nvme0n1p2          893.2G part ext4                                                                               nvme
/dev/nvme1n1              894.3G disk                        Micron_7450_MTFDKBA960TFR                22473CEF457E       nvme

nvme list
[root@worker ~]# lsblk -e7 -p -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT,MODEL,SERIAL,TRAN
NAME                        SIZE TYPE FSTYPE      MOUNTPOINT MODEL                                    SERIAL             TRAN
/dev/sr0                   1024M rom                         IPMI CDROM0                              AAAABBBBCCCC1      usb
/dev/nvme2n1              894.3G disk                        INTEL SSDPF2KX960HZ                      PHAO3486079G960AGN nvme
├─/dev/nvme2n1p1            600M part vfat        /boot/efi                                                              nvme
├─/dev/nvme2n1p2              1G part xfs         /boot                                                                  nvme
└─/dev/nvme2n1p3          892.7G part LVM2_member                                                                        nvme
  ├─/dev/mapper/rhel-root    70G lvm  xfs         /                                                                      
  ├─/dev/mapper/rhel-swap     4G lvm  swap        [SWAP]                                                                 
  └─/dev/mapper/rhel-home 818.7G lvm  xfs         /home                                                                  
/dev/nvme3n1                1.5T disk                        INTEL SSDPF2KE016T1                      PHAX327001B81P9BGN nvme
/dev/nvme0n1              894.3G disk                        Micron_7450_MTFDKBA960TFR                22473CEF44A4       nvme
├─/dev/nvme0n1p1            1.1G part vfat                                                                               nvme
└─/dev/nvme0n1p2          893.2G part ext4                                                                               nvme
/dev/nvme1n1              894.3G disk                        Micron_7450_MTFDKBA960TFR                22473CEF457E       nvme

ls -l /dev/disk/by-id

findmnt -rn -S "$DEV"
[root@worker ~]# findmnt -rn -S /dev/nvme2n1p1 
/boot/efi /dev/nvme2n1p1 vfat rw,relatime,fmask=0077,dmask=0077,codepage=437,iocharset=ascii,shortname=winnt,errors=remount-ro

cat /sys/block/${DEV##*/}/device/../modalias 2>/dev/null
```

判断：目标盘必须唯一、未挂载、不是根分区源盘，且型号、SN、容量与测试单一致；任何不确定时立即停止。

---

## 1. 基础识别与挂载测试

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-FUNC-001 | 在线枚举与节点映射 | `lsblk -e7 -p -o NAME,PATH,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL,SERIAL,TRAN; nvme list; dmesg -T | tail -n 200` | 设备节点正确；SN/型号/容量一致；无枚举超时、链路重置或 I/O error |
| SSD-FUNC-002 | NVMe Controller Identify | `nvme id-ctrl "$NAMESPACE"; nvme id-ns "$DEV"; nvme list-subsys` | Identify 成功；MN/SN/FR/容量/namespace 参数合理且与器件一致 |

```bash
[root@worker ~]# 
[root@worker ~]# nvme id-ctrl /dev/nvme3n1 
NVME Identify Controller:
vid       : 0x8086
ssvid     : 0x8086
sn        : PHAX327001B81P9BGN  
mn        : INTEL SSDPF2KE016T1                     
fr        : 9CV10450
rab       : 0
ieee      : 5cd2e4
cmic      : 0
mdts      : 5
cntlid    : 0
ver       : 0x10400
rtd3r     : 0x989680
rtd3e     : 0x4c4b40
oaes      : 0x300
ctratt    : 0
rrls      : 0
cntrltype : 1
fguid     : 
crdt1     : 0
crdt2     : 0
crdt3     : 0
nvmsr     : 1
vwci      : 0
mec       : 3
oacs      : 0x5e
acl       : 3
aerl      : 3
frmw      : 0x18
lpa       : 0x3e
elpe      : 255
npss      : 2
avscc     : 0
apsta     : 0
wctemp    : 343
cctemp    : 353
mtfa      : 100
hmpre     : 0
hmmin     : 0
tnvmcap   : 1600321314816
unvmcap   : 0
rpmbs     : 0
edstt     : 30
dsto      : 1
fwug      : 1
kas       : 0
hctma     : 0
mntmt     : 0
mxtmt     : 0
sanicap   : 0x60000003
hmminds   : 0
hmmaxd    : 0
nsetidmax : 0
endgidmax : 0
anatt     : 0
anacap    : 0
anagrpmax : 0
nanagrpid : 0
pels      : 80
domainid  : 0
megcap    : 0
sqes      : 0x66
cqes      : 0x44
maxcmd    : 0
nn        : 128
oncs      : 0x5e
fuses     : 0
fna       : 0x4
vwc       : 0x6
awun      : 0
awupf     : 0
icsvscc     : 0
nwpc      : 0
acwu      : 0
ocfs      : 0
sgls      : 0
mnan      : 0
maxdna    : 0
maxcna    : 0
subnqn    : nqn.2023-07.com.intel:PHAX327001B81P9BGN  
ioccsz    : 0
iorcsz    : 0
icdoff    : 0
fcatt     : 0
msdbd     : 0
ofcs      : 0
ps    0 : mp:25.00W operational enlat:60000 exlat:60000 rrt:0 rrl:0
          rwt:0 rwl:0 idle_power:5.06W active_power:reserved
ps    1 : mp:12.00W operational enlat:60000 exlat:60000 rrt:0 rrl:0
          rwt:0 rwl:0 idle_power:5.06W active_power:reserved
ps    2 : mp:10.00W operational enlat:60000 exlat:60000 rrt:0 rrl:0
          rwt:0 rwl:0 idle_power:5.06W active_power:reserved

[root@worker ~]# nvme id-ns /dev/nvme3n1 
NVME Identify Namespace 1:
nsze    : 0xba4d4ab0
ncap    : 0xba4d4ab0
nuse    : 0xba4d4ab0
nsfeat  : 0x10
nlbaf   : 4
flbas   : 0
mc      : 0x3
dpc     : 0x12
dps     : 0
nmic    : 0
rescap  : 0
fpi     : 0
dlfeat  : 25
nawun   : 0
nawupf  : 0
nacwu   : 0
nabsn   : 0
nabo    : 0
nabspf  : 0
noiob   : 256
nvmcap  : 1600321314816
npwg    : 7
npwa    : 7
npdg    : 7
npda    : 7
nows    : 7
mssrl   : 0
mcl     : 0
msrc    : 0
anagrpid: 0
nsattr  : 0
nvmsetid: 0
endgid  : 0
nguid   : 01000000000000005cd2e4c1b0495651
eui64   : 5cd2e4c1b0490600
lbaf  0 : ms:0   lbads:9  rp:0x2 (in use)
lbaf  1 : ms:8   lbads:9  rp:0x2 
lbaf  2 : ms:0   lbads:12 rp:0x2 
lbaf  3 : ms:8   lbads:12 rp:0x2 
lbaf  4 : ms:64  lbads:12 rp:0x2 
```

| SSD-FUNC-003 | PCIe/SATA 链路信息 | `lspci -vv | grep -i -E 'NVMe|LnkSta|Speed|Width'; nvme id-ctrl "$NAMESPACE" | grep -E '^(mn|sn|fr)'` | 链路速率/宽度与槽位和主板能力一致；无降速告警 |
| SSD-FUNC-004 | 分区与文件系统能力 | `sudo sgdisk --zap-all "$DEV" 2>/dev/null || true; sudo parted -s "$DEV" mklabel gpt; sudo parted -s "$DEV" mkpart primary ext4 1MiB 100%; lsblk -pf "$DEV"; sudo 
mkfs.ext4 -F "${DEV}p1" 2>/dev/null || sudo mkfs.ext4 -F "${DEV}1"` | 分区边界 1 MiB 对齐；格式化成功；卸载后无文件系统异常 |
```bash
[root@worker ~]# sudo sgdisk --zap-all /dev/nvme3n1 2>/dev/null 
Creating new GPT entries.
GPT data structures destroyed! You may now partition the disk using fdisk or
other utilities.
[root@worker ~]# sudo parted -s /dev/nvme3n1 mklabel gpt
[root@worker ~]# sudo parted -s /dev/nvme3n1 mkpart primary ext4 1MiB 100%
[root@worker ~]# lsblk -pf /dev/nvme3n1
NAME             FSTYPE LABEL UUID MOUNTPOINT
/dev/nvme3n1                       
└─/dev/nvme3n1p1
```

| SSD-FUNC-005 | 热插拔枚举 | 先记录 `nvme list`，执行机箱下电/上电命令，随后循环检查：`for i in $(seq 1 30); do nvme list | grep "$SN" && break; sleep 1; done` | 设备在约定时间内重新枚举；无残留节点、多次重复枚举或内核异常 |



> 热插拔测试应直接操作目标 PCIe 或机箱背板，不运行管理脚本。NVMe 可先取得链路地址：`readlink -f /sys/block/${DEV##*/}/device`；再使用厂商批准的 sysfs/机箱底层接口执行下电与上电。
```bash

NVMe 可先取得链路地址：`readlink -f /sys/block/${DEV##*/}/device`

# 热插拔硬盘
# 1. 查看该盘所有挂载点
findmnt -R /dev/nvme0n1

# 2. 卸载所有相关分区（如有多个需逐一卸载）
sudo umount /dev/nvme0n1p1
# 若提示 busy，先用 fuser 查找占用进程
sudo fuser -vm /dev/nvme0n1p1

清除上层存储抽象引用
# LVM 场景
sudo pvmove /dev/nvme0n1p1      # 迁移数据到其他 PV
sudo vgreduce <vg_name> /dev/nvme0n1p1
sudo pvremove /dev/nvme0n1p1

# MD RAID 场景
sudo mdadm --fail /dev/mdX /dev/nvme0n1p1
sudo mdadm --remove /dev/mdX /dev/nvme0n1p1

# Multipath 场景
sudo multipath -f <wwid>

刷新 I/O 缓存
sudo blockdev --flushbufs /dev/nvme0n1
sync   # 全局同步，确保所有脏页落盘

从内核中逻辑移除设备
# 写入 1 触发设备优雅移除（使用之前 readlink 确认的 PCIe BDF 地址）
echo 1 | sudo tee /sys/bus/pci/devices/0000:4a:00.0/remove


恢复设备的正确命令
# 全局重扫描 PCI 总线（推荐，适用于绝大多数场景）
echo 1 | sudo tee /sys/bus/pci/rescan
```

## 2. SMART、日志与健康监控

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-HLT-001 | SMART/NVMe 健康基线 | `nvme smart-log "$DEV"; nvme error-log "$DEV"; smartctl -x "$DEV"; nvme self-test-log "$DEV"` | critical warning=0；media/errors 无增长；温度和百分比寿命在规格内 |
| SSD-HLT-002 | 厂商附加健康日志 | `nvme get-log "$DEV" --log-id=0xc0 --log-len=736 --raw-bin=c0.bin; smartctl -a "$DEV" | tee baseline.smart.txt` | 能采集到日志；保存基线并建立前后差异文件 |
| SSD-HLT-003 | 短/扩展自检 | NVMe：`nvme device-self-test "$DEV" --self-test-code=1; nvme self-test-log "$DEV"`；SATA：`sudo smartctl -t short "$DEV"; sudo smartctl -l selftest "$DEV"` | 任务启动成功，最终结果无 failure；过程中无不可纠正错误 |
```bash
[root@worker ~]# nvme device-self-test /dev/nvme3n1 --self-test-code=1
Short Device self-test started
[root@worker ~]# nvme self-test-log /dev/nvme3n1 |head -15
Device Self Test Log for NVME device:nvme3n1
Current operation  : 0
Current Completion : 0%
Self Test Result[0]:
  Operation Result             : 0
  Self Test Code               : 1
  Valid Diagnostic Information : 0
  Power on hours (POH)         : 0x2988
  Vendor Specific              : 0 0
Self Test Result[1]:
  Operation Result             : 0
  Self Test Code               : 2
  Valid Diagnostic Information : 0
  Power on hours (POH)         : 0x2988
  Vendor Specific              : 0 0
  ```

| SSD-HLT-004 | SMART 厂商状态清理 | 仅在目标固件明确允许时使用厂商底层 Vendor 命令；执行前保存 NVMe/SAS 原始 SMART：`nvme smart-log "$DEV" > before-smart.txt` 或 `smartctl -d scsi -a "$DEV" > before-smart.txt`；清理后再次采集并对比 | 只在明确允许的 DFX 固件执行；不通过脚本或封装接口清理，禁止用清理掩盖真实故障 |
| SSD-HLT-005 | 盘端日志/BBT采集 | NVMe：`nvme get-log "$DEV" -i 0xc0 -l 736 -b > nvme-c0.bin; nvme get-log "$DEV" -i 0xca -l 4096 -b > nvme-debug.bin`; SAS：`sg_logs -p 0x32 "$DEV" -H -b > sas32.bin; sg_logs -p 0x34 "$DEV" -H -b > sas34.bin; sg_logs -p 0x35 "$DEV" -H -b > sas35.bin; sg_logs -p 0x37 "$DEV" -H -b > sas37.bin` | 原始日志完整保存；BBT、SMART、错误日志可读；命名包含 SN、固件、接口和时间，禁止覆盖历史日志 |

## 3. 数据完整性与 NVMe 协议命令
| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-NVME-001 | Write/Read/Compare 基础 | `truncate -s 4096 data.bin; printf 'NVMe-SSD-Test-Pattern' | dd of=data.bin bs=4096 conv=notrunc status=none; nvme write "$DEV" -s 0 -c 7 -z 4k -d data.bin; nvme read "$DEV" -s 0 -c 7 -z 4k -d read.bin; cmp data.bin read.bin; nvme compare "$DEV" -s 0 -c 7 -z 4k -d data.bin` | cmp 无差异；Compare 返回 Success；无越界覆盖 |
| SSD-NVME-002 | Flush 持久化 | `sync; nvme flush "$NAMESPACE" -n 1` | Flush 成功，之后读回的数据与提交数据一致 |
| SSD-NVME-003 | Write Zeroes | `nvme write-zeroes "$DEV" -s 0 -c 7; nvme read "$DEV" -s 0 -c 7 -z 4k -d zero.bin; od -An -tx1 -N4096 zero.bin` | 指定范围全零（若固件支持语义），非目标范围不变 |
| SSD-NVME-004 | DSM/Deallocate/TRIM | `nvme dsm "$DEV" -d 1 -s 0 -c 7; nvme read "$DEV" -s 0 -c 7 -z 4k -d dealloc.bin` | DSM 返回成功；释放后读回行为符合盘规格或 namespace 用零语义 |
| SSD-NVME-005 | Admin log 读取 | `nvme list; nvme smart-log "$DEV"; nvme error-log "$DEV"; nvme effects-log "$DEV"` | 不影响数据；多次读取一致且状态码均为成功 |

注意：以上 Write/Read/Compare 会写目标盘；应先确认 `$DEV` 未挂载且设备专用于测试。

## 4. 跨边界与未对齐 IO

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-BDY-001 | 4K 对齐基线 | `fio --name=align4k --filename="$DEV" --rw=randwrite --ioengine=libaio --direct=1 --bs=4k --size="$DEV_SIZE" --offset=0 --iodepth=32 --numjobs=4 --time_based --runtime=300 --group_reporting --output-format=json+` | 基线 IOPS/延迟记录完整，无超时或异常退出 |
```bash
[root@worker /]# fio --name=align4k --filename=/dev/nvme3n1 --rw=randwrite --ioengine=libaio --direct=1 --bs=4k --size=1G --offset=0 --iodepth=32 --numjobs=4 --time_based --runtime=300 --group_reporting --output-format=json+
align4k: (g=0): rw=randwrite, bs=4K-4K/4K-4K/4K-4K, ioengine=libaio, iodepth=32
...
fio-2.1.13
Starting 4 processes
Jobs: 4 (f=4): [w(4)] [100.0% done] [0KB/1913MB/0KB /s] [0/490K/0 iops] [eta 00m:00s]
align4k: (groupid=0, jobs=4): err= 0: pid=633050: Tue Dec  1 14:55:56 2026
  write: io=549785MB, bw=1832.7MB/s, iops=469147, runt=300001msec
    slat (usec): min=0, max=950, avg= 3.47, stdev= 1.48
    clat (usec): min=0, max=4716, avg=268.93, stdev=271.51
     lat (usec): min=6, max=4717, avg=272.54, stdev=271.49
    clat percentiles (usec):
     |  1.00th=[    8],  5.00th=[   12], 10.00th=[   19], 20.00th=[   34],
     | 30.00th=[   63], 40.00th=[  122], 50.00th=[  209], 60.00th=[  278],
     | 70.00th=[  358], 80.00th=[  454], 90.00th=[  612], 95.00th=[  772],
     | 99.00th=[ 1224], 99.50th=[ 1448], 99.90th=[ 1912], 99.95th=[ 2128],
     | 99.99th=[ 2544]
    bw (KB  /s): min=270328, max=697872, per=25.66%, avg=481469.42, stdev=77710.23
    lat (usec) : 2=0.01%, 4=0.01%, 10=2.74%, 20=7.70%, 50=15.67%
    lat (usec) : 100=10.69%, 250=19.25%, 500=27.50%, 750=11.02%, 1000=3.44%
    lat (msec) : 2=1.92%, 4=0.07%, 10=0.01%
  cpu          : usr=7.11%, sys=39.55%, ctx=14994092, majf=0, minf=2874
  IO depths    : 1=0.1%, 2=0.1%, 4=0.1%, 8=0.1%, 16=0.1%, 32=100.0%, >=64=0.0%
     submit    : 0=0.0%, 4=100.0%, 8=0.0%, 16=0.0%, 32=0.0%, 64=0.0%, >=64=0.0%
     complete  : 0=0.0%, 4=100.0%, 8=0.0%, 16=0.0%, 32=0.1%, 64=0.0%, >=64=0.0%
     issued    : total=r=0/w=140744845/d=0, short=r=0/w=0/d=0
     latency   : target=0, window=0, percentile=100.00%, depth=32

Run status group 0 (all jobs):
  WRITE: io=549785MB, aggrb=1832.7MB/s, minb=1832.7MB/s, maxb=1832.7MB/s, mint=300001msec, maxt=300001msec

Disk stats (read/write):
  nvme3n1: ios=23484/140742313, merge=0/0, ticks=4278/34673404, in_queue=34677683, util=100.00%
```

| SSD-BDY-002 | 4K 跨边界 | `fio --name=cross4k --filename="$DEV" --rw=randwrite --ioengine=libaio --direct=1 --bs=4k --size="$DEV_SIZE" --offset=512 --iodepth=32 --numjobs=4 --time_based --runtime=300 --group_reporting --output-format=json+` | 数据一致；跨边界与对齐基线差异在厂商规格内，一般不应出现断崖或静默数据损坏 |

```bash
[root@worker /]# fio --name=cross4k --filename=/dev/nvme3n1 --rw=randwrite --ioengine=libaio --direct=1 --bs=4k --size=1G --offset=512 --iodepth=32 --numjobs=4 -
-time_based --runtime=300 --group_reporting --output-format=json+
cross4k: (g=0): rw=randwrite, bs=4K-4K/4K-4K/4K-4K, ioengine=libaio, iodepth=32
...
fio-2.1.13
Starting 4 processes
Jobs: 4 (f=4): [w(4)] [100.0% done] [0KB/329.5MB/0KB /s] [0/84.4K/0 iops] [eta 00m:00s]
cross4k: (groupid=0, jobs=4): err= 0: pid=635108: Tue Dec  1 15:02:58 2026
  write: io=85025MB, bw=290216KB/s, iops=72554, runt=300003msec
    slat (usec): min=0, max=409, avg= 3.90, stdev= 1.60
    clat (usec): min=1, max=10782, avg=1759.84, stdev=1879.56
     lat (usec): min=8, max=10785, avg=1763.89, stdev=1879.52
    clat percentiles (usec):
     |  1.00th=[   10],  5.00th=[   17], 10.00th=[   26], 20.00th=[   55],
     | 30.00th=[  129], 40.00th=[  334], 50.00th=[  836], 60.00th=[ 1912],
     | 70.00th=[ 2896], 80.00th=[ 3696], 90.00th=[ 4576], 95.00th=[ 5216],
     | 99.00th=[ 6496], 99.50th=[ 6944], 99.90th=[ 7904], 99.95th=[ 8160],
     | 99.99th=[ 8896]
    bw (KB  /s): min=42406, max=124279, per=25.10%, avg=72839.54, stdev=16230.12
    lat (usec) : 2=0.01%, 10=0.75%, 20=6.04%, 50=11.74%, 100=8.89%
    lat (usec) : 250=10.59%, 500=3.88%, 750=4.98%, 1000=4.86%
    lat (msec) : 2=9.07%, 4=23.25%, 10=15.94%, 20=0.01%
  cpu          : usr=1.23%, sys=7.19%, ctx=5009430, majf=0, minf=758
  IO depths    : 1=0.1%, 2=0.1%, 4=0.1%, 8=0.1%, 16=0.1%, 32=100.0%, >=64=0.0%
     submit    : 0=0.0%, 4=100.0%, 8=0.0%, 16=0.0%, 32=0.0%, 64=0.0%, >=64=0.0%
     complete  : 0=0.0%, 4=100.0%, 8=0.0%, 16=0.0%, 32=0.1%, 64=0.0%, >=64=0.0%
     issued    : total=r=0/w=21766422/d=0, short=r=0/w=0/d=0
     latency   : target=0, window=0, percentile=100.00%, depth=32

Run status group 0 (all jobs):
  WRITE: io=85025MB, aggrb=290216KB/s, minb=290216KB/s, maxb=290216KB/s, mint=300003msec, maxt=300003msec

Disk stats (read/write):
  nvme3n1: ios=3745/22444071, merge=0/0, ticks=566/38238284, in_queue=38238849, util=100.00%
```

| SSD-BDY-003 | 128K 未对齐 | `fio --name=cross128k --filename="$DEV" --rw=write --ioengine=libaio --direct=1 --bs=128k --size="$DEV_SIZE" --offset=4k --iodepth=32 --time_based --runtime=300 --group_reporting --output-format=json+` | 返回正常；跨 Flash Block/Super Block 时无异常 RMW 毛刺、超时或数据覆盖 |

```bash
[root@worker ~]# fio --name=cross128k --filename=/dev/nvme3n1 --rw=write --ioengine=libaio --direct=1 --bs=12
8k --size=1G --offset=4k --iodepth=32 --time_based --runtime=300 --group_reporting --output-format=json+
cross128k: (g=0): rw=write, bs=128K-128K/128K-128K/128K-128K, ioengine=libaio, iodepth=32
fio-2.1.13
Starting 1 process
Jobs: 1 (f=1): [W(1)] [100.0% done] [0KB/1891MB/0KB /s] [0/15.2K/0 iops] [eta 00m:00s]
cross128k: (groupid=0, jobs=1): err= 0: pid=774851: Wed Dec  2 14:42:18 2026
  write: io=566897MB, bw=1889.7MB/s, iops=15117, runt=300003msec
    slat (usec): min=3, max=99, avg= 8.07, stdev= 1.51
    clat (usec): min=163, max=6751, avg=2107.29, stdev=313.49
     lat (usec): min=170, max=6762, avg=2115.52, stdev=313.52
    clat percentiles (usec):
     |  1.00th=[ 1192],  5.00th=[ 1688], 10.00th=[ 1816], 20.00th=[ 1912],
     | 30.00th=[ 1976], 40.00th=[ 2040], 50.00th=[ 2096], 60.00th=[ 2160],
     | 70.00th=[ 2224], 80.00th=[ 2288], 90.00th=[ 2416], 95.00th=[ 2608],
     | 99.00th=[ 3088], 99.50th=[ 3312], 99.90th=[ 3856], 99.95th=[ 4080],
     | 99.99th=[ 4576]
    bw (MB  /s): min= 1616, max= 2040, per=99.79%, avg=1885.66, stdev=81.58
    lat (usec) : 250=0.08%, 500=0.05%, 750=0.05%, 1000=0.04%
    lat (msec) : 2=34.13%, 4=65.59%, 10=0.06%
  cpu          : usr=4.08%, sys=8.95%, ctx=2354183, majf=0, minf=1070
  IO depths    : 1=0.1%, 2=0.1%, 4=0.1%, 8=0.1%, 16=0.2%, 32=99.6%, >=64=0.0%
     submit    : 0=0.0%, 4=100.0%, 8=0.0%, 16=0.0%, 32=0.0%, 64=0.0%, >=64=0.0%
     complete  : 0=0.0%, 4=100.0%, 8=0.0%, 16=0.0%, 32=0.1%, 64=0.0%, >=64=0.0%
     issued    : total=r=0/w=4535176/d=0, short=r=0/w=0/d=0
     latency   : target=0, window=0, percentile=100.00%, depth=32

Run status group 0 (all jobs):
  WRITE: io=566897MB, aggrb=1889.7MB/s, minb=1889.7MB/s, maxb=1889.7MB/s, mint=300003msec, maxt=300003msec

Disk stats (read/write):
  nvme3n1: ios=27785/9069253, merge=0/0, ticks=7173/10418225, in_queue=10425398, util=100.00%
```

| SSD-BDY-004 | NVMe 直接跨边界 | `truncate -s 4096 data.bin; nvme write "$DEV" -s 1 -c 7 -z 4k -d data.bin; nvme read "$DEV" -s 1 -c 7 -z 4k -d read.bin; cmp data.bin read.bin` | 短长度/起始 LBA 未对齐时仍能完整读回，不修改相邻 LBA |

```bash
# NVMe 数据通路完整性验证（Write-Read-Verify）的最小化测试用例
[root@worker /]# truncate -s 4096 data.bin
[root@worker /]# 
[root@worker /]# nvme write /dev/nvme1n1 -s 1 -c 7 -z 4k -d data.bin
write: Success
[root@worker /]# 
[root@worker /]# nvme read /dev/nvme1n1 -s 1 -c 7 -z 4k -d read.bin
read: Success
[root@worker /]# cmp read.bin data.bin 
```

## 5. 预处理与稳态性能

### 5.1 安全擦除/预处理

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-PRE-001 | NVMe Format/Sanitize | 快速：`nvme format "$DEV" --ses=1`; 彻底：`nvme sanitize "$DEV" --sanact=2`，如需轮询：`nvme sanitize-log "$DEV"` | 仅在批准测试盘执行；命令成功且端到端日志无失败；后续识别和容量正常 |
```bash
[root@worker /]# nvme format /dev/nvme1n1 --ses=1
You are about to format nvme1n1, namespace 0x1.
Namespace nvme1n1 has parent controller(s):nvme1

WARNING: Format may irrevocably delete this device's data.
You have 10 seconds to press Ctrl-C to cancel this operation.

Use the force [--force|-f] option to suppress this warning.
Sending format operation ... 
Success formatting namespace:1
[root@worker /]# nvme sanitize /dev/nvme1n1 --sanact=2
[root@worker /]# 
```

| SSD-PRE-002 | SATA Secure Erase | `sudo hdparm -I "$DEV" | grep -A8 Security; sudo hdparm --user-master u --security-set-pass p "$DEV"; sudo hdparm --user-master u --security-erase p "$DEV"` | 固件支持时擦除成功；执行后重新确认 Identify/SMART |
| SSD-PRE-003 | 顺序预处理 2 倍容量 | `fio --name=seq_precondition --filename="$DEV" --rw=write --ioengine=libaio --direct=1 --bs=128k --size=100% --loop=2 --iodepth=128 --numjobs=1 --group_reporting --output-format=json+` | 全盘两轮顺序写完成；无 I/O error，准备进入随机预处理 |
| SSD-PRE-004 | 随机预处理 2 倍容量 | `fio --name=rand_precondition --filename="$DEV" --rw=randwrite --ioengine=libaio --direct=1 --bs=4k --size=100% --loop=2 --iodepth=32 --numjobs=4 --group_reporting --output-format=json+` | 两倍容量随机写完成；过高温度或寿命消耗需中止并冷却 |

格式化和预处理只能在最终确认的测试盘上执行；每次操作前后保存 SN 和 SMART 基线。

### 5.2 性能矩阵

| 用例 ID | 场景 | 命令模板 | 判定项 |
|---|---|---|---|
| SSD-PER-001 | 顺序读 | `fio --name=seq_read --filename="$DEV" --rw=read --bs=1m --size=100G --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=$TEST_RUNTIME --group_reporting --output-format=json+` | MB/s、平均/尾延迟；与容量和接口带宽约束一致 |
| SSD-PER-002 | 顺序写 | `fio --name=seq_write --filename="$DEV" --rw=write --bs=1m --size=100G --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=$TEST_RUNTIME --group_reporting --output-format=json+` | MB/s、写后性能衰减、温度和 SMART 错误 |
| SSD-PER-003 | 随机读 4K | `fio --name=rand_read4k --filename="$DEV" --rw=randread --bs=4k --size=100G --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=$TEST_RUNTIME --group_reporting --output-format=json+` | IOPS、P50/P99/P99.99；无超时、系统 I/O 等待异常 |
| SSD-PER-004 | 随机写 4K | `fio --name=rand_write4k --filename="$DEV" --rw=randwrite --bs=4k --size=100G --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=$TEST_RUNTIME --group_reporting --output-format=json+` | IOPS、P99/P99.99；随机写稳态收敛 |
| SSD-PER-005 | 混合读写 70/30 | `fio --name=rand_rw7030 --filename="$DEV" --rw=randrw --rwmixread=70 --bs=8k --size=100G --iodepth=32 --numjobs=16 --ioengine=libaio --direct=1 --time_based --runtime=$TEST_RUNTIME --group_reporting --output-format=json+` | 综合 IOPS、读/写分离吞吐、切换时尾延迟 |
| SSD-PER-006 | 混合读写 50/50 | `fio --name=rand_rw5050 --filename="$DEV" --rw=randrw --rwmixread=50 --bs=4k --size=100G --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=$TEST_RUNTIME --group_reporting --output-format=json+` | 综合 IOPS、性能对称性、延迟抖动 |
| SSD-PER-007 | QoS 长尾 | `fio --name=qos --filename="$DEV" --rw=randread --bs=4k --size=100G --iodepth=1 --ioengine=libaio --direct=1 --time_based --runtime=3600 --group_reporting --lat_percentiles=1 --percentile_list=50:90:99:99.9:99.99:99.999` | P99.9999、最大延迟和超时；不以平均 IOPS 作为唯一结果 |
| SSD-PER-008 | 队列深度缩放 | 对 `QD=1,4,16,32,64,128` 分别运行：`fio --name=qd${QD} --filename="$DEV" --rw=randread --bs=4k --size=100G --iodepth=${QD} --ioengine=libaio --direct=1 --time_based --runtime=300 --group_reporting` | 延迟随深度变化合理；达到饱和后无异常毛刺 |

### 5.3 稳态判定与一致性

```bash
# fio 内置 5 分钟窗口稳态检测示例
fio --name=steady_iops --filename=/dev/nvme3n1 --rw=randwrite --bs=4k --size=100% \
    --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=43200 \
    --group_reporting --steadystate=iops_slope:0.1 --ss_dur=300s

# 反复采样或手工记录 5 个窗口
for i in 1 2 3 4 5; do
  fio --name=steady_cycle_${i} --filename="$DEV" --rw=randwrite --bs=4k --size=100% \
      --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=600 \
      --group_reporting --output-format=json+ | tee steady_${i}.json
done
```

稳态判定：测量窗口内极差不超过平均值 20%，拟合斜率变化不超过平均值 10%；工程场景可采用更严格的最后 5 分钟正负 10% 极差、正负 5%斜率。未达到时继续测试，最长按方案 12 小时评估。

## 6. 满盘、TRIM、GC 与长期一致性

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-GC-001 | 满盘随机写 | `fio --name=full_dirty --filename="$DEV" --rw=randwrite --bs=4k --size=100% --iodepth=64 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=7200 --group_reporting` | 盘空间已保留但目标装置保持在工作负载范围内；GC 无死锁、I/O hang 或异常复位 |
| SSD-GC-002 | DSM/TRIM 后恢复 | 对分区执行 `sudo blkdiscard "$DEV"` 或文件系统挂载后 `sudo fstrim -v /mnt/test`，然后重复随机写 | Trim/Discard 成功；性能或空间回收恢复到合理水平；无 I/O 或容量漂移 |
| SSD-GC-003 | 一致性长稳 | `fio --name=consistency --filename="$DEV" --rw=randrw --rwmixread=70 --bs=4k --size=100% --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=86400 --group_reporting --write_lat_log=longlat --write_bw_log=longbw --write_iops_log=longiops --log_avg_msec=300` | 每 5 分钟采样；无周期性掉崖、长期温度降频、SMART 错误增长或吞吐异常 |
| SSD-GC-004 | 切换读写比例 | 依次执行 100/0、70/30、50/50、30/70、0/100：`fio --name=mix_${R} --filename="$DEV" --rw=randrw --rwmixread=$R --bs=8k --size=100G --iodepth=32 --ioengine=libaio --direct=1 --time_based --runtime=600 --group_reporting` | 比例切换后均能恢复至稳定状态；无 I/O hang 或尾延迟断崖 |

## 7. 温度、功耗、老化与寿命

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-RDT-001 | 基线温度采集 | `watch -n 5 'nvme smart-log "$DEV" | grep -i temperature; sensors 2>/dev/null'` | 温度数据可读；不超过厂商工作温度规格；散热被包含在测试报告 |
| SSD-RDT-002 | 满负载温度老化 | `fio --name=thermal --filename="$DEV" --rw=randrw --rwmixread=70 --bs=4k --size=100% --iodepth=64 --numjobs=16 --ioengine=libaio --direct=1 --time_based --runtime=28800 --group_reporting` | 持续运行无 Thermal Throttling、media error 增长或硬件降速异常 |
```bash
[root@worker /]# nvme smart-log  /dev/nvme3n1 |grep -i temp
temperature                             : 33 C (306 Kelvin)
Warning Temperature Time                : 0
Critical Composite Temperature Time     : 0
[root@worker /]# 
[root@worker /]# nvme smart-log  /dev/nvme1n1 |grep -i temp
temperature                             : 44 C (317 Kelvin)
Warning Temperature Time                : 2
Critical Composite Temperature Time     : 0
Temperature Sensor 1           : 57 C (330 Kelvin)
Temperature Sensor 2           : 48 C (321 Kelvin)
Temperature Sensor 3           : 33 C (306 Kelvin)

[root@worker /]# fio --name=thermal --filename=/dev/nvme3n1 --rw=randrw --rwmixread=70 --bs=4k --size=100% --iodepth=64 --numjobs=16 --ioengine=libaio --direct=1 --time_based --runtime=280 --group_reporting
thermal: (g=0): rw=randrw, bs=4K-4K/4K-4K/4K-4K, ioengine=libaio, iodepth=64
...
fio-2.1.13
Starting 16 processes
Jobs: 16 (f=15): [m(16)] [3.3% done] [2186MB/932.9MB/0KB /s] [560K/239K/0 iops] [eta 02h:15m:13s]
thermal: (groupid=0, jobs=16): err= 0: pid=636341: Tue Dec  1 15:13:49 2026
  read : io=644364MB, bw=2301.3MB/s, iops=589124, runt=280004msec
    slat (usec): min=0, max=130, avg= 1.84, stdev= 0.82
    clat (usec): min=5, max=6409, avg=966.36, stdev=480.27
     lat (usec): min=7, max=6411, avg=968.37, stdev=480.23
    clat percentiles (usec):
     |  1.00th=[  426],  5.00th=[  474], 10.00th=[  510], 20.00th=[  572],
     | 30.00th=[  644], 40.00th=[  732], 50.00th=[  828], 60.00th=[  948],
     | 70.00th=[ 1096], 80.00th=[ 1304], 90.00th=[ 1624], 95.00th=[ 1992],
     | 99.00th=[ 2544], 99.50th=[ 2704], 99.90th=[ 3120], 99.95th=[ 3280],
     | 99.99th=[ 3696]
    bw (KB  /s): min=71136, max=421408, per=6.25%, avg=147204.17, stdev=32908.06
  write: io=276042MB, bw=985.87MB/s, iops=252377, runt=280004msec
    slat (usec): min=0, max=79, avg= 1.88, stdev= 0.84
    clat (usec): min=5, max=7519, avg=1793.66, stdev=981.05
     lat (usec): min=8, max=7521, avg=1795.71, stdev=981.03
    clat percentiles (usec):
     |  1.00th=[  450],  5.00th=[  510], 10.00th=[  564], 20.00th=[  732],
     | 30.00th=[  964], 40.00th=[ 1320], 50.00th=[ 1768], 60.00th=[ 2192],
     | 70.00th=[ 2480], 80.00th=[ 2736], 90.00th=[ 3056], 95.00th=[ 3408],
     | 99.00th=[ 3952], 99.50th=[ 4192], 99.90th=[ 4640], 99.95th=[ 4832],
     | 99.99th=[ 5280]
    bw (KB  /s): min=30208, max=180696, per=6.25%, avg=63061.10, stdev=14104.03
    lat (usec) : 10=0.01%, 20=0.01%, 50=0.01%, 100=0.02%, 250=0.09%
    lat (usec) : 500=7.07%, 750=28.47%, 1000=18.47%
    lat (msec) : 2=28.98%, 4=16.61%, 10=0.27%
  cpu          : usr=4.71%, sys=13.12%, ctx=176283111, majf=0, minf=2173
  IO depths    : 1=0.1%, 2=0.1%, 4=0.1%, 8=0.1%, 16=0.1%, 32=0.1%, >=64=100.0%
     submit    : 0=0.0%, 4=100.0%, 8=0.0%, 16=0.0%, 32=0.0%, 64=0.0%, >=64=0.0%
     complete  : 0=0.0%, 4=100.0%, 8=0.0%, 16=0.0%, 32=0.0%, 64=0.1%, >=64=0.0%
     issued    : total=r=164957117/w=70666673/d=0, short=r=0/w=0/d=0
     latency   : target=0, window=0, percentile=100.00%, depth=64

Run status group 0 (all jobs):
   READ: io=644364MB, aggrb=2301.3MB/s, minb=2301.3MB/s, maxb=2301.3MB/s, mint=280004msec, maxt=280004msec
  WRITE: io=276042MB, aggrb=985.87MB/s, minb=985.87MB/s, maxb=985.87MB/s, mint=280004msec, maxt=280004msec

Disk stats (read/write):
  nvme3n1: ios=164951077/70663569, merge=0/0, ticks=159190165/126641372, in_queue=285831536, util=100.00%
```

| SSD-RDT-003 | 温箱高温循环 | 温箱按规格设 60~85°C，盘在受控负载下运行；每小时采集 `nvme smart-log` 和 fio 结果 | 无因过温导致枚举丢失、降速或不可恢复 I/O 错误；结果符合盘规格 |
| SSD-RDT-004 | BIST 老化 | NVMe：先设置轮数 `nvme admin-passthru "$DEV" -o 0xc5 -4 0x40 -l 256 -6 0x0c000B -7 0x0a -w -t 12000`，再回读 `nvme admin-passthru "$DEV" -o 0xc2 -4 0x40 -l 256 -6 0x30000B -r -b -t 12000`；设置标记 `... -6 0x04000B`，启动 `... -6 0x07000B`；SAS 对应将 opcode 改为厂商规定的 `sg_raw` vendor frame | BIST 轮数回读等于设定值；各轮无故障；启动、温度、轮数、结果和 BBT 均用底层 Vendor 命令核对 |
| SSD-RDT-005 | 长稳老化 | `fio --name=aging --filename="$DEV" --rw=randrw --rwmixread=70 --bs=4k --size=100G --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=172800 --group_reporting` | 数据保持、SMART 剩余寿命、媒体错误和性能曲线符合规格 |
| SSD-RDT-006 | TBW 耐久度 | 按标称 TBW 分阶段运行随机/顺序写，并逐阶段采集 `nvme smart-log`；不建议在通用项目里直接耗尽未知 TBW | Percentage Used 按比例增长；无不可纠正 ECC/media error；性能衰减与厂商 TBW 说明一致 |

## 8. 异常掉电与数据保持

| 用例 ID | 用例名称 | 方法/命令/流程 | 通过标准 |
|---|---|---|---|
| SSD-PWR-001 | Flush 后掉电恢复 | 在持续写入负载中执行 `nvme flush`，通过掉电仪随机断电，重新上电；运行 `nvme list; nvme smart-log` | 复电枚举正常；已提交数据可读，未提交数据不产生脏写或文件系统损坏 |
| SSD-PWR-002 | 随机掉电 100+ | 使用掉电测试仪，在不同 IO 阶段循环断电不少于 100 次；企业盘建议 1000 次，并记录第几次失败 | 无设备枚举失败；无 namespace 容量变化；复电后可完成读回校验和自检 |
| SSD-PWR-003 | 文件系统掉电校验 | 创建测试文件：`sudo dd if=/dev/urandom of=/mnt/test/test.bin bs=1M count=4096 conv=fsync status=progress; sha256sum /mnt/test/test.bin > /tmp/test.sha256`；掉电后：`sha256sum -c /tmp/test.sha256; sudo fsck -n <文件系统设备>` | 无需重新格式化；已提交文件 SHA 一致；文件系统没有未修复的脏状态 |
| SSD-PWR-004 | 休眠唤醒 S3/S4 | S3：`sudo systemctl suspend`; 每轮唤醒后 `lsblk; nvme list; nvme smart-log "$DEV"; fio --name=wakeup --filename="$DEV" --rw=read --bs=4k --size=1G --iodepth=1 --ioengine=libaio --direct=1 --runtime=60 --time_based --group_reporting`；S4：`sudo systemctl hibernate`，唤醒后重复上述检查 | 唤醒响应符合时限（建议 <2 秒），无链路重置或 I/O timeout；连续唤醒不累积异常；该用例不调用任何测试脚本 |

以上掉电测试必须使用受控掉电仪和测试盘，严禁在业务系统执行。

## 9. 固件升级与兼容性

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-FW-001 | 固件升级前基线 | `nvme id-ctrl "$NAMESPACE"; nvme list; nvme smart-log "$DEV"; nvme error-log "$DEV"` | 基线文件保存；固件包、PN、SN 和盘型匹配 |
| SSD-FW-002 | NVMe 固件升级 | `nvme fw-download -f firmware.bin "$DEV"; nvme fw-activate -s 1 -a 0 "$DEV"; nvme reset "$DEV"`；激活和提交位选择应按厂商说明调整 | 升级后 SN/容量不变；新 FR 可识别；重启后健康基线正常 |
| SSD-FW-003 | NVMe/SAS 固件分层升级 | NVMe：按厂商镜像分块执行 `nvme fw-download -f firmware.bin "$DEV"`，激活后 `nvme fw-activate -s 1 -a 0 "$DEV"; nvme reset "$DEV"`；SAS：按厂商手册使用 `sg_write_buffer -I firmware.bin -m 0 -b -l <size> "$DEV"` 或标准模式分块写入，再执行 HBA/Vendor Reset | 固件包、目标盘型、固件分块偏移和目标 slot 均匹配；升级前后 SN/容量不变；不使用封装脚本或未知 vendor opcode |
| SSD-FW-004 | 固件回退 | NVMe 按厂商支持 slot 下载并激活旧固件；SAS 使用厂商认证的 `sg_write_buffer` 分块写入，随后执行规定的 reset | 回退后识别、容量、SMART 和基本 fio 验证通过；旧固件固件签名和盘型版本有效 |
| SSD-FW-005 | 电源模式切换 | NVMe/FT Vendor：先读取固件类型，再按厂商 opcode 写入 DEBUG/NORMAL 状态；SAS 使用对应 `sg_raw` SET frame；切换后读取状态值确认 | 仅 DFX 固件执行；切换前后枚举正常；模式、上下电状态和基本 IO 通过底层状态值确认 |
| SSD-FW-006 | DDR 初始化 | NVMe：`nvme admin-passthru "$DEV" -o 0xc5 -6 0x09000B -t 12000`启动 DDR IC，随后 `-6 0x1a000B -r -b`轮询；启动 DDR IO 使用 subopcode `0a000B`，轮询 `1b000B`；SAS 将同组 subopcode 替换为厂商规定的 `sg_raw` frame | 仅 FT 固件执行；结果读取成功且不超时；不使用封装脚本，不猜测厂商返回字段 |

## 10. FT1、DDR、BIST 与盘端维护

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-FT-001 | 查看在位盘与固件 | NVMe：`nvme list; nvme id-ctrl "$NAMESPACE"; nvme id-ns "$DEV"`; SAS：`sg_map -x; sg_inq "$DEV"; sg_readcap --long "$DEV"` | 槽位、SN、容量、固件、接口和链路映射一致；不读取封装脚本状态 |
| SSD-FT-002 | FT1 | 首先直接确认 FT 固件：NVMe `nvme admin-passthru "$DEV" -o 0xc2 -4 1 -6 0x2e0009 -l 4 -r -b`；再按厂商协议逐项执行 PN/SN、NOR、PCB、温度、电压、DDR、NAND、BBT 和 FT 日志 Vendor 命令，结果逐项保存 | FT1 各阶段均返回成功；未出现 DDR/NAND/BBT 建表失败；所有原始返回和时间戳保存为证据 |
| SSD-FT-003 | DDR 初始化 | NVMe DDR IC：SET `0x09000B`，GET `0x1a000B`；DDR IO：SET `0x0a000B`，GET `0x1b000B`；SAS 使用厂商规定的对应 `sg_raw` frame | DDR IC/DDR IO 均回读成功；轮询间隔和超时符合厂商固件；不使用封装脚本 |
| SSD-FT-004 | BIST 老化 | NVMe：SET 轮数 `0x0c000B`、标记 `0x04000B`、启动 `0x07000B`；轮数 GET `0x30000B`，状态 GET `0x0e000B`；SAS 使用对应 `sg_raw` frame | 回读老化轮数、状态、温度、轮数、DDR/NAND/NOR/新坏块等结果均成功；逐轮日志保存 |
| SSD-FT-005 | 清除 BIST 结果 | NVMe 仅在 FT 固件许可时执行厂商定义的 subopcode `0x23000B` 清结果；SAS 使用对应厂商 `sg_raw` SET | 清理成功后回读结果确认；不能使用脚本或封装入口代替底层返回检查 |
| SSD-FT-006 | log/BBT 收集 | NVMe 逐偏移执行厂商规定的 vendor GET；原始 BBT 用 `nvme admin-passthru -o 0xc2 -6 0x6f0006` 和分片 `0x720006` 保存；SAS 使用对应 `sg_logs`、`sg_raw` 分片读取；文件按 SN/Firmware/Date 命名 | 原始日志、BBT、SMART 和 coredump 分片完整；每个偏移、长度、状态码可核对，不依赖 tar 或脚本生成 |

## 11. NVMe、SAS、SATA 分接口专项测试

### 11.1 NVMe 专项用例

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-NVME-INT-001 | Namespace 与 Controller 枚举 | `nvme list; nvme list-subsys; nvme id-ctrl "$NAMESPACE"; nvme id-ns "$DEV"` | Controller/namespace 数量、serial、model、size、sector size 和挂载节点一致；namespace 状态正常 |
| SSD-NVME-INT-002 | PCIe 链路与 NUMA | `lspci -vv -d ::0108; nvme list-subsys -o json; cat /sys/block/${DEV##*/}/device/device/numa_node 2>/dev/null` | Lane/速率符合控制器能力；无训练失败、link flap、未解析地址或跨 NUMA 异常 |
| SSD-NVME-INT-003 | SMART 与 Vendor Log | `nvme smart-log "$DEV"; nvme error-log "$DEV"; nvme self-test-log "$DEV"; nvme get-log "$DEV" --log-id=0xc0 --log-len=736 --raw-bin=c0.bin` | Critical warning、media/error、temperature 和 percentage-used 均合理；vendor log 可读取且前后基线一致 |
| SSD-NVME-INT-004 | Namespace Admin 命令 | `nvme flush "$NAMESPACE" -n 1; nvme dsm "$DEV" -d 1 -s 0 -c 255; nvme compare "$DEV" -s 0 -c 7 -z 4k -d data.bin` | Flush、DSM 和 Compare 状态码成功；不影响其他 namespace 或相邻数据 |
| SSD-NVME-INT-005 | Format/Sanitize 差异测试 | `nvme format "$DEV" --ses=1; nvme sanitize "$DEV" --sanact=2; nvme sanitize-log "$DEV"` | 只在测试盘执行；Format/Sanitize 结束后容量和 namespace 正常，不可恢复期之前完成审批和备份 |
| SSD-NVME-INT-006 | 固件下载与重置 | `nvme fw-download -f firmware.bin "$DEV"; nvme fw-activate -s 1 -a 0 "$DEV"; nvme reset "$DEV"` | 固件/PN/盘型匹配；激活位选择正确；重置后节点恢复且基本 IO 和 SMART 正常 |
| SSD-NVME-INT-007 | NVMe Reset 群组测试 | `nvme reset "$NAMESPACE"` 或热插拔控制器；再执行 `nvme list; nvme smart-log` | Controller reset/namespace reset 后不会枚举到错误 namespace；无 timeout、hang 或设备消失后无法恢复 |

### 11.2 SAS 专项用例

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-SAS-INT-001 | SAS拓扑与地址识别 | `sudo sg_map -x; sudo lsscsi -g; sudo sas2rha -o -v 2>/dev/null || true; sudo sg_inq -p 0x80 "$DEV"` | 盘符、SAS address、设备类型、SN、HBA、expander 和槽位对应一致，无重复地址 |
| SSD-SAS-INT-002 | SCSI Inquiry 与容量 | `sudo sg_inq "$DEV"; sudo sg_vpd -p 0xb1 "$DEV" 2>/dev/null || true; sudo sg_readcap --long "$DEV"` | Product/SN/Firmware/容量与盘标签一致；logical/physical block size 合理；未意外映射为单独逻辑卷 |
| SSD-SAS-INT-003 | SAS SMART/Logs | `sudo smartctl -d scsi -x "$DEV"; sudo sg_logs -p 0x32 "$DEV" -H; sudo sg_logs -p 0x34 "$DEV" -H; sudo sg_logs -p 0x35 "$DEV" -H; sudo sg_logs -p 0x37 "$DEV" -H` | Read/Write error、CRC、temperature、runtime、坏块、寿命和电容信息无异常增长 |
| SSD-SAS-INT-004 | SCSI 数据完整性 | `sudo sg_dd if=/dev/urandom of="$DEV" bs=4k count=1024 seek=0 oflag=direct 2>/dev/null || true; sudo sg_dd if="$DEV" of=read.bin bs=4k count=1024 skip=0 iflag=direct` | 仅测试盘；读回数据或已知 pattern 与源一致，无 sense key、重映射或越界写 |
| SSD-SAS-INT-005 | SAS Format/Sanitize | 使用厂商认可的 `sg_format`, 例如只读查询先 `sudo sg_format --help`; 厂商盘允许时再按设备手册执行格式化或 `sg_sanitize` | 先完成光盘无挂载确认和固件支持确认；格式化成功、size 不变，未出现介质挂起或 reset |
| SSD-SAS-INT-006 | SAS 固件升级 | 按厂商手册使用标准或厂商 `sg_write_buffer` 分段下载：`sudo sg_write_buffer -I firmware.bin -m 0 -l <段长度> "$DEV"`，分段偏移按说明设置，并在最后执行厂商规定的 reset；每段保存状态码和输出 | 固件匹配；升级前后 SN/容量一致；断电重识别成功；不使用未知 vendor opcode 或封装脚本 |
| SSD-SAS-INT-007 | SAS link 和宽带状态 | 检查 HBA/expander 和系统日志：`dmesg -T | tail -n 300; sudo sas2rha -o -v 2>/dev/null || true; sudo lspci -vvv` | 连接速率、宽度、拓扑未降速；无 SAS lost, SDI, STP/SMP 错误、link reset 或 expander 级错误 |

### 11.3 SATA 专项用例

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-SATA-INT-001 | ATA Identify 与容量 | `sudo hdparm -I "$DEV"; sudo smartctl -i -a "$DEV"; lsblk -b -o NAME,SIZE,MODEL,SERIAL,PHY_SEC,LOG_SEC,TRAN` | 容量、serial、firmware、SAT pass-through、TRIM、sector size 和接口识别一致 |
| SSD-SATA-INT-002 | ATA SMART 自检 | `sudo smartctl -H -A -l error "$DEV"; sudo smartctl -t short "$DEV"; sleep 120; sudo smartctl -l selftest "$DEV"` | Health PASS；reallocated/pending/uncorrectable 不增长；selftest 无 failure |
| SSD-SATA-INT-003 | SATA link 状态 | `sudo smartctl -l sataphy "$DEV" 2>/dev/null || sudo dmesg -T | grep -i -E 'ata|sata|link is down|error' | tail -n 300` | 链路速率符合标称，未出现 UDMA CRC、interface CRC、reset 或 link lost 增长 |
| SSD-SATA-INT-004 | SATA Trim 与擦除 | `sudo fstrim -v /mnt/test`; 低级擦除前确认支持：`sudo hdparm -I "$DEV" | grep -A8 Security`，再按厂商流程设置密码并安全擦除 | fstrim 成功；安全擦除仅测试盘执行；擦除后磁盘重识别且容量、SMART 基线正常 |
| SSD-SATA-INT-005 | SATA 电源状态 | `sudo hdparm -C "$DEV"; sudo hdparm -B 127 "$DEV"; sudo hdparm -y "$DEV"; sleep 5; sudo hdparm -C "$DEV"` | APST/standby 可进入和唤醒；唤醒无 reset、timeout 或状态位异常 |

```bash
(base) root@test-CS8260F:/test/disk_tool# sudo smartctl -t long /dev/sda 
smartctl 7.2 2020-12-30 r5155 [x86_64-linux-6.8.0-40-generic] (local build)
Copyright (C) 2002-20, Bruce Allen, Christian Franke, www.smartmontools.org

=== START OF OFFLINE IMMEDIATE AND SELF-TEST SECTION ===
Sending command: "Execute SMART Extended self-test routine immediately in off-line mode".
Drive command "Execute SMART Extended self-test routine immediately in off-line mode" successful.
Testing has begun.
Please wait 1 minutes for test to complete.
Test will complete after Fri Dec  4 14:14:01 2026 CST
Use smartctl -X to abort test.
(base) root@test-CS8260F:/test/disk_tool# sudo smartctl -l selftest /dev/sda
smartctl 7.2 2020-12-30 r5155 [x86_64-linux-6.8.0-40-generic] (local build)
Copyright (C) 2002-20, Bruce Allen, Christian Franke, www.smartmontools.org

=== START OF READ SMART DATA SECTION ===
SMART Self-test log structure revision number 1
Num  Test_Description    Status                  Remaining  LifeTime(hours)  LBA_of_first_error
# 1  Extended offline    Completed without error       00%        93         -
# 2  Short offline       Completed without error       00%        93         -
# 3  Short offline       Completed without error       00%        93         -

(base) root@test-CS8260F:/test/disk_tool# sudo smartctl -l sataphy /dev/sda 2>/dev/null
smartctl 7.2 2020-12-30 r5155 [x86_64-linux-6.8.0-40-generic] (local build)
Copyright (C) 2002-20, Bruce Allen, Christian Franke, www.smartmontools.org


(base) root@test-CS8260F:/test/disk_tool# hdparm -C /dev/sda 

/dev/sda:
 drive state is:  active/idle
(base) root@test-CS8260F:/test/disk_tool# hdparm -B 127 /dev/sda 

/dev/sda:
 setting Advanced Power Management level to 0x7f (127)
SG_IO: bad/missing sense data, sb[]:  70 00 05 00 00 00 00 0a 04 51 40 7f 21 04 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
 APM_level      = not supported
(base) root@test-CS8260F:/test/disk_tool# ^C
(base) root@test-CS8260F:/test/disk_tool# hdparm -y 127 /dev/sda 
127: No such file or directory
(base) root@test-CS8260F:/test/disk_tool# 
(base) root@test-CS8260F:/test/disk_tool# 
(base) root@test-CS8260F:/test/disk_tool# hdparm -C /dev/sda 

/dev/sda:
 drive state is:  active/idle
```
## 12. 软件 RAID 与硬件 RAID 专项测试

### 12.1 软件 RAID（mdadm）用例

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-RADM-001 | RAID 级别创建前检查 | `cat /proc/mdstat; sudo mdadm --detail --scan; lsblk -e7 -o NAME,PATH,SIZE,TYPE,FSTYPE,MOUNTPOINTS; sudo wipefs -n "$DEV"` | 明确所有成员未挂载、无已有元数据，目标阵列不是系统盘；操作前保存清单 |
| SSD-RADM-002 | 创建与同步 | RAID0：`sudo mdadm --create /dev/md0 --level=0 --raid-devices=2 /dev/sdb /dev/sdc`; RAID1：替换为 `--level=1`; RAID5/10 按成员数选择；创建后 `cat /proc/mdstat; sudo mdadm --detail /dev/md0` | 创建成功；同步状态、chunk、成员数和逻辑容量符合级别；无 degraded 或 missing member |
| SSD-RADM-003 | 文件系统与 fio | `sudo mkfs.ext4 -F /dev/md0; sudo mount /dev/md0 /mnt/raid; fio --name=raid_rw --directory=/mnt/raid --rw=randrw --rwmixread=70 --bs=4k --size=10G --iodepth=32 --numjobs=8 --ioengine=libaio --direct=1 --time_based --runtime=600 --group_reporting` | 创建、读写、fsync、IOPS/带宽和尾延迟符合阵列预期；无 I/O 错误 |
| SSD-RADM-004 | 单盘故障与降级 | `sudo mdadm --manage /dev/md0 --fail /dev/sdc; sudo mdadm --manage /dev/md0 --remove /dev/sdc; cat /proc/mdstat; sudo mdadm --detail /dev/md0` | RAID1/5/6/10 可按级别降级运行；数据校验通过；阵列状态明确，不假设所有 RAID 都支持容错 |
| SSD-RADM-005 | 重建与一致性校验 | `sudo mdadm --manage /dev/md0 --add /dev/sdc; watch -n 5 'cat /proc/mdstat';` 重建完成后校验文件 SHA 或 fio | 重建恢复、无数据丢失、重建速度和尾延迟有记录；完成后状态为 clean/synchronized |
| SSD-RADM-006 | 系统重启恢复 | 重启前 `sudo mdadm --detail --scan; sudo mdadm --wait-clean /dev/md0`，重启后 `sudo mdadm --assemble --scan; cat /proc/mdstat` | 数组自动或手动可恢复；成员顺序、UUID、逻辑设备名和文件系统一致 |
| SSD-RADM-007 | 清理阵列 | 卸载并仅清理测试阵列：`sudo umount /mnt/raid; sudo mdadm --stop /dev/md0; sudo mdadm --zero-superblock /dev/sdb /dev/sdc` | 不扫描或清除系统数组；测试成员不残留 RAID 元数据或挂载点 |

### 12.2 硬件 RAID/HBA 用例

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-RAID-001 | 控制器与磁盘枚举 | `sudo storcli /call show 2>/dev/null; sudo storcli /call/eall/sall show 2>/dev/null; sudo megacli -AdpAllInfo -aAll 2>/dev/null; sudo megacli -LdPdInfo -aAll 2>/dev/null` | 控制器、逻辑盘、成员盘、firmware、enclosure 和 slot 对应清楚；不要混淆逻辑盘 SN 与成员盘 SN |
| SSD-RAID-002 | Virtual Disk 创建 | 在厂商工具中创建 RAID0/1/5/6/10 VD，并保存`Create/Init/Rebuild`日志；创建后 `lsblk; nvme list; lsscsi` | VD 容量、strip size、write policy、cache 和成员盘符合批准配置；初始化完成后可枚举 |
| SSD-RAID-003 | JBOD/HBA直通模式 | 配置为 HBA/IT/Pass-through 后执行 `lsscsi; sg_map -x; nvme list` | 直通盘暴露真实型号和 SN；故障不被控制器缓存或映射掩盖 |
| SSD-RAID-004 | 降级与成员替换 | `storcli /c0/eall/sall show` 或厂商等价命令确认 failed/offline member；置故障并替换后观察重建日志 | 重建可恢复；数据校验通过；BBU/Cache 状态、重建速率和逻辑盘状态正常 |
| SSD-RAID-005 | 缓存策略一致性 | 在 Write Through/Write Back 下分别执行 fsync fio，断电后校验数据：`fio --name=raid_cache --filename="$DEV" --rw=randrw --rwmixread=70 --bs=4k --ioengine=libaio --direct=1 --iodepth=32 --time_based --runtime=600 --group_reporting` | 无脏数据、丢逻辑块或重复写；缓存策略和PLP配置通过掉电测试 |
| SSD-RAID-006 | 重建压力与尾延迟 | 重建期间运行轻量 70/30 fio；同时监控控制器日志、阵列状态、SMART 和温度 | 重建未导致阵列崩溃或长时间 I/O timeout；QoS 和尾延迟保持在约定范围内 |
| SSD-RAID-007 | 错误注入与热插拔 | 使用厂商工具将成员置 offline/foreign/unconfigured，并执行受控拔插或槽位下电上电；恢复后检查阵列 | 脱机、误拔和热插拔可恢复；无双盘误删、外国配置误应用或意外格式化 |

## 13. 跨平台与虚拟化兼容

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-CMP-001 | BIOS/UEFI 与启动 | 在 Legacy/UEFI 下设置 Boot、RST/RAID、VMD 模式；执行 `nvme list; dmesg -T` | 能正常枚举和启动；热重启后节点和顺序稳定；无 Option ROM 超时 |
| SSD-CMP-002 | OS 与驱动 | 在 Linux/Windows Server/ESXi 等平台运行 4K fio 或厂商工具，并查看 SMART/Identify | 原生或厂商驱动均能识别、读写和获取 SMART；无蓝屏、kernel panic 或 reset |
| SSD-CMP-003 | RAID 兼容 | `sudo mdadm --create /dev/md0 --level=1 --raid-devices=2 "$DEV" /dev/sdX`（仅测试盘）；观察 `cat /proc/mdstat`；软 RAID 重建后重跑 fio | 创建、降级、重建、热替换成功；重建不影响数据完整性 |
| SSD-CMP-004 | 硬 RAID/HBA | 在 RAID 卡或 HBA 下完成配置、探测、初始化、重建和 SMART 通道验证 | PASS/Fail 状态与协议一致；无卡级错误、异常 reset 或带宽断崖 |
| SSD-CMP-005 | 虚拟化直通 | 在 VM 中直通并检查 `lsblk/nvme list/fio`；同时比较裸盘与 VMDK/RDM 吞吐 | 直通设备可识别；虚拟化开销符合预期；无 guest timeout |
| SSD-CMP-006 | NUMA 亲和性 | 同 Socket：`numactl --cpunodebind=0 --membind=0 fio ...`; 跨 Socket：`numactl --cpunodebind=0 --membind=1 fio ...` | IRQ 和 CPU 亲和性生效；跨 NUMA 性能劣化在平台规格内 |

## 14. 坏块、RAID 重建与压力工具

| 用例 ID | 用例名称 | 方法/命令 | 通过标准 |
|---|---|---|---|
| SSD-BAD-001 | HDD 只读坏块扫描 | `sudo badblocks -sv "$DEV"`（仅用于 HDD 或厂商明确允许的只读设备） | 无报告新坏块；未挂载且不破坏文件系统 |
| SSD-BAD-002 | HDD 写模式坏块扫描 | `sudo badblocks -b 4096 -wsv "$DEV"` | 仅测试盘；无坏块且重映射/待定扇区不增长 |
| SSD-BAD-003 | SSD 坏块验证 | 优先使用厂商工具、BBT 和 `nvme read` 大范围校验，不建议对 NVMe 使用通用 `badblocks -w` | 媒体错误计数不增长；厂商 BBT 不出现异常上升 |
| SSD-BAD-004 | RAID 重建 | 模拟一个成员脱机/故障后替换并观察 `mdadm --detail /dev/md0; cat /proc/mdstat`，重建后再 fio 校验 | 重建成功且校验通过；无数据丢失、阵列不可用或进程崩溃 |

## 15. 结果记录与验收模板

每个用例保存：设备 SN/PN、槽位、固件版本、链路速率、核数/NUMA、内核版本、fio 参数、原始日志、开始/结束 SMART、温度曲线、异常数量和判定结论。

```text
用例 ID：
测试项目：
目标设备：/dev/nvme0n1
SN：
PN：
固件：
槽位/接口：
链路：PCIe Genx Lane
系统：内核 / OS / 驱动
开始时间：
结束时间：
测试负载：fio 参数
关键指标：IOPS / MB/s / P99 / P99.99 / 最大延迟 / 温度
开始 SMART：
结束 SMART：
是否有 I/O error/reset：是/否
日志路径：
PASS/FAIL：
备注：
```

### 推荐验收顺序

1. 识别、链路、SMART、Identify、日志基线。
2. 分区/非破坏性校验；确认分区和文件系统对齐。
3. NVMe 协议、跨边界、Trim/Flush/DSM 功能。
4. 安全擦除、预处理、性能、稳态、温度和尾延迟。
5. 满盘、GC、休眠唤醒、兼容性和 RAID/虚拟化。
6. 最后执行掉电、固件升级、FT1/BIST、故障注入和老化；每阶段保存基线和日志。

> **验收原则**：平均 IOPS 不是唯一指标。应同时关注 IOPS/带宽、P99/P99.99/P99.999 tail latency、媒体错误、关键警告、温度降频、掉电恢复、容量漂移、链路重置和固件日志。偏离厂商 Spec 或固定基线超过约定比例时，判为失败并停止破坏性后续测试。
