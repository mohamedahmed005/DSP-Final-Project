function results = speechEqualizer(options)
    util = signalUtilities();
    if nargin < 1 || isempty(options), options = struct(); end
    opts = defaultOpts(options, util);
    if opts.interactive, opts = askInputs(opts, util); end

    if ~exist(opts.audioFile, 'file'), error('Audio file not found: %s', opts.audioFile); end
    [xOrig, fsOrig] = audioread(opts.audioFile);
    xOrig = double(xOrig);
    if isempty(opts.outputFs), opts.outputFs = fsOrig; end

    if strcmpi(opts.bandMode, 'preset')
        bands = [0 200; 200 500; 500 1000; 1000 2000; 2000 4000; 4000 6000; 6000 10000; 10000 20000];
    else
        bands = validateBands(opts.customBands);
    end
    gainsDb = opts.gainsDb(:)';
    if length(gainsDb) ~= size(bands, 1), error('Gains length mismatch'); end
    gainsLin = 10 .^ (gainsDb / 20);

    eqMain = runEQ(xOrig, fsOrig, bands, gainsDb, opts.filterFamily, opts.filterSubtype, opts.filterOrder, util);
    [yOut, fsOut] = resampleSig(eqMain.yEqualized, fsOrig, opts.outputFs, util);

    savedFiles = struct();
    if opts.saveOutput
        wavP = fullfile(opts.outputDir, sprintf('EQ_Output_%s_%dHz.wav', upper(opts.filterFamily), util.manualRound(fsOut)));
        saveWav(yOut, fsOut, wavP);
        savedFiles.mainOutput = wavP;
    end
    if opts.playAudio, sound(yOut, fsOut); end

    demo = struct();
    if opts.runComparison
        if strcmpi(opts.filterFamily, 'FIR')
            eqFIR = eqMain; eqIIR = runEQ(xOrig, fsOrig, bands, gainsDb, 'IIR', 'butter', 3, util);
        else
            eqIIR = eqMain; eqFIR = runEQ(xOrig, fsOrig, bands, gainsDb, 'FIR', 'hamming', 512, util);
        end
        [y4x, fs4x] = resampleSig(eqFIR.yEqualized, fsOrig, 4*fsOrig, util);
        [yH,  fsH]  = resampleSig(eqFIR.yEqualized, fsOrig, 0.5*fsOrig, util);
        demo = struct('eqFIR', eqFIR, 'eqIIR', eqIIR, 'y4x', y4x, 'fs4x', fs4x, 'yHalf', yH, 'fsHalf', fsH);
        if opts.showPlots || opts.savePlots
            plotEQ(xOrig, eqMain.yEqualized, fsOrig, y4x, fs4x, yH, fsH, opts, util);
        end
    end

    results = struct('xOrig', xOrig, 'fsOrig', fsOrig, 'bandsHz', bands, 'gainsDb', gainsDb, ...
        'gainsLin', gainsLin, 'eqMain', eqMain, 'yOut', yOut, 'fsOut', fsOut, ...
        'savedFiles', savedFiles, 'demoResults', demo);
end

function o = defaultOpts(o, util)
    root = fileparts(mfilename('fullpath'));
    if ~isfield(o, 'interactive'),   o.interactive   = true; end
    if ~isfield(o, 'audioFile') || isempty(o.audioFile), o.audioFile = fullfile(root, 'data', 'Audio', 'demo_podcast_speech.wav'); end
    if ~isfield(o, 'bandMode'),      o.bandMode      = 'preset'; end
    if ~isfield(o, 'customBands'),   o.customBands   = []; end
    if ~isfield(o, 'gainsDb') || isempty(o.gainsDb), o.gainsDb = [-6 -2 0 3 5 2 -2 -6]; end
    if ~isfield(o, 'filterFamily'),  o.filterFamily  = 'FIR'; end
    if ~isfield(o, 'filterSubtype') || isempty(o.filterSubtype), o.filterSubtype = 'hamming'; end
    if ~isfield(o, 'filterOrder') || isempty(o.filterOrder)
        if strcmpi(o.filterFamily, 'FIR'), o.filterOrder = 512; else, o.filterOrder = 3; end
    end
    if ~isfield(o, 'outputFs'),      o.outputFs      = []; end
    if ~isfield(o, 'runComparison'), o.runComparison = true; end
    if ~isfield(o, 'playAudio'),     o.playAudio     = false; end
    if ~isfield(o, 'saveOutput'),    o.saveOutput    = true; end
    if ~isfield(o, 'showPlots'),     o.showPlots     = true; end
    if ~isfield(o, 'savePlots'),     o.savePlots     = true; end
    if ~isfield(o, 'plotAllBands'),  o.plotAllBands  = false; end
    if ~isfield(o, 'outputDir') || isempty(o.outputDir), o.outputDir = fullfile(root, 'output'); end
    util.ensureFolder(o.outputDir);
end

