# 1. 查看盘符
(base) root@test-CS8260F:/test# lsblk
NAME        MAJ:MIN RM   SIZE RO TYPE MOUNTPOINTS
loop0         7:0    0     4K  1 loop /snap/bare/5
loop1         7:1    0  74.3M  1 loop /snap/core22/1612
loop2         7:2    0    74M  1 loop /snap/core22/2411
loop3         7:3    0 271.2M  1 loop /snap/firefox/4848
loop4         7:4    0 505.1M  1 loop /snap/gnome-42-2204/176
loop5         7:5    0  91.7M  1 loop /snap/gtk-common-themes/1535
loop6         7:6    0  12.9M  1 loop /snap/snap-store/1113
loop7         7:7    0  12.2M  1 loop /snap/snap-store/1216
loop8         7:8    0  38.8M  1 loop /snap/snapd/21759
loop9         7:9    0  49.3M  1 loop /snap/snapd/26865
loop10        7:10   0   500K  1 loop /snap/snapd-desktop-integration/178
sda           8:0    0 894.3G  0 disk 
nvme0n1     259:0    0   5.8T  0 disk 
├─nvme0n1p1 259:1    0   512M  0 part /boot/efi
└─nvme0n1p2 259:2    0   5.8T  0 part /
nvme1n1     259:3    0   3.5T  0 disk 



# 2. 健康状态

## smartctl tool
(base) root@test-CS8260F:/test# smartctl -i /dev/sda
smartctl 7.2 2020-12-30 r5155 [x86_64-linux-6.8.0-40-generic] (local build)
Copyright (C) 2002-20, Bruce Allen, Christian Franke, www.smartmontools.org

=== START OF INFORMATION SECTION ===
Device Model:     HWE62ST3XXXXXXXN
Serial Number:    (03)5526888-20080228 
LU WWN Device Id: 0 000000 000000000
Firmware Version: 6070                                
User Capacity:    960,197,124,096 bytes [960 GB]
Sector Sizes:     512 bytes logical, 4096 bytes physical
Rotation Rate:    Solid State Device
Form Factor:      2.5 inches
TRIM Command:     Available, deterministic, zeroed
Device is:        Not in smartctl database [for details use: -P showall]
ATA Version is:   ACS-3 T13/2161-D revision 5
SATA Version is:  SATA 3.2, 6.0 Gb/s (current: 6.0 Gb/s)
Local Time is:    Fri Dec  4 14:09:19 2026 CST
SMART support is: Available - device has SMART capability.
SMART support is: Enabled


## hdparm工具
(base) root@test-CS8260F:/test# sudo hdparm -I /dev/sda

/dev/sda:

ATA device, with non-removable media
        Model Number:       HWE62ST3XXXXXXXN                        
        Serial Number:      (03)5526888-20080228
        Firmware Revision:  6070
        Transport:          Serial, ATA8-AST, SATA 1.0a, SATA II Extensions, SATA Rev 2.5, SATA Rev 2.6, SATA Rev 3.0
Standards:
        Used: unknown (minor revision code 0x006d) 
        Supported: 10 9 8 7 6 5 
        Likely used: 10
Configuration:
        Logical         max     current
        cylinders       16383   0
        heads           16      0
        sectors/track   63      0
        --
        LBA    user addressable sectors:   268435455
        LBA48  user addressable sectors:  1875385008
        Logical  Sector size:                   512 bytes
        Physical Sector size:                  4096 bytes
        Logical Sector-0 offset:                  0 bytes
        device size with M = 1024*1024:      915715 MBytes
        device size with M = 1000*1000:      960197 MBytes (960 GB)
        cache/buffer size  = unknown
        Form Factor: 2.5 inch
        Nominal Media Rotation Rate: Solid State Device
Capabilities:
        LBA, IORDY(can be disabled)
        Queue depth: 32
        Standby timer values: spec'd by Standard, no device specific minimum
        R/W multiple sector transfer: Max = 1   Current = 1
        DMA: mdma0 mdma1 mdma2 udma0 udma1 udma2 udma3 udma4 *udma5 
             Cycle time: min=120ns recommended=120ns
        PIO: pio0 pio1 pio2 pio3 pio4 
             Cycle time: no flow control=120ns  IORDY flow control=120ns
