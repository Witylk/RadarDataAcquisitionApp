classdef RunSystem < handle
    properties
        View        % 界面
        Processor   % 核心算法
        Driver      % 硬件驱动
        Timer       % 定时器
        IsRunning = false
        
        % 录制相关
        IsRecording = false % 是否正在录制
        RecordingData
        SavePending = false
    end
    
    methods
        function obj = RunSystem()
            % 1. 初始化
            obj.View = ui.MainView();
            obj.Processor = core.Processor();
            obj.Driver = core.SerialDriver();
            
            % 初始化录制缓存
            obj.initRecordingData();
            
            % 2. 绑定回调
            obj.View.btnRefreshPorts.ButtonPushedFcn = @obj.refreshPorts;
            obj.refreshPorts();
            obj.View.btnOpenPort.ButtonPushedFcn = @obj.onOpenPort;
            obj.View.btnStartAcq.ButtonPushedFcn = @obj.onStartStop;
            
            obj.View.btnSaveData.ButtonPushedFcn = @obj.onToggleSave;
            
            obj.View.efWindowLen.ValueChangedFcn = @obj.onWindowLenChanged;
            obj.View.spWindowLen.ValueChangedFcn = @obj.onWindowLenChanged;
            
            obj.View.btnResetTop.ButtonPushedFcn = @obj.onResetView;
            obj.View.btnResetBottom.ButtonPushedFcn = @obj.onResetView;
            
            obj.View.UIFigure.CloseRequestFcn = @obj.onClose;
        end
        
        function initRecordingData(obj)
            obj.RecordingData = struct();
            obj.RecordingData.timestamps = datetime.empty(0,1);
            obj.RecordingData.distances = [];
            obj.RecordingData.fft_data = [];
            obj.RecordingData.phase_data = zeros(0, obj.Processor.WindSize);
        end
        
        % --- 回调实现 ---
        
        function refreshPorts(obj,~,~)
            if ~isempty(obj.Driver.scom), return; end
            ports = strings(1,0);
            try
                ports = core.SerialDriver.availablePorts();
            catch ME
                warning('Radar:PortList','请手动输入串口。%s',ME.message);
            end
            box = obj.View.ddPort;
            box.Items = cellstr(ports);
            if isempty(ports)
                box.Value = '';
            else
                box.Value = char(ports(1));
            end
        end

        function setPortLocked(obj,locked)
            obj.View.ddPort.Enable = ~locked;
            obj.View.btnRefreshPorts.Enable = ~locked;
        end

        function onOpenPort(obj, ~, ~)
            if isempty(obj.Driver.scom)
                port = strtrim(obj.View.ddPort.Value);
                if ispc, port = upper(port); end
                if isempty(port) || (ispc && isempty(regexp(port,'^COM[1-9][0-9]*$','once')))
                    obj.notifyUser('请刷新或手动输入有效串口号，例如 COM8。','提示');
                    return
                end
                obj.View.ddPort.Value = port;
                obj.setPortLocked(true);
                obj.View.btnOpenPort.Enable = 'off';
                ok = obj.Driver.open(port);
                obj.View.btnOpenPort.Enable = 'on';
                if ok
                    obj.View.btnOpenPort.Text = '关闭串口';
                    obj.notifyUser(['成功打开 ' port],'提示','Icon','success');
                else
                    obj.setPortLocked(false);
                    obj.notifyUser(['无法打开 ' port '，请检查连接及端口占用。'],'错误','Icon','error');
                end
            else
                obj.onStop();
                obj.Driver.close();
                obj.setPortLocked(false);
                obj.View.btnOpenPort.Text = '打开串口';
            end
        end

        function onStartStop(obj, ~, ~)
            if ~obj.IsRunning
                if isempty(obj.Driver.scom)
                    obj.notifyUser( '请先打开串口', '提示', 'Icon', 'warning');
                    return;
                end
                
                if obj.SavePending, return; end
                try
                    obj.Driver.resetInput();
                catch ME
                    obj.onDisconnect(ME);
                    return
                end
                obj.Processor.init();
                obj.IsRunning = true;
                obj.View.btnStartAcq.Text = '停止采集';
                
                if ~isempty(obj.Timer), delete(obj.Timer); end
                obj.Timer = timer('ExecutionMode', 'fixedRate', ...
                    'Period', round(obj.Processor.frametime,3), 'TimerFcn', @obj.mainLoop);
                start(obj.Timer);
            else
                obj.onStop();
            end
        end
        
        function onStop(obj)
            obj.IsRunning = false;
            
            % 如果正在录制，强制停止并保存
            if obj.IsRecording
                obj.onToggleSave(); 
            end
            
            if isvalid(obj.View.UIFigure)
                obj.View.btnStartAcq.Text = '开始采集';
            end
            if ~isempty(obj.Timer), stop(obj.Timer); delete(obj.Timer); end
            obj.Timer = [];
            obj.updateRecordingControls();
        end
        
        function mainLoop(obj, ~, ~)
            if ~obj.IsRunning, return; end
            try
                frames = obj.Driver.readFrames();
            catch ME
                obj.onDisconnect(ME);
                return
            end
            if isempty(frames), return; end
            % 同批完整帧全部按序处理，界面只绘制最后一帧。
            for k = 1:size(frames,1)
                res = obj.Processor.process(frames(k,:));
                if obj.IsRecording
                    obj.RecordingData.timestamps(end+1) = datetime('now');
                    obj.RecordingData.distances(end+1) = res.distance;
                    obj.RecordingData.fft_data(end+1,:) = res.data_FFT;
                    obj.RecordingData.phase_data(end+1,:) = res.breath_wave;
                end
            end

            % 4. 更新 UI
            obj.View.lblPosition.Text = sprintf('%.1f', res.distance * 100);
            obj.View.lblBreathValue.Text = res.breath_str;
            obj.View.lblHeartValue.Text = res.heart_str;
            
            % 绘图
            cla(obj.View.axRuler); hold(obj.View.axRuler, 'on');
            plot(obj.View.axRuler, [res.distance*100 res.distance*100], [0 1], 'r-', 'LineWidth', 3);
            hold(obj.View.axRuler, 'off');
            
            plot(obj.View.axDistanceProfile, obj.Processor.raxis, res.mti_profile);
            title(obj.View.axDistanceProfile, '实时对消单帧距离像');
            grid(obj.View.axDistanceProfile, 'on');
            
            plot(obj.View.axHeartWaveform, obj.Processor.taxis, res.heart_wave, 'Color', [1 0.3 0.3]);
            grid(obj.View.axHeartWaveform, 'on');
            
            plot(obj.View.axTimeWaveform, obj.Processor.taxis, res.breath_wave, 'Color', [0 0.6 1]);
            grid(obj.View.axTimeWaveform, 'on');
        end
        
        function onDisconnect(obj,ME)
            obj.onStop();
            obj.Driver.close();
            obj.setPortLocked(false);
            obj.View.btnOpenPort.Text = '打开串口';
            obj.notifyUser(['串口读取失败，请重新连接。' ME.message],'串口异常');
        end

        function onWindowLenChanged(obj,src,~)
            if ~obj.IsRecording && ~obj.SavePending
                obj.Processor.updateWindow(src.Value);
            end
            seconds = obj.Processor.WindSize / obj.Processor.FS;
            obj.View.efWindowLen.Value = seconds;
            obj.View.spWindowLen.Value = seconds;
            xlim(obj.View.axTimeWaveform,[0 seconds]);
            xlim(obj.View.axHeartWaveform,[0 seconds]);
        end

        function onToggleSave(obj,~,~)
            if obj.SavePending
                obj.saveToFile();
            elseif obj.IsRecording
                obj.IsRecording = false;
                if isempty(obj.RecordingData.timestamps)
                    obj.notifyUser('没有录制到任何数据','提示');
                else
                    obj.RecordingData.label = obj.View.efLabel.Value;
                    a = obj.Processor;
                    obj.RecordingData.parameters = struct('FS',a.FS,'Rres',a.Rres, ...
                        'Range',a.Range,'WindSize',a.WindSize);
                    obj.SavePending = true;
                    obj.saveToFile();
                end
            elseif obj.IsRunning
                obj.initRecordingData();
                obj.IsRecording = true;
            else
                obj.notifyUser('请先开始采集','提示');
            end
            obj.updateRecordingControls();
        end

        function updateRecordingControls(obj)
            locked = obj.IsRecording || obj.SavePending;
            obj.View.efWindowLen.Enable = ~locked;
            obj.View.spWindowLen.Enable = ~locked;
            obj.View.btnStartAcq.Enable = obj.IsRunning || ~obj.SavePending;
            btn = obj.View.btnSaveData;
            if obj.IsRecording
                btn.Text = '结束保存';
                btn.BackgroundColor = [1 0.6 0.6];
            elseif obj.SavePending
                btn.Text = '重试保存';
                btn.BackgroundColor = [1 0.8 0.4];
            else
                btn.Text = '开始保存';
                btn.BackgroundColor = [0.96 0.96 0.96];
            end
        end

        function saveToFile(obj)
            if ~obj.SavePending, return; end
            fname = strtrim(obj.View.efFileName.Value);
            try
                if isempty(fname), error('请输入文件名。'); end
                if ~endsWith(fname,'.mat','IgnoreCase',true), fname = [fname '.mat']; end
                if isfile(fname) || isfolder(fname)
                    error('文件名已存在，请更换文件名。');
                end
                data = obj.RecordingData;
                save(fname,'data');
            catch ME
                obj.notifyUser( ...
                    ['数据仍在内存中，请修改路径或文件名并重试。' ME.message],'保存失败');
                return
            end
            obj.SavePending = false;
            obj.notifyUser(sprintf('已保存 %d 帧到 %s', ...
                numel(data.timestamps),fname),'成功','Icon','success');
        end

        function notifyUser(obj,message,title,varargin)
            if strcmp(obj.View.UIFigure.Visible,'on')
                uialert(obj.View.UIFigure,message,title,varargin{:});
            else
                disp(message);
            end
        end

        function onResetView(obj, ~, ~)
            xlim(obj.View.axHeartWaveform, [0 obj.View.efWindowLen.Value]);
            ylim(obj.View.axHeartWaveform, [-5 5]);
            xlim(obj.View.axTimeWaveform, [0 obj.View.efWindowLen.Value]);
            ylim(obj.View.axTimeWaveform, [-5 5]);
            xlim(obj.View.axDistanceProfile, [0 3.5]);
            ylim(obj.View.axDistanceProfile, [0 15]);
        end
        
        function onClose(obj, ~, ~)
            obj.onStop();
            if obj.SavePending
                obj.notifyUser('仍有未保存的数据，请先重试保存。','未关闭窗口');
                return
            end
            obj.Driver.close();
            delete(obj.View.UIFigure);
            delete(obj);
        end
    end
end
