classdef Processor < handle
    properties
        % 参数
        FS, Rres, Range, WindSize
        frametime, raxis, taxis
        
        % 状态缓存
        data_FFT_old
        fifo_ori
        fifo_mti
        
        % 滤波器
        Hd_breath
        Hd_heart
        
    end

    methods
        function obj = Processor(params)
            if nargin == 0, params = struct(); end
            validateattributes(params, {'struct'}, {'scalar'});
            cfg = config.Settings;
            obj.FS = cfg.FS;
            obj.Rres = cfg.Rres;
            obj.Range = cfg.Range;
            if isfield(params,'FS'), obj.FS = params.FS; end
            if isfield(params,'Rres'), obj.Rres = params.Rres; end
            if isfield(params,'Range') && ~isequal(double(params.Range),cfg.Range)
                error('Radar:Range','录制文件的距离单元数与当前协议不一致。');
            end
            validateattributes(obj.FS, {'numeric'}, {'scalar','real','finite', ...
                '>',2*max([cfg.BreathBand cfg.HeartBand]),'<=',1000});
            validateattributes(obj.Rres, {'numeric'}, {'scalar','real','positive','finite'});
            obj.FS = double(obj.FS);
            obj.Rres = double(obj.Rres);
            obj.WindSize = round(cfg.WindowSeconds * obj.FS);
            if isfield(params,'WindSize'), obj.WindSize = params.WindSize; end
            validateattributes(obj.WindSize, {'numeric'}, {'scalar','real','integer', ...
                '>=',3,'<=',ceil(cfg.WindowLimits(2)*obj.FS)});
            obj.WindSize = double(obj.WindSize);
            obj.init();
        end

        function init(obj)
            obj.frametime = 1 / obj.FS;
            obj.raxis = (0:obj.Range-1) * obj.Rres;
            obj.taxis = (0:obj.WindSize-1) * obj.frametime;
            obj.data_FFT_old = zeros(1, obj.Range);
            obj.fifo_ori = zeros(obj.WindSize, obj.Range);
            obj.fifo_mti = zeros(obj.WindSize, obj.Range);
            obj.Hd_breath = core.Filters.createBreathBPF(obj.FS);
            obj.Hd_heart = core.Filters.createHeartBPF(obj.FS);
        end

        function updateWindow(obj, seconds)
            limits = config.Settings.WindowLimits;
            validateattributes(seconds, {'numeric'}, ...
                {'scalar','real','finite','>=',limits(1),'<=',limits(2)});
            obj.WindSize = round(seconds * obj.FS);
            obj.init();
        end

        function res = process(obj, input_data)
            cfg = config.Settings;
            input_data = reshape(input_data,1,[]);
            if numel(input_data) == 8*obj.Range
                v = typecast(uint8(input_data),'single');
                data_FFT = v(1:obj.Range) + 1i*v(obj.Range+1:end);
            elseif numel(input_data) == obj.Range
                data_FFT = input_data;
            else
                error('Radar:FrameSize','输入长度与距离谱及串口载荷均不匹配。');
            end

            % 时间窗口与目标选择
            obj.fifo_ori(1:end-1, :) = obj.fifo_ori(2:end, :);
            obj.fifo_ori(end, :) = data_FFT; 
            
            obj.fifo_mti = abs(obj.fifo_ori - mean(obj.fifo_ori, 1));
            fifo_mti_sum = sum(obj.fifo_mti, 1);
            
            [~, p] = max(fifo_mti_sum(1:min(cfg.SearchBins,obj.Range)));
            distance = p * obj.Rres;
            
            % 相邻帧距离像独立于整窗定位结果
            data_FFT_mti = abs(data_FFT - obj.data_FFT_old);
            obj.data_FFT_old = data_FFT;

            % 检峰与绘图共用同一组滤波输出
            full_phase_breath = angle(obj.fifo_ori(:, p))';
            full_phase_temp = [diff(unwrap(full_phase_breath)), 0];
            
            full_breath_filtered = filter(obj.Hd_breath, full_phase_temp);
            full_heart_filtered = filter(obj.Hd_heart, full_phase_temp);
            
            b_rate = 0;
            breath_str = '--';
            minGap = round(obj.FS * cfg.BreathPeakSeconds);
            if numel(full_breath_filtered) > minGap
                [pks, locs] = findpeaks(full_breath_filtered,'MinPeakDistance',minGap);
                peaks = locs(pks > cfg.BreathThreshold);
                if numel(peaks) >= 2
                    b_rate = 60 / (mean(diff(peaks)) / obj.FS);
                    breath_str = sprintf('%.1f',b_rate);
                end
            end

            hr = 0;
            heart_str = '--';
            skip = round(cfg.HeartSkipSeconds * obj.FS);
            calc_data = full_heart_filtered(skip:end);
            minGap = floor(obj.FS * cfg.HeartPeakSeconds);
            if numel(calc_data) >= max(3,minGap+1) && max(calc_data) >= cfg.HeartThreshold
                [~, peaks] = findpeaks(calc_data,'MinPeakDistance',minGap, ...
                    'MinPeakHeight',cfg.HeartThreshold);
                if numel(peaks) >= 2
                    rate = 60 / (mean(diff(peaks)) / obj.FS);
                    if rate >= cfg.HeartRateLimits(1) && rate <= cfg.HeartRateLimits(2)
                        hr = rate;
                        heart_str = sprintf('%.0f',hr);
                    end
                end
            end

            % 打包结果
            res.distance = distance;
            res.data_FFT = data_FFT;
            res.mti_profile = data_FFT_mti;
            res.breath_wave = full_breath_filtered; 
            res.heart_wave = full_heart_filtered;
            res.breath_str = breath_str;
            res.heart_str = heart_str;
            res.b_rate_val = b_rate; % 方便回放使用
            res.h_rate_val = hr;
        end
    end
end