Commands/features:
        Enabled Supported:
           *    SMART feature set
                Security Mode feature set
           *    Power Management feature set
           *    Write cache
           *    Look-ahead
           *    Host Protected Area feature set
           *    WRITE_BUFFER command
           *    READ_BUFFER command
           *    NOP cmd
           *    DOWNLOAD_MICROCODE
           *    48-bit Address feature set
           *    Mandatory FLUSH_CACHE
           *    FLUSH_CACHE_EXT
           *    SMART self-test
           *    General Purpose Logging feature set
           *    WRITE_{DMA|MULTIPLE}_FUA_EXT
           *    64-bit World wide name
           *    IDLE_IMMEDIATE with UNLOAD
           *    WRITE_UNCORRECTABLE_EXT command
           *    {READ,WRITE}_DMA_EXT_GPL commands
           *    Segmented DOWNLOAD_MICROCODE
           *    Gen1 signaling speed (1.5Gb/s)
           *    Gen2 signaling speed (3.0Gb/s)
           *    Gen3 signaling speed (6.0Gb/s)
           *    Native Command Queueing (NCQ)
           *    Phy event counters
           *    READ_LOG_DMA_EXT equivalent to READ_LOG_EXT
           *    DMA Setup Auto-Activate optimization
           *    Software settings preservation
                unknown 78[12]
           *    SMART Command Transport (SCT) feature set
           *    SCT Write Same (AC2)
           *    SANITIZE_ANTIFREEZE_LOCK_EXT command
           *    SANITIZE feature set
           *    BLOCK_ERASE_EXT command
           *    Extended number of user addressable sectors 
           *    Device encrypts all user data
           *    DOWNLOAD MICROCODE DMA command
           *    WRITE BUFFER DMA command
           *    READ BUFFER DMA command
           *    Data Set Management TRIM supported (limit 8 blocks)
           *    Deterministic read ZEROs after TRIM
Security: 
        Master password revision code = 65534
                supported
        not     enabled
        not     locked
        not     frozen
        not     expired: security count
                supported: enhanced erase
        2min for SECURITY ERASE UNIT. 2min for ENHANCED SECURITY ERASE UNIT.
Logical Unit WWN Device Identifier: 0000000000000000
        NAA             : 0
        IEEE OUI        : 000000
        Unique ID       : 000000000
Checksum: correct


(base) root@test-CS8260F:/test# smartctl -A /dev/sda
smartctl 7.2 2020-12-30 r5155 [x86_64-linux-6.8.0-40-generic] (local build)
Copyright (C) 2002-20, Bruce Allen, Christian Franke, www.smartmontools.org

=== START OF READ SMART DATA SECTION ===
SMART Attributes Data Structure revision number: 1
Vendor Specific SMART Attributes with Thresholds:
ID# ATTRIBUTE_NAME          FLAG     VALUE WORST THRESH TYPE      UPDATED  WHEN_FAILED RAW_VALUE
  1 Raw_Read_Error_Rate     0x0002   100   100   000    Old_age   Always       -       0
  5 Reallocated_Sector_Ct   0x0002   100   100   000    Old_age   Always       -       0
  9 Power_On_Hours          0x0002   100   100   000    Old_age   Always       -       93
 12 Power_Cycle_Count       0x0002   100   100   000    Old_age   Always       -       11
160 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
161 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       40
163 Unknown_Attribute       0x0000   100   100   000    Old_age   Offline      -       3
164 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       5
165 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       3
166 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
167 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
168 Unknown_Attribute       0x0003   100   100   060    Pre-fail  Always       -       0
170 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
177 Wear_Leveling_Count     0x0002   100   100   000    Old_age   Always       -       0
181 Program_Fail_Cnt_Total  0x0002   100   100   000    Old_age   Always       -       0
182 Erase_Fail_Count_Total  0x0002   100   100   000    Old_age   Always       -       0
192 Power-Off_Retract_Count 0x0002   100   100   000    Old_age   Always       -       11
194 Temperature_Celsius     0x0002   100   100   060    Old_age   Always       -       36 (Min/Max 30/36)  
195 Hardware_ECC_Recovered  0x0002   100   100   000    Old_age   Always       -       0
197 Current_Pending_Sector  0x0002   100   100   000    Old_age   Always       -       0
198 Offline_Uncorrectable   0x0002   100   100   000    Old_age   Always       -       0
199 UDMA_CRC_Error_Count    0x0002   100   100   000    Old_age   Always       -       0
231 Unknown_SSD_Attribute   0x0003   100   100   001    Pre-fail  Always       -       100
232 Available_Reservd_Space 0x0003   100   100   060    Pre-fail  Always       -       100
241 Total_LBAs_Written      0x0002   100   100   000    Old_age   Always       -       0
242 Total_LBAs_Read         0x0002   100   100   000    Old_age   Always       -       1
245 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       415
250 Read_Error_Retry_Rate   0x0002   100   100   000    Old_age   Always       -       26
252 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
200 Unknown_SSD_Attribute   0x0003   100   100   060    Pre-fail  Always       -       2044404891663

