classdef Settings
    properties (Constant)
        % 采集参数须与板卡固件一致。窗长用秒表示，MAT 文件仍记录帧数。
        FS = 10
        FFTNum = 512
        Rres = 0.05
        Range = 150
        WindowSeconds = 30
        WindowLimits = [1 100]
        SearchBins = 75
        MaxTargets = 800    % 固件 CFAR_MAX_NUM * DPK_TIMES

        FilterOrder = 8
        BreathBand = [0.1 0.6]
        HeartBand = [0.8 2.5]
        BreathThreshold = 0.10
        HeartThreshold = 0.15
        BreathPeakSeconds = 2
        HeartPeakSeconds = 0.33
        HeartSkipSeconds = 2
        HeartRateLimits = [40 160]

        BaudRate = 921600   % 与 MCU 的 USART_Driver.c 一致
    end
end
