# SKY32B750 呼吸固件

想了解板卡如何从回波生成一帧数据，请先读 [Intro · 从雷达回波到 MATLAB 呼吸波形](Intro.md)。

适用于本项目配套的 SKY32B750 + RC6011C-AIP 4T4R 雷达板。先确认板型及接线。已有可用的实时呼吸数据时，无需重复烧录。请先留存原固件或确认有恢复办法，执行 Download 会覆盖板卡中的程序。

## 首次烧录预编译固件

工程已自带 [Objects/Jupiter.axf](keilV_project/Objects/Jupiter.axf)。首次烧录无需运行脚本，也无需编译。

1. 在 Windows 上准备 Keil µVision 5、J-Link 驱动及与工程匹配的 ARM::Cortex_DFP 1.1.0。把 [SKY32B750_Flash.flm](Tools/SKY32B750_Flash.flm) 放入 Keil 安装目录下的 `ARM\Flash`，已有相同文件可跳过。重新打开 Keil 使其读取算法。
2. 给板卡供电并连接 J-Link，打开 [Jupiter.uvprojx](keilV_project/Jupiter.uvprojx)。在 **Options for Target → Debug** 选择 **J-LINK / J-TRACE Cortex**，进入 Settings 选 SW，确认能识别目标。若有多个探针，请选实际连接的那一个。
3. 在 **Utilities** 使用调试驱动，检查 **Flash Download** 中的算法为 `SKY32B750_Flash`，起始地址 `0x00000000`，大小 `0x40000`。如配置不符，先核实板型及算法。仅使用预编译文件时跳过 Build，直接执行 **Flash → Download**，如提示重编译，请保留已准备的 AXF。
4. 确认下载及校验成功后复位板卡。连接 CP210x 串口，在 [MATLAB 上位机](../RadarProject/README.md)以 **921600** 打开对应端口。板卡启动后应能看到变化的距离像。

同一版本也提供 [Intel HEX](Firmware/Jupiter.hex) 和 [原始 BIN](Firmware/Jupiter.bin)，供支持该芯片的其他工具使用。HEX 带有地址，BIN 需要单独指定起始地址。三种格式任选一种。文件哈希见 [SHA256SUMS.txt](SHA256SUMS.txt)。

## 两份 AXF 的用途与恢复方法

| 文件 | 用途 |
| --- | --- |
| [keilV_project/Objects/Jupiter.axf](keilV_project/Objects/Jupiter.axf) | Keil 执行 Download 时读取的工作副本。重新编译会更新它，Clean 可能删除它。 |
| [Firmware/Jupiter.axf](Firmware/Jupiter.axf) | 已验证的稳定备份。日常编译不改动这份文件。 |

首次拿到项目时两份内容相同。只有在工作副本丢失或需要恢复稳定版时，才用到以下步骤。

1. 如果 Objects 中已有不同版本的 AXF，先把它移到工程目录外备份。脚本不会覆盖不同版本。
2. 双击 [PrepareFirmware.cmd](PrepareFirmware.cmd)，看到 `Ready` 表示工作副本与稳定备份一致。也可以手动将稳定备份复制到 `keilV_project/Objects/`。
3. 脚本只准备文件。需要更新板卡时，再从 Keil 执行 **Flash → Download**。

发布前请核对两份 AXF。Git 会识别工作副本的变化，提交时请避免误把本地测试版当作稳定版。

## 从源码构建

| 组件 | 本地验证配置 |
| --- | --- |
| 工程与目标 | `keilV_project/Jupiter.uvprojx`，目标 Jupiter |
| 编译器 | Arm Compiler 5.06 update 7，build 960，需自行安装并在 Keil 注册 |
| 器件支持 | ARM::Cortex_DFP 1.1.0，ARMCM7，双精度 FPU |
| 厂家依赖 | `0_Library` 与 `keilV_project` 同级，工程内用 `..\0_Library` 引用 |

在 Keil 中选择 **Rebuild all target files**。检查 Build Output，确认生成 `Objects/Jupiter.axf` 和 `Objects/Jupiter.hex`。源码构建后无需运行准备脚本，直接使用新构建结果。若需 BIN，在已将 ARMCC 的 bin 目录加入 PATH 的终端中，切换到 keilV_project 后运行以下命令。

```text
fromelf.exe --bin --output Objects/Jupiter.bin Objects/Jupiter.axf
```

构建产物与 Firmware 内的基准文件分开存放。基准 AXF 来自已实测的工程，含原调试信息。重编译后 AXF 可能因调试路径不同而改变，应使用 HEX 或 BIN 比较烧录内容。

本次重编译有 3 条警告，均在 App/App_Func.c。第 360 行的 tempR、tempI 未使用，第 260 行的 switch 存在跨过变量初始化的路径。保留厂家算法，后续维护时需检查这些分支。

## 故障定位

| 现象 | 优先检查 |
| --- | --- |
| Error #550 或 ARMCM7_DP 找不到 | 确认打开的是本目录的工程，设备为 ARMCM7，并安装对应 Cortex_DFP。 |
| error 56，打不开 Jupiter.axf | 检查工程下 Objects 中是否有文件。若缺失，按上文恢复稳定版；若正在自行编译，检查第一条编译错误。 |
| 找不到启动文件或驱动头文件 | 检查整个 0_Library 是否保留在本目录下。 |
| 端口打开却没有波形 | 确认 CP210x、921600 和固件类型。若在 2000000 下返回 DataSample_USB3.0，当前板卡运行的是另一套数据采集固件。 |

本工程的版本字符串为 `SKY32B750_PeopleTrack_V2.2.8.14`。识别呼吸数据还需核对帧头 `66 BB` 和 1200 字节 FFT 载荷，单靠字符串不足以区分不同改版。旧版 keilV_project/readme.txt 为厂家历史记录。

## 烧录后的验收

1. 在 Keil 输出中确认下载和校验成功。Pack Installer 中其他厂商的描述文件下载超时，不能用来判断这次 Flash 写入是否成功。
2. 复位后在 MATLAB 选择实际端口，依次点击「打开串口」「开始采集」。确认单帧距离像持续刷新，再观察约 30 秒的波形。
3. 用新文件名录制一小段，结束保存后用 [PlaybackSystem](../RadarProject/PlaybackSystem.m) 打开该文件，确认回放帧号递增。

[项目首页](../README.md) · [系统原理](../Intro.md) · [上位机操作](../RadarProject/README.md)