### SMART 属性：温度

(base) root@test-CS8260F:/test# smartctl -A /dev/sda | grep -iE "Temp|194|190"
194 Temperature_Celsius     0x0002   100   100   060    Old_age   Always       -       34 (Min/Max 30/36)


```text
Temperature_Celsius     0x0002   100   100   060    Old_age   Always       -       36 (Min/Max 30/36)
```

| 字段 | 值 | 说明 |
|---|---:|---|
| RAW_VALUE | `36 (Min/Max 30/36)` | 原始值；此处显示当前值 `36` 和最小/最大值 `30/36`。其单位及编码方式可能因硬盘厂商而异。 |

### SMART 属性：通电时间

以下保留 `smartctl` 的原始输出，并逐项说明字段含义：

```text
Power_On_Hours          0x0002   100   100   000    Old_age   Always       -       93
```

| 字段 | 值 | 说明 |
|---|---:|---|
| RAW_VALUE | `93` | 原始值；通常表示硬盘累计通电小时数，但单位及编码方式可能因硬盘厂商而异。 |

### SMART 属性：坏块、写入/擦除失败与接口错误

以下保留 `smartctl` 的原始输出。表格中的“本次值”对应 `RAW_VALUE`；判断时应关注数值是否持续增加，并结合硬盘厂商说明。

```text
  5 Reallocated_Sector_Ct   0x0002   100   100   000    Old_age   Always       -       0
181 Program_Fail_Cnt_Total  0x0002   100   100   000    Old_age   Always       -       0
182 Erase_Fail_Count_Total  0x0002   100   100   000    Old_age   Always       -       0
197 Current_Pending_Sector  0x0002   100   100   000    Old_age   Always       -       0
198 Offline_Uncorrectable   0x0002   100   100   000    Old_age   Always       -       0
199 UDMA_CRC_Error_Count    0x0002   100   100   000    Old_age   Always       -       0
```

| 属性 | 本次值 | 含义与解读 |
|---|---:|---|
| `Reallocated_Sector_Ct` | `0` | 已重映射的扇区数。数值增加表示有扇区被替换；若持续增加，应备份数据并检查硬盘健康状况。 |
| `Program_Fail_Cnt_Total` | `0` | SSD 写入（编程）失败计数。具体定义和原始值编码因厂商而异；若增加，建议查阅硬盘厂商文档并关注后续变化。 |
| `Erase_Fail_Count_Total` | `0` | SSD 擦除操作失败计数。具体定义和原始值编码因厂商而异；若增加，建议查阅硬盘厂商文档并关注后续变化。 |
| `Current_Pending_Sector` | `0` | 等待重新检测或重映射的不稳定扇区数。若大于 0，应尽快备份重要数据，并结合后续检测结果判断。 |
| `Offline_Uncorrectable` | `0` | 离线检测中无法纠正的扇区数。若大于 0，表示可能存在无法读取的数据，应优先备份并进一步检查。 |
| `UDMA_CRC_Error_Count` | `0` | SATA 数据传输 CRC 错误计数。若增加，优先检查数据线、接口、背板或控制器连接；它通常反映传输链路问题，不直接等同于闪存损坏。 |



# 3. 驱动版本
## 1. 查看 /dev/sda 对应的底层控制器与驱动名
先确认 /dev/sda 挂在哪个 PCI 设备和驱动下：
(base) root@test-CS8260F:/test# udevadm info --query=path --name=/dev/sda
/devices/pci0000:00/0000:00:17.0/ata7/host6/target6:0:0/6:0:0:0/block/sda

(base) root@test-CS8260F:/test# lspci | grep -i sata
00:17.0 SATA controller: Intel Corporation C740 Series (Emmitsburg) Chipsets SATA0 Controller (AHCI) (rev 11)

