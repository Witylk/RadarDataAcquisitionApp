classdef Filters
    methods (Static)
        function Hd = createBreathBPF(fs)
            if nargin == 0, fs = config.Settings.FS; end
            Hd = core.Filters.bandpass(config.Settings.BreathBand, fs);
        end

        function Hd = createHeartBPF(fs)
            if nargin == 0, fs = config.Settings.FS; end
            Hd = core.Filters.bandpass(config.Settings.HeartBand, fs);
        end
    end

    methods (Static, Access = private)
        function Hd = bandpass(band, fs)
            h = fdesign.bandpass('N,F3dB1,F3dB2', config.Settings.FilterOrder, ...
                band(1), band(2), fs);
            Hd = design(h, 'butter');
        end
    end
end
