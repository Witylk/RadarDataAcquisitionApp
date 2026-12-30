# 基于 FMCW 毫米波雷达的非接触式呼吸与心跳监测

本项目用 SKY32B750 与 RC6011C-AIP 采集人体胸前微动。板卡通过串口输出复数距离谱，MATLAB 从目标所在距离单元的相位变化中提取呼吸和心跳波形，显示目标距离、呼吸率及心率。结果用于学习和实验。

## 文档导航

| 范围 | 动手操作 | 理解原理 |
| --- | --- | --- |
| 整套系统 | 本页快速上手 | [系统架构与测量原理](Intro.md) |
| 雷达板 | [环境配置与烧录](MCU_Firmware/README.md) | [采样、FFT 与串口协议](MCU_Firmware/Intro.md) |
| MATLAB | [采集、录制与回放](RadarProject/README.md) | [从距离谱到呼吸率和心率](RadarProject/Intro.md) |

维护时参阅[更新记录](CHANGELOG.md)和[开发约定](AGENTS.md)。

## 复现实验需要什么

- **离线回放**只需 MATLAB、相关工具箱和随附样例。本机验证环境为 Windows、MATLAB R2025a，工具箱检查见[上位机指南](RadarProject/README.md)。
- **实时采集**还需配套 4T4R 雷达板、供电和 CP210x USB 串口连接。先确认设备管理器中的 COM 编号，再打开串口并点击「开始采集」。
- **更新固件**另需 J-Link、Keil µVision 5、器件支持包和配套 Flash 算法。只做回放或板卡已能输出匹配数据时可跳过。

## 从哪里开始

| 手头的条件 | 操作 |
| --- | --- |
| 没有硬件，想先看算法 | 在 MATLAB 中把当前目录切换到 [RadarProject](RadarProject/)，运行 `player = PlaybackSystem();`，选择 `test1.mat` 并开始回放。 |
| 雷达已使用本项目的呼吸固件 | 直接按[上位机说明](RadarProject/README.md)运行 `app = RunSystem();`，确认自动选择的 CP210x 端口，必要时手动改选。软件固定使用 **921600**。 |
| 新板卡，或当前运行 DataSample_USB3.0 | 按[烧录指南](MCU_Firmware/README.md)配置 J-Link 和 Flash 算法，打开 [Jupiter.uvprojx](MCU_Firmware/keilV_project/Jupiter.uvprojx)，直接执行 **Flash → Download**。已附带 AXF，首次使用无需运行脚本或编译。下载会覆盖板卡原固件。 |
| 需要修改雷达采集参数 | 完整保留 [MCU_Firmware](MCU_Firmware/) 目录，再打开其中的 [Keil 工程](MCU_Firmware/keilV_project/Jupiter.uvprojx)。 |

## 快速排查

先用 `test1.mat` 验证 MATLAB 环境。回放正常但实时距离像不动时，按顺序核对端口占用、921600 波特率和[固件类型](MCU_Firmware/README.md)。距离像在动但读数为 `--` 时，先保持静止，等待约 30 秒，再检查波峰和目标位置。

## 项目分工

- **MCU_Firmware** 基于厂家呼吸演示工程，包含驱动、启动代码、Keil 工程、Flash 算法和预编译固件。整理版调整了工程路径和构建配置，保留原采集算法。
- **RadarProject** 包含 MATLAB 串口接收、滑动窗口处理、目标定位、滤波、峰间隔估计、实时绘图、录制和回放。
- **Assets** 保存原项目的[演示视频](Assets/demo_video.mp4)和当前版本的采集、回放截图。也可以[在线播放原演示](https://github.com/user-attachments/assets/64e1b53d-0e9a-41c5-b2b4-c402501811a8)。

录制时窗长锁定，同名文件需改名重试。回放会读取历史采集参数。离线测试与使用步骤见[上位机指南](RadarProject/README.md)。

## 实验界面

**实时采集**　通过 COM8 接收雷达数据，显示最近 30 秒的心跳与呼吸波形。

![实时采集界面，显示目标距离 55 cm、心跳与呼吸波形及单帧距离像](Assets/demo_picture1.png)

**离线回放**　加载本地录制的 `normal_test1.mat`，图中已回放至第 409 帧。

![离线回放界面，显示回放进度、目标位置及生命体征估计结果](Assets/demo_picture2.png)

## 复现与分发

本地整理版基于原仓库 `d2f88ba`。使用者已在原验证工程上确认实时采集。整理后的工程经过独立目录重编译，HEX 和 BIN 与验证版一致。发布或转交前请查看[授权与第三方组件说明](LICENSE)。