(base) root@test-CS8260F:/test# lspci -vvv -s 00:17.0
00:17.0 SATA controller: Intel Corporation C740 Series (Emmitsburg) Chipsets SATA0 Controller (AHCI) (rev 11) (prog-if 01 [AHCI 1.0])
        Subsystem: Super Micro Computer Inc Device 1c7b
        Control: I/O+ Mem+ BusMaster+ SpecCycle- MemWINV- VGASnoop- ParErr+ Stepping- SERR+ FastB2B- DisINTx+
        Status: Cap+ 66MHz+ UDF- FastB2B+ ParErr- DEVSEL=medium >TAbort- <TAbort- <MAbort- >SERR- <PERR- INTx-
        Latency: 0
        Interrupts: pin B disabled, MSI(X) routed to IRQ 89
        NUMA node: 0
        IOMMU group: 40
        Region 0: Memory at 55200000 (32-bit, non-prefetchable) [size=8K]
        Region 1: Memory at 55204000 (32-bit, non-prefetchable) [size=256]
        Region 2: I/O ports at 3050 [size=8]
        Region 3: I/O ports at 3040 [size=4]
        Region 4: I/O ports at 3020 [size=32]
        Region 5: Memory at 55203000 (32-bit, non-prefetchable) [size=2K]
        Capabilities: [80] MSI: Enable+ Count=1/1 Maskable- 64bit-
                Address: fee00298  Data: 0000
        Capabilities: [70] Power Management version 3
                Flags: PMEClk- DSI- D1- D2- AuxCurrent=0mA PME(D0-,D1-,D2-,D3hot+,D3cold-)
                Status: D0 NoSoftRst+ PME-Enable- DSel=0 DScale=0 PME-
        Capabilities: [a8] SATA HBA v1.0 BAR4 Offset=00000004
        Kernel driver in use: ahci


## 2. 查看该驱动的版本号
(base) root@test-CS8260F:/test# modinfo ahci | grep -E "filename|version|description"
filename:       /lib/modules/6.8.0-40-generic/kernel/drivers/ata/ahci.ko
version:        3.0
description:    AHCI SATA low-level driver
srcversion:     02856D5C9BB42562AD7BEDF
vermagic:       6.8.0-40-generic SMP preempt mod_unload modversions 

# 4. smartctl 常用命令

## 1. 健康自评与身份信息
(base) root@test-CS8260F:/test# smartctl -H /dev/sda 
smartctl 7.2 2020-12-30 r5155 [x86_64-linux-6.8.0-40-generic] (local build)
Copyright (C) 2002-20, Bruce Allen, Christian Franke, www.smartmontools.org

=== START OF READ SMART DATA SECTION ===
SMART overall-health self-assessment test result: PASSED



## 2. 型号、SN、固件版本
(base) root@test-CS8260F:/test# smartctl -i /dev/sda 
smartctl 7.2 2020-12-30 r5155 [x86_64-linux-6.8.0-40-generic] (local build)
Copyright (C) 2002-20, Bruce Allen, Christian Franke, www.smartmontools.org

=== START OF INFORMATION SECTION ===
Device Model:     HWE62ST3XXXXXXXN
Serial Number:    (03)5526888-20080228
LU WWN Device Id: 0 000000 000000000
Firmware Version: 6070
User Capacity:    960,197,124,096 bytes [960 GB]
Sector Sizes:     512 bytes logical, 4096 bytes physical
Rotation Rate:    Solid State Device
Form Factor:      2.5 inches
TRIM Command:     Available, deterministic, zeroed
Device is:        Not in smartctl database [for details use: -P showall]
ATA Version is:   ACS-3 T13/2161-D revision 5
SATA Version is:  SATA 3.2, 6.0 Gb/s (current: 6.0 Gb/s)
Local Time is:    Fri Dec  4 16:00:35 2026 CST
SMART support is: Available - device has SMART capability.
SMART support is: Enabled




## 3.完整信息
(base) root@test-CS8260F:/test# smartctl -a /dev/sda 
smartctl 7.2 2020-12-30 r5155 [x86_64-linux-6.8.0-40-generic] (local build)
Copyright (C) 2002-20, Bruce Allen, Christian Franke, www.smartmontools.org

=== START OF INFORMATION SECTION ===
Device Model:     HWE62ST3XXXXXXXN
Serial Number:    (03)5526888-20080228
LU WWN Device Id: 0 000000 000000000
Firmware Version: 6070
User Capacity:    960,197,124,096 bytes [960 GB]
Sector Sizes:     512 bytes logical, 4096 bytes physical
Rotation Rate:    Solid State Device
Form Factor:      2.5 inches
TRIM Command:     Available, deterministic, zeroed
Device is:        Not in smartctl database [for details use: -P showall]
ATA Version is:   ACS-3 T13/2161-D revision 5
SATA Version is:  SATA 3.2, 6.0 Gb/s (current: 6.0 Gb/s)
Local Time is:    Fri Dec  4 15:55:55 2026 CST
SMART support is: Available - device has SMART capability.
SMART support is: Enabled

=== START OF READ SMART DATA SECTION ===
SMART overall-health self-assessment test result: PASSED

General SMART Values:
Offline data collection status:  (0x02) Offline data collection activity
                                        was completed without error.
                                        Auto Offline Data Collection: Disabled.
Self-test execution status:      (   0) The previous self-test routine completed
                                        without error or no self-test has ever 
                                        been run.
