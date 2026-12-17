classdef PlaybackSystem < handle
    properties
        View        % 复用界面
        Processor   % 复用算法
        Dataset     % 加载的数据
        Timer       % 定时器
        CurrentIdx  % 当前播放到第几帧
        IsPlaying = false
    end

    methods
        function obj = PlaybackSystem(path)
            if nargin == 0
                [file,folder] = uigetfile('*.mat','选择要回放的数据文件');
                if isequal(file,0), delete(obj); return; end
                path = fullfile(folder,file);
            end
            obj.View = ui.MainView();
            v = obj.View;
            v.btnOpenPort.Text = '加载新文件';
            v.btnOpenPort.ButtonPushedFcn = @obj.onLoadNew;
            v.btnStartAcq.ButtonPushedFcn = @obj.onStartPause;
            v.btnStartAcq.Enable = 'off';
            v.cbDataCollection.Enable = 'off';
            v.lblPort.Visible = 'off';
            v.ddPort.Visible = 'off';
            v.btnRefreshPorts.Visible = 'off';
            v.btnSaveData.Enable = 'off';
            v.efWindowLen.Enable = 'off';
            v.spWindowLen.Enable = 'off';
            v.efFileName.Editable = 'off';
            v.UIFigure.CloseRequestFcn = @obj.onClose;
            obj.loadFile(path);
        end

        function loadFile(obj,path)
            obj.pausePlayback();
            try
                loaded = load(path,'data');
                data = loaded.data;
                validateattributes(data.fft_data,{'double','single'}, ...
                    {'2d','nonempty','finite','ncols',config.Settings.Range});
                params = struct();
                if isfield(data,'parameters'), params = data.parameters; end
                processor = core.Processor(params);
            catch ME
                uialert(obj.View.UIFigure,['无法回放该文件。' ME.message],'文件错误');
                return
            end
            obj.removeTimer();
            obj.Dataset = data;
            obj.Processor = processor;
            obj.CurrentIdx = 1;
            v = obj.View;
            [~,name,ext] = fileparts(path);
            v.UIFigure.Name = ['回放模式 - ' char(name) char(ext)];
            v.btnStartAcq.Text = '开始回放';
            v.btnStartAcq.Enable = 'on';
            v.efFileName.Value = sprintf('帧: 0 / %d',size(data.fft_data,1));
            seconds = processor.WindSize / processor.FS;
            v.efWindowLen.Limits = [0 Inf];
            v.spWindowLen.Limits = [0 Inf];
            v.efWindowLen.Value = seconds;
            v.spWindowLen.Value = seconds;
            cla(v.axRuler); cla(v.axDistanceProfile);
            cla(v.axHeartWaveform); cla(v.axTimeWaveform);
            xlim(v.axTimeWaveform,[0 seconds]);
            xlim(v.axHeartWaveform,[0 seconds]);
            v.lblPosition.Text = '--';
            v.lblBreathValue.Text = '--';
            v.lblHeartValue.Text = '--';
        end

        function onLoadNew(obj,~,~)
            obj.pausePlayback();
            [file,folder] = uigetfile('*.mat','选择要回放的数据文件');
            if ~isequal(file,0), obj.loadFile(fullfile(folder,file)); end
        end

        function onStartPause(obj,~,~)
            if obj.IsPlaying
                obj.pausePlayback();
                return
            end
            if obj.CurrentIdx == 1, obj.Processor.init(); end
            if isempty(obj.Timer)
                obj.Timer = timer('ExecutionMode','fixedRate', ...
                    'Period',round(obj.Processor.frametime,3),'TimerFcn',@obj.playLoop);
            end
            obj.IsPlaying = true;
            obj.View.btnStartAcq.Text = '暂停回放';
            start(obj.Timer);
        end

        function pausePlayback(obj)
            if ~obj.IsPlaying, return; end
            obj.IsPlaying = false;
            stop(obj.Timer);
            obj.View.btnStartAcq.Text = '继续回放';
        end

        function removeTimer(obj)
            obj.pausePlayback();
            if ~isempty(obj.Timer), delete(obj.Timer); end
            obj.Timer = [];
        end

        function playLoop(obj,~,~)
            if ~obj.IsPlaying, return; end
            try
                total = size(obj.Dataset.fft_data,1);
                res = obj.Processor.process(obj.Dataset.fft_data(obj.CurrentIdx,:));
                obj.View.lblPosition.Text = sprintf('%.1f', res.distance * 100);
                obj.View.lblBreathValue.Text = res.breath_str;
                obj.View.lblHeartValue.Text = res.heart_str;

                % 绘图
                plot(obj.View.axHeartWaveform, obj.Processor.taxis, res.heart_wave, 'Color', [1 0.3 0.3]);
                plot(obj.View.axTimeWaveform, obj.Processor.taxis, res.breath_wave, 'Color', [0 0.6 1]);
                plot(obj.View.axDistanceProfile, obj.Processor.raxis, res.mti_profile);

                % 标尺
                cla(obj.View.axRuler); hold(obj.View.axRuler, 'on');
                plot(obj.View.axRuler, [res.distance*100 res.distance*100], [0 1], 'r-', 'LineWidth', 3);
                hold(obj.View.axRuler, 'off');

                obj.View.efFileName.Value = sprintf('帧: %d / %d',obj.CurrentIdx,total);
                if obj.CurrentIdx == total
                    obj.pausePlayback();
                    obj.CurrentIdx = 1;
                    obj.View.btnStartAcq.Text = '重新回放';
                else
                    obj.CurrentIdx = obj.CurrentIdx+1;
                end
            catch ME
                obj.pausePlayback();
                obj.CurrentIdx = 1;
                obj.View.btnStartAcq.Text = '重新回放';
                uialert(obj.View.UIFigure,['回放出错: ' ME.message],'错误');
            end
        end

        function onClose(obj,~,~)
            obj.removeTimer();
            delete(obj.View.UIFigure);
            delete(obj);
        end
    end
end
