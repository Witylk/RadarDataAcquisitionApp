# MATLAB 实时采集与回放

[项目首页](../README.md) · [上位机原理与复算实验](Intro.md) · [下位机烧录](../MCU_Firmware/README.md)

本机使用 MATLAB R2025a。请确认环境能调用 `serialport`、`findpeaks` 和 `fdesign.bandpass` 等函数。用 `ver` 查看已安装工具箱；如滤波器创建失败，请检查 Signal Processing Toolbox 和 DSP System Toolbox。请在当前目录运行下列入口，避免同时加入其他版本的同名类。

## 不接板卡，先看回放

```matlab
player = PlaybackSystem();
```

选取 [test1.mat](test1.mat)，点击「开始回放」。程序按 0.1 秒一帧读取 `data.fft_data`，调用当前处理器重新计算。每行应有 150 个复数距离单元。回放使用当前算法和固定帧周期，不按历史时间戳重建抖动。

## 实时采集

1. 确认已使用[配套呼吸固件](../MCU_Firmware/README.md)。雷达正对胸前约 0.5 m，尽量保持静止。关闭占用同一串口的其他工具。
2. 在 MATLAB 中运行以下命令。

```matlab
serialportlist("available")
app = RunSystem();
```

3. 在设备管理器中找 **Silicon Labs CP210x USB to UART Bridge**。选择对应的端口，设置 **921600**，再点「打开串口」和「开始采集」。本机实测为 COM8，默认值为 COM7。当前界面只列出 COM1 到 COM9。若实际编号更高，可以在打开串口前执行以下两行刷新列表。

```matlab
app.View.ddPort.Items = cellstr(serialportlist("available"));
app.View.ddPort.Value = 'COM12';  % 替换成设备管理器中的实际编号
```

4. 先看距离像是否更新。默认窗口为 30 秒，等待窗口填满再观察波形。峰数不足时读数可显示为 `--`。只打开串口不能证明设备已经输出有效帧。
5. 若要录制，请输入新的文件名和标签，点「开始保存」，完成时点「结束保存」。相对路径保存到 MATLAB 当前目录，请避免与已有文件重名。最后点「停止采集」「关闭串口」。

保存的 MAT 文件包含 `data` 结构。timestamps 为接收时间，distances 为目标距离（米），fft_data 为逐帧复数距离谱，phase_data 为呼吸滤波窗口，label 和 parameters 为标签和采集参数。回放主要依赖 fft_data。

## 源码导航

| 文件 | 作用 |
| --- | --- |
| [RunSystem.m](RunSystem.m) | 串口控制、采集定时器、界面更新及录制 |
| [PlaybackSystem.m](PlaybackSystem.m) | 读取历史距离谱并重新处理 |
| [+core/SerialDriver.m](+core/SerialDriver.m) | 发送 STOP、RESET、START，查找 66 BB 帧头并读取 1200 字节载荷 |
| [+core/Processor.m](+core/Processor.m) | 在前 75 个距离单元中选出运动最强的目标，提取相位、解缠、差分和估计峰间隔 |
| [+core/Filters.m](+core/Filters.m) | 8 阶 Butterworth 带通滤波，呼吸 0.1–0.6 Hz，心跳 0.8–2.5 Hz |
| [+config/Settings.m](+config/Settings.m) | 默认慢时间采样率 10 Hz、窗口 300 帧、距离分辨率 0.05 m |
| [+ui/MainView.m](+ui/MainView.m) | 界面布局及串口下拉列表 |

当前实现每次选取一个目标。体动或其他运动物体可能改变选中的距离单元。若修改板卡帧率，应同步核对定时器周期、滤波器设计和处理器采样率。

## 界面操作和录制注意事项

| 控件 | 用法 |
| --- | --- |
| 观测窗长 | 在实时采集过程中调整，默认 30 秒。先选定窗长，等窗口重新积累数据后再录制。采集前仅修改界面数值不会调用处理器的窗口更新。 |
| 开始保存、结束保存 | 开始采集后再操作。开始保存时清空本段缓存，结束时一次性写入 MAT。停止采集也会触发正在进行的录制保存。 |
| 标签实时输入 | 结束保存时读取一次，整段共用一个标签。不同实验条件建议分文件录制。 |
| 调整 | 实时模式下恢复波形和距离像坐标范围。 |
| 暂停回放、继续回放 | 回放时文件名框显示帧号。回放使用默认处理器参数，窗长控件没有绑定回放算法。 |

**录制期间修改窗长会清空本段未保存数据。** 先结束保存，再改窗长。默认文件名为 `1.mat`，重复使用可能覆盖同名文件。保存后可在 MATLAB 当前目录检查数据。

```matlab
s = load('1.mat','data');  % 换成自己的文件名
disp(size(s.data.fft_data))
disp(s.data.label)
disp(s.data.parameters)
```

| 字段 | 内容 |
| --- | --- |
| `timestamps`、`distances` | 每帧电脑端时间和目标距离（米） |
| `fft_data` | 每行一帧，150 列复数。回放重新计算的输入。 |
| `phase_data` | 每行是当时完整的呼吸滤波波形，默认 300 点。相邻行时间范围重叠。 |
| `label`、`parameters` | 整段标签和 FS、Rres、WindSize、Range |

## 常见问题

| 现象 | 操作 |
| --- | --- |
| 回放启动失败 | 在本目录执行 `which core.Processor -all` 检查同名类，再用 `which findpeaks`、`which fdesign.bandpass` 检查工具箱。 |
| 串口打不开 | 关闭其他串口工具和旧的实时窗口，重新查询可用端口。界面默认值写在 MainView.m 中。 |
| 已打开但图不刷新 | 检查是否已点「开始采集」，再核对波特率与[固件协议](../MCU_Firmware/Intro.md)。 |
| 图在刷新但读数为 `--` | 等待窗口积累，保持身体稳定，检查目标位置与波峰。有效峰数不足或心率超出代码范围时不显示估计值。 |
| 回放开头和录制时不同 | 回放从空窗口重新计算。先比较完整窗口后的结果，再核对录制窗长。 |