Total time to complete Offline 
data collection:                (    0) seconds.
Offline data collection
capabilities:                    (0x31) SMART execute Offline immediate.
                                        No Auto Offline data collection support.
                                        Suspend Offline collection upon new
                                        command.
                                        No Offline surface scan supported.
                                        Self-test supported.
                                        Conveyance Self-test supported.
                                        No Selective Self-test supported.
SMART capabilities:            (0x0002) Does not save SMART data before
                                        entering power-saving mode.
                                        Supports SMART auto save timer.
Error logging capability:        (0x00) Error logging NOT supported.
                                        General Purpose Logging supported.
Short self-test routine 
recommended polling time:        (   1) minutes.
Extended self-test routine
recommended polling time:        (   1) minutes.
Conveyance self-test routine
recommended polling time:        (   1) minutes.
SCT capabilities:              (0x0005) SCT Status supported.

SMART Attributes Data Structure revision number: 1
Vendor Specific SMART Attributes with Thresholds:
ID# ATTRIBUTE_NAME          FLAG     VALUE WORST THRESH TYPE      UPDATED  WHEN_FAILED RAW_VALUE
  1 Raw_Read_Error_Rate     0x0002   100   100   000    Old_age   Always       -       0
  5 Reallocated_Sector_Ct   0x0002   100   100   000    Old_age   Always       -       0
  9 Power_On_Hours          0x0002   100   100   000    Old_age   Always       -       94
 12 Power_Cycle_Count       0x0002   100   100   000    Old_age   Always       -       11
160 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
161 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       40
163 Unknown_Attribute       0x0000   100   100   000    Old_age   Offline      -       3
164 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       5
165 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       3
166 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
167 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
168 Unknown_Attribute       0x0003   100   100   060    Pre-fail  Always       -       0
170 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
177 Wear_Leveling_Count     0x0002   100   100   000    Old_age   Always       -       0
181 Program_Fail_Cnt_Total  0x0002   100   100   000    Old_age   Always       -       0
182 Erase_Fail_Count_Total  0x0002   100   100   000    Old_age   Always       -       0
192 Power-Off_Retract_Count 0x0002   100   100   000    Old_age   Always       -       11
194 Temperature_Celsius     0x0002   100   100   060    Old_age   Always       -       34 (Min/Max 30/36)
195 Hardware_ECC_Recovered  0x0002   100   100   000    Old_age   Always       -       0
197 Current_Pending_Sector  0x0002   100   100   000    Old_age   Always       -       0
198 Offline_Uncorrectable   0x0002   100   100   000    Old_age   Always       -       0
199 UDMA_CRC_Error_Count    0x0002   100   100   000    Old_age   Always       -       0
231 Unknown_SSD_Attribute   0x0003   100   100   001    Pre-fail  Always       -       100
232 Available_Reservd_Space 0x0003   100   100   060    Pre-fail  Always       -       100
241 Total_LBAs_Written      0x0002   100   100   000    Old_age   Always       -       0
242 Total_LBAs_Read         0x0002   100   100   000    Old_age   Always       -       1
245 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       415
250 Read_Error_Retry_Rate   0x0002   100   100   000    Old_age   Always       -       26
252 Unknown_Attribute       0x0002   100   100   000    Old_age   Always       -       0
200 Unknown_SSD_Attribute   0x0003   100   100   060    Pre-fail  Always       -       2044404891663

SMART Error Log not supported

SMART Self-test log structure revision number 1
Num  Test_Description    Status                  Remaining  LifeTime(hours)  LBA_of_first_error
# 1  Extended offline    Completed without error       00%        93         -
# 2  Short offline       Completed without error       00%        93         -
# 3  Short offline       Completed without error       00%        93         -

Selective Self-tests/Logging not supported

## 4. 查看自检结果
(base) root@test-CS8260F:/test# smartctl -l selftest /dev/sda
smartctl 7.2 2020-12-30 r5155 [x86_64-linux-6.8.0-40-generic] (local build)
Copyright (C) 2002-20, Bruce Allen, Christian Franke, www.smartmontools.org

=== START OF READ SMART DATA SECTION ===
SMART Self-test log structure revision number 1
Num  Test_Description    Status                  Remaining  LifeTime(hours)  LBA_of_first_error
# 1  Extended offline    Completed without error       00%        93         -
# 2  Short offline       Completed without error       00%        93         -
# 3  Short offline       Completed without error       00%        93         -


## 5.温度历史
smartctl -l scttemp /dev/sda，有些 SATA 盘支持 SCT 温度日志，能看历史温度变化，间接判断有没有长时间处于高温区间。但这不是所有盘都支持。
