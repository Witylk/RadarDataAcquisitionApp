# 项目更新记录

记录相对原仓库 `d2f88ba` 的本地整理和后续变更。尚未发布的内容放在最上方。

## 未发布

### 文档与验证

- 建立[总项目](README.md)、[下位机](MCU_Firmware/README.md)、[上位机](RadarProject/README.md)三组使用指南和原理说明，增加[开发约定](AGENTS.md)。
- 补充 MAT 字段、录制注意事项、定位坐标偏差和[样例复算步骤](RadarProject/Intro.md)。本轮文档整理未修改算法或固件。
- MATLAB R2025a 逐帧处理 `test1.mat` 的 565 帧。第 300、565 帧均选中第 11 列，呼吸率分别为 19.7、18.7，心率分别为 81、69。该记录用于回归比较。

### 此前的固件工程整理

- 补齐厂家 `0_Library`，整理 Keil 工程相对路径、Cortex_DFP 与 ARMCM7 配置，将 Flash 算法归入 Tools。
- 保留经过验证的 AXF、BIN 和 HEX。Keil 的 Objects 目录附带同版 AXF，首次下载无需运行准备脚本。`PrepareFirmware.cmd` 用于恢复工作副本。
- 原验证工程已实测实时采集。整理版独立构建生成的 HEX、BIN 与验证版一致。已知编译警告及局部缓冲区问题见[固件原理](MCU_Firmware/Intro.md)。

[返回项目首页](README.md)