function o = askInputs(o, ~)
    f = strtrim(input('Audio path (Enter for default): ', 's'));
    if ~isempty(f), o.audioFile = f; end
    m = input('Band Mode [1=Preset, 2=Custom]: ');
    if m == 2
        o.bandMode = 'custom';
        edges = input('Interior cutoffs vector (e.g. [300 1000 4000]): ');
        ae = [0 edges(:)' 20000];
        o.customBands = [ae(1:end-1)' ae(2:end)'];
        o.gainsDb = input('Gains vector (dB): ');
    else
        g = input('Gains vector (Enter for default [-6 -2 0 3 5 2 -2 -6]): ');
        if ~isempty(g), o.gainsDb = g; end
    end
    fam = input('Filter [1=FIR, 2=IIR]: ');
    if fam == 2
        o.filterFamily = 'IIR'; o.filterSubtype = 'butter'; o.filterOrder = 3;
    else
        o.filterFamily = 'FIR'; o.filterSubtype = 'hamming'; o.filterOrder = 512;
    end
    fsIn = input('Output Fs (Enter to keep original): ');
    if ~isempty(fsIn), o.outputFs = fsIn; end
end

function b = validateBands(b)
    K = size(b, 1);
    if size(b, 2) ~= 2 || K < 4 || K > 12 || b(1,1) ~= 0 || b(K,2) ~= 20000
        error('Custom bands must be 4-12 contiguous bands from 0 to 20000 Hz.');
    end
    for k = 1:K
        if b(k,1) >= b(k,2), error('Invalid band edges'); end
        if k > 1 && b(k,1) ~= b(k-1,2), error('Bands must not overlap or have gaps'); end
    end
end

function eq = runEQ(x, fs, bands, gainsDb, fam, sub, ord, util)
    nyq = fs / 2; K = size(bands, 1); A = 10 .^ (gainsDb / 20);
    y = zeros(size(x)); flts = cell(1, K);
    for k = 1:K
        f1 = bands(k,1); f2 = bands(k,2);
        if f1 >= 0.995 * nyq, continue; end
        isTop = (f2 >= 0.995 * nyq);
        if isTop, f2 = 0.99 * nyq; end
        if f1 <= 0, fType = 'low'; fc = f2;
        elseif isTop, fType = 'high'; fc = f1;
        else, fType = 'bandpass'; fc = [f1 f2]; end
        if strcmpi(fam, 'FIR'), flt = util.designFIRWindow(ord, fc, fs, fType, sub, false);
        else, flt = util.designIIRFilter(sub, ord, fc, fs, fType, 0.5, 40); end
        y = y + A(k) * util.applyFilter(flt, x);
        flts{k} = flt;
    end
    pk = max(abs(y(:))); if pk > 0.99, y = 0.99 * y / pk; end
    eq = struct('family', upper(fam), 'subtype', sub, 'order', ord, 'bandFilters', {flts}, 'yEqualized', y);
end

function [y, fsT] = resampleSig(x, fsO, fsT, util)
    r = fsT / fsO; nC = size(x, 2);
    if abs(r - 1) < 1e-6, y = x; return; end
    rUp = util.manualRound(r);
    if rUp >= 2 && abs(r - rUp) < 1e-6
        lpf = util.designFIRWindow(80, 0.45*fsO, fsO*rUp, 'low', 'hamming', true);
        y = zeros(size(x,1)*rUp, nC);
        for c = 1:nC, y(:,c) = rUp * util.applyFilter(lpf, upsample(x(:,c), rUp)); end
        return;
    end
    rDn = util.manualRound(fsO / fsT);
    if rDn >= 2 && abs(fsO/fsT - rDn) < 1e-6
        lpf = util.designFIRWindow(80, 0.45*fsT, fsO, 'low', 'hamming', true);
        d1 = downsample(util.applyFilter(lpf, x(:,1)), rDn);
        y = zeros(length(d1), nC); y(:,1) = d1;
        for c = 2:nC, y(:,c) = downsample(util.applyFilter(lpf, x(:,c)), rDn); end
        return;
    end
    P = util.manualRound(fsT); Q = util.manualRound(fsO);
    y = resample(x, P, Q);
end

function saveWav(y, fs, p)
    pk = max(abs(y(:))); if pk > 0.99, y = 0.99 * y / pk; end
    audiowrite(p, y, fs);
end

function plotEQ(x, y, fs, y4, fs4, yH, fsH, opts, util)
    xm = mean(x, 2); ym = mean(y, 2); N = length(xm);
    fV = linspace(-fs/2, fs/2, N); pm = (fV >= 0) & (fV <= min(20000, fs/2));
    f1 = figure('Name', 'EQ Comparison', 'Color', 'w');
    subplot(2,1,1); plot(fV(pm), 20*log10(abs(fftshift(fft(xm(pm))))/N + 1e-12)); hold on;
    plot(fV(pm), 20*log10(abs(fftshift(fft(ym(pm))))/N + 1e-12)); hold off; title('FFT Spectrum'); xlabel('Hz');
    [fP, ~, p0] = util.computeWelchPSD(xm, fs, 2048, 1024, 4096);
    [~,  ~, p1] = util.computeWelchPSD(ym, fs, 2048, 1024, 4096);
    subplot(2,1,2); plot(fP, p0); hold on; plot(fP, p1); hold off; title('Welch PSD'); xlabel('Hz');
    if opts.savePlots, print(f1, fullfile(opts.outputDir, 'EQ_Comparison.png'), '-dpng'); end
    if ~opts.showPlots, close(f1); end

    f2 = figure('Name', 'Resampling', 'Color', 'w');
    [f4, ~, p4] = util.computeWelchPSD(mean(y4,2), fs4, 4096, 2048, 8192);
    [fH, ~, pH] = util.computeWelchPSD(mean(yH,2), fsH, 1024, 512,  2048);
    subplot(2,1,1); plot(f4, p4); title('4x Upsampled PSD'); xlabel('Hz');
    subplot(2,1,2); plot(fH, pH); title('0.5x Downsampled PSD'); xlabel('Hz');
    if opts.savePlots, print(f2, fullfile(opts.outputDir, 'EQ_Resampling.png'), '-dpng'); end
    if ~opts.showPlots, close(f2); end
end
