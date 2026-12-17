classdef SerialDriver < handle
    properties
        scom
    end
    
    properties (SetAccess = private)
        Buffer = uint8([])
        InvalidFrames = 0
    end

    methods (Static)
        function ports = availablePorts()
            ports = reshape(serialportlist("available"),1,[]);
            if ~ispc || isempty(ports), return; end
            % 只查询 Windows 的在线设备映射，不打开端口或发送探测指令。
            try
                key = 'HARDWARE\DEVICEMAP\SERIALCOMM';
                names = winqueryreg('name','HKEY_LOCAL_MACHINE',key);
                preferred = false(size(ports));
                for k = 1:numel(names)
                    if contains(names{k},'Silabser','IgnoreCase',true)
                        port = winqueryreg('HKEY_LOCAL_MACHINE',key,names{k});
                        preferred = preferred | strcmpi(ports,port);
                    end
                end
                ports = [ports(preferred) ports(~preferred)];
            catch ME
                warning('Radar:PortLookup','无法识别串口型号，保留系统列表。%s',ME.message);
            end
        end
    end

    methods
        function ok = open(obj, port)
            try
                obj.close();
                obj.scom = serialport(port, config.Settings.BaudRate, "Timeout", 1);
                configureTerminator(obj.scom, "LF");
                flush(obj.scom);
                % 发送初始化指令
                writeline(obj.scom, 'AT+STOP'); pause(0.5);
                writeline(obj.scom, 'AT+RESET'); pause(0.5);
                writeline(obj.scom, 'AT+START'); pause(0.5);
                ok = true;
            catch ME
                obj.close();
                warning('Radar:Open','%s',ME.message);
                ok = false;
            end
        end
        
        function close(obj)
            if ~isempty(obj.scom) && isvalid(obj.scom)
                try writeline(obj.scom, 'AT+STOP'); catch, end
                delete(obj.scom);
            end
            obj.scom = [];
            obj.resetInput();
        end
        
        function resetInput(obj)
            obj.Buffer = uint8([]);
            obj.InvalidFrames = 0;
            if ~isempty(obj.scom), flush(obj.scom,'input'); end
        end

        function frames = readFrames(obj)
            n = obj.scom.NumBytesAvailable;
            bytes = uint8([]);
            if n > 0, bytes = read(obj.scom,n,'uint8'); end
            frames = obj.parseBytes(bytes);
        end

        function frames = parseBytes(obj,bytes)
            % 与 Usart_Protocol.c 中的 numTLV=1 格式对应。保留跨回调的残帧。
            n = 8 * config.Settings.Range;
            frames = zeros(0,n,'uint8');
            buf = [obj.Buffer reshape(uint8(bytes),1,[])];
            pos = 1;
            while pos < numel(buf)
                if buf(pos) ~= 102 || buf(pos+1) ~= 187 % 66 BB
                    pos = pos+1;
                    continue
                end
                tail = pos+2+n;
                if numel(buf) < tail+13, break; end
                % BB 66、55 AA、小端长度、时间间隔、TLV 数、类型、目标数
                len = double(buf(tail+4:tail+7))*[1;256;65536;16777216];
                count = double(buf(tail+12:tail+13))*[1;256];
                if ~isequal(buf(tail:tail+3),uint8([187 102 85 170])) || ...
                        any(buf(tail+10:tail+11) ~= 1) || count > config.Settings.MaxTargets || len ~= 6+9*count
                    obj.InvalidFrames = obj.InvalidFrames+1;
                    pos = pos+1;
                    continue
                end
                last = tail+7+len;
                if last > numel(buf), break; end
                frames(end+1,:) = buf(pos+2:tail-1); %#ok<AGROW>
                pos = last+1;
            end
            if pos == numel(buf) && buf(pos) ~= 102, pos = pos+1; end
            obj.Buffer = buf(pos:end);
        end
    end
end
