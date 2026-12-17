function testReliability()
% 在 RadarProject 目录运行。仅使用样例和临时文件，不连接硬件。
s = load('test1.mat','data');
X = s.data.fft_data;
driver = core.SerialDriver();
x = single(X(1,:));
payload = typecast([real(x) imag(x)],'uint8');
packet = [uint8([102 187]) payload uint8([187 102 85 170 15 0 0 0 100 0 1 1 1 0 1:9])];
for cut = 1:numel(packet)-1
    assert(isempty(driver.parseBytes(packet(1:cut))));
    assert(isequal(driver.parseBytes(packet(cut+1:end)),payload));
end
bad = packet;
bad(1203) = 0;
badLen = packet;
badLen(1210) = 255;
zero = [packet(1:1206) uint8([6 0 0 0 100 0 1 1 0 0])];
zero(3) = 42;
frames = driver.parseBytes([uint8([1 102]) bad badLen packet zero packet(1:8)]);
assert(isequal(frames,[payload;zero(3:1202)]) && driver.InvalidFrames>=2);
assert(isequal(driver.parseBytes(packet(9:end)),payload));
a = core.Processor();
r = a.process(payload);
assert(isequal(r.data_FFT,x));
a.updateWindow(1);
a.process(x);
disp('PASS serial splits, recovery and short window');

a = core.Processor();
for k = 1:size(X,1)
    r = a.process(X(k,:));
    if k==300, checkResult(r,'19.7','81'); end
end
checkResult(r,'18.7','69');
disp('PASS test1.mat checkpoints');

folder = tempname;
mkdir(folder);
file = fullfile(folder,'short.mat');
data.fft_data = X(1:3,:);
data.parameters = struct('FS',20,'WindSize',100,'Range',150,'Rres',0.04);
save(file,'data');
p = PlaybackSystem(file);
p.View.UIFigure.Visible = 'off';
cleanupPlayer = onCleanup(@() p.onClose());
assert(p.Processor.FS==20 && p.View.efWindowLen.Value==5);
p.onStartPause();
awaitEnd(p);
assert(~p.IsPlaying && p.CurrentIdx==1 && p.Timer.Period==0.05);
first = p.Processor.fifo_ori;
assert(isequal(first(end-2:end,:),data.fft_data));
p.onStartPause();
awaitEnd(p);
assert(isequal(p.Processor.fifo_ori,first));
oldTimer = p.Timer;
data = rmfield(data,'parameters');
save(file,'data');
p.loadFile(file);
assert(~isvalid(oldTimer) && p.Processor.FS==config.Settings.FS);
p.loadFile('test1.mat');
p.onStartPause();
started = tic;
while p.CurrentIdx==1 && toc(started)<10, pause(0.05); end
p.onStartPause();
idx = p.CurrentIdx;
assert(~p.IsPlaying && idx>1);
pause(0.2);
assert(p.CurrentIdx==idx);
p.onStartPause();
while p.CurrentIdx==idx && toc(started)<15, pause(0.05); end
p.onStartPause();
assert(p.CurrentIdx>idx && isequal(p.Processor.fifo_ori(end,:),X(p.CurrentIdx-1,:)));
clear cleanupPlayer
disp('PASS playback reset, parameters and legacy MAT');

app = RunSystem();
app.View.UIFigure.Visible = 'off';
assert(config.Settings.BaudRate==921600 && ~isprop(app.View,'ddBaudRate'));
app.View.ddPort.Value = 'COM123';
app.setPortLocked(true);
assert(strcmp(app.View.ddPort.Enable,'off') && strcmp(app.View.btnRefreshPorts.Enable,'off'));
app.setPortLocked(false);
assert(strcmp(app.View.ddPort.Value,'COM123') && strcmp(app.View.ddPort.Enable,'on'));
app.refreshPorts();
disp("Detected port: " + string(app.View.ddPort.Value));
cleanupView = onCleanup(@() delete(app.View.UIFigure));
app.View.efWindowLen.Value = 20;
app.onWindowLenChanged(app.View.efWindowLen,[]);
assert(app.Processor.WindSize==200);
app.IsRunning = true;
app.onToggleSave();
assert(strcmp(app.View.spWindowLen.Enable,'off'));
app.RecordingData.timestamps = datetime('now');
app.RecordingData.fft_data = x;
app.RecordingData.distances = 0.55;
app.RecordingData.phase_data = zeros(1,200);
app.View.efWindowLen.Value = 30;
app.onWindowLenChanged(app.View.efWindowLen,[]);
assert(app.View.efWindowLen.Value==20 && isequal(app.RecordingData.fft_data,x));
app.View.efFileName.Value = file;
app.onStop();
assert(app.SavePending && ~app.IsRecording);
old = load(file);
assert(isequal(old.data,data));
newfile = fullfile(folder,'retry.mat');
app.View.efFileName.Value = newfile;
app.onToggleSave();
saved = load(newfile);
assert(isequal(saved.data.fft_data,x) && saved.data.parameters.WindSize==200);
assert(~app.SavePending && strcmp(app.View.spWindowLen.Enable,'on'));
delete(file,newfile);
rmdir(folder);
disp('PASS recording lock, collision and retry');
end

function checkResult(r,br,hr)
assert(abs(r.distance-0.55)<1e-6 && strcmp(r.breath_str,br) && strcmp(r.heart_str,hr));
end

function awaitEnd(p)
started = tic;
while p.IsPlaying && toc(started)<15
    pause(0.05);
end
assert(~p.IsPlaying && strcmp(p.View.btnStartAcq.Text,'重新回放'));
end
