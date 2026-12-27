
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
    fprintf('\n%-6s | %-17s | %8s | %6s\n', 'Band', 'Edges (Hz)', 'Gain(dB)', 'Order');
    for k = 1:size(bands, 1)
        flt = eqMain.bandFilters{k};
        if isempty(flt)
            fprintf('%-6d | %7.0f - %-7.0f | %+8.2f | %6s\n', k, bands(k,1), bands(k,2), gainsDb(k), 'skip');
        else
            fprintf('%-6d | %7.0f - %-7.0f | %+8.2f | %6d\n', k, bands(k,1), bands(k,2), gainsDb(k), flt.order);
        end
    end
    if opts.plotAllBands && (opts.showPlots || opts.savePlots)
        for k = 1:length(eqMain.bandFilters)
            flt = eqMain.bandFilters{k};
            if isempty(flt), continue; end
            resp = util.computeFilterResponses(flt, 2048, []);
            ttl = sprintf('Band %d: %g-%g Hz (%s, order %d)', k, bands(k,1), bands(k,2), eqMain.family, flt.order);
            sf = '';
            if opts.savePlots, sf = fullfile(opts.outputDir, sprintf('EQ_Band_%d_%s.png', k, eqMain.family)); end
            fh = util.plotFilterAnalysis(flt, resp, ttl, sf);
            if ~opts.showPlots, close(fh); end
        end
    end
    [yOut, fsOut] = resampleSig(eqMain.yEqualized, fsOrig, opts.outputFs, util);

    savedFiles = struct();
    if opts.saveOutput
        wavP = fullfile(opts.outputDir, sprintf('EQ_Output_%s_%dHz.wav', upper(opts.filterFamily), util.manualRound(fsOut)));
        saveWav(yOut, util.manualRound(fsOut), wavP);
        savedFiles.mainOutput = wavP;
    end
    if opts.playAudio, sound(yOut, fsOut); end

    demo = struct();
    if opts.runComparison
        if strcmpi(opts.filterFamily, 'FIR')
            eqFIR = eqMain;
            eqIIR = runEQ(xOrig, fsOrig, bands, gainsDb, 'IIR', 'butter', 3, util);
        else
            eqIIR = eqMain;
            eqFIR = runEQ(xOrig, fsOrig, bands, gainsDb, 'FIR', 'hamming', 512, util);
        end
        [y4x, fs4x] = resampleSig(eqFIR.yEqualized, fsOrig, 4*fsOrig, util);
        [yH,  fsH]  = resampleSig(eqFIR.yEqualized, fsOrig, 0.5*fsOrig, util);
        if opts.saveOutput
            wav4x = fullfile(opts.outputDir, sprintf('EQ_FIR_4x_%dHz.wav', util.manualRound(fs4x)));
            wavH  = fullfile(opts.outputDir, sprintf('EQ_FIR_0p5x_%dHz.wav', util.manualRound(fsH)));
            saveWav(y4x, util.manualRound(fs4x), wav4x);
            saveWav(yH,  util.manualRound(fsH),  wavH);
            savedFiles.output4x   = wav4x;
            savedFiles.outputHalf = wavH;
        end
        demo = struct('eqFIR', eqFIR, 'eqIIR', eqIIR, 'y4x', y4x, 'fs4x', fs4x, 'yHalf', yH, 'fsHalf', fsH);
        if opts.showPlots || opts.savePlots
            plotEQ(xOrig, eqMain.yEqualized, fsOrig, y4x, fs4x, yH, fsH, opts, util, eqMain);
            fCmp = figure('Name', 'FIR vs IIR PSD', 'Color', 'w');
            [fP, ~, pOrig] = util.computeWelchPSD(mean(xOrig, 2), fsOrig, 2048, 1024, 4096);
            [~,  ~, pFIR]  = util.computeWelchPSD(mean(eqFIR.yEqualized, 2), fsOrig, 2048, 1024, 4096);
            [~,  ~, pIIR]  = util.computeWelchPSD(mean(eqIIR.yEqualized, 2), fsOrig, 2048, 1024, 4096);
            plot(fP, pOrig); hold on; plot(fP, pFIR); plot(fP, pIIR); hold off;
            xlim([0 min(20000, fsOrig/2)]);
            xlabel('Hz'); ylabel('PSD (dB/Hz)'); title('Welch PSD: Original vs FIR vs IIR');
            legend('Original', sprintf('FIR (%s, N=%d)', eqFIR.subtype, eqFIR.order), ...
                sprintf('IIR (%s, N=%d)', eqIIR.subtype, eqIIR.order));
            if opts.savePlots, print(fCmp, fullfile(opts.outputDir, 'EQ_FIR_vs_IIR.png'), '-dpng'); end
            if ~opts.showPlots, close(fCmp); end
        end
    end

    results = struct('xOrig', xOrig, 'fsOrig', fsOrig, 'bandsHz', bands, 'gainsDb', gainsDb, ...
        'gainsLin', gainsLin, 'eqMain', eqMain, 'yOut', yOut, 'fsOut', fsOut, ...
        'savedFiles', savedFiles, 'demoResults', demo);
end

function o = defaultOpts(o, util)
    root = fileparts(mfilename('fullpath'));
    defs = struct('interactive', true, 'audioFile', fullfile(root, 'data', 'Audio', 'demo_podcast_speech.wav'), ...
        'bandMode', 'preset', 'customBands', [], 'gainsDb', [-6 -2 0 3 5 2 -2 -6], ...
        'filterFamily', 'FIR', 'filterSubtype', 'hamming', 'outputFs', [], ...
        'runComparison', true, 'playAudio', false, 'saveOutput', true, ...
        'showPlots', true, 'savePlots', true, 'plotAllBands', false, ...
        'outputDir', fullfile(root, 'output'));
    fn = fieldnames(defs);
    for k = 1:length(fn)
        if ~isfield(o, fn{k}) || (isempty(o.(fn{k})) && ~isempty(defs.(fn{k})))
            o.(fn{k}) = defs.(fn{k});
        end
    end
    if ~isfield(o, 'filterOrder') || isempty(o.filterOrder)
        if strcmpi(o.filterFamily, 'FIR')
            o.filterOrder = 128;
        else
            o.filterOrder = 3;
        end
    end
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
    if ~isempty(fam) && fam == 2
        o.filterFamily = 'IIR';
        tChoice = input('IIR Type [1=Butterworth, 2=Chebyshev I, 3=Chebyshev II]: ');
        if isequal(tChoice, 2), o.filterSubtype = 'cheby1';
        elseif isequal(tChoice, 3), o.filterSubtype = 'cheby2';
        else, o.filterSubtype = 'butter'; end
        ordIn = input('Filter order (Enter for default 3): ');
        if isempty(ordIn), o.filterOrder = 3; else, o.filterOrder = ordIn; end
    else
        o.filterFamily = 'FIR';
        wChoice = input('FIR Window [1=Hamming, 2=Hanning, 3=Blackman]: ');
        if isequal(wChoice, 2), o.filterSubtype = 'hann';
        elseif isequal(wChoice, 3), o.filterSubtype = 'blackman';
        else, o.filterSubtype = 'hamming'; end
        ordIn = input('Filter order (Enter for default 128): ');
        if isempty(ordIn), o.filterOrder = 128; else, o.filterOrder = ordIn; end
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
    pk = max(abs(y(:)));
    if pk > 0.99
        sc = 0.99 / pk; y = sc * y;
        warning('speechEqualizer:peakNorm', 'Peak normalization applied in runEQ (scale factor = %.4f, %.2f dB); effective gains are shifted.', sc, 20*log10(sc));
    end
    eq = struct('family', upper(fam), 'subtype', sub, 'order', ord, 'bandFilters', {flts}, 'yEqualized', y);
end

function [y, fsT] = resampleSig(x, fsO, fsT, util)
    if abs(fsT / fsO - 1) < 1e-6, y = x; return; end
    P = util.manualRound(fsT); Q = util.manualRound(fsO);
    y = resample(x, P, Q);
end

function saveWav(y, fs, p)
    pk = max(abs(y(:)));
    if pk > 0.99
        sc = 0.99 / pk; y = sc * y;
        warning('speechEqualizer:saveNorm', 'Peak normalization applied in saveWav (scale factor = %.4f, %.2f dB); effective gains are shifted.', sc, 20*log10(sc));
    end
    audiowrite(p, y, fs);
end

function plotEQ(x, y, fs, y4, fs4, yH, fsH, opts, util, eqInfo)
    xm = mean(x, 2); ym = mean(y, 2); xm = xm(:); ym = ym(:); N = length(xm);
    nHalf = util.manualFloor(N / 2);
    fV = (0:nHalf)' * fs / N; pm = fV <= min(20000, fs/2);
    X = fft(xm); Y = fft(ym);
    X = X(1:(nHalf + 1)); Y = Y(1:(nHalf + 1));
    f1 = figure('Name', 'EQ Comparison', 'Color', 'w');
    subplot(2,1,1); plot(fV(pm), 20*log10(abs(X(pm))/N + 1e-12)); hold on;
    plot(fV(pm), 20*log10(abs(Y(pm))/N + 1e-12)); hold off;
    title('FFT Spectrum'); xlabel('Hz'); ylabel('dB'); legend('Original', 'Equalized');
    [fP, ~, p0] = util.computeWelchPSD(xm, fs, 2048, 1024, 4096);
    [~,  ~, p1] = util.computeWelchPSD(ym, fs, 2048, 1024, 4096);
    subplot(2,1,2); plot(fP, p0); hold on; plot(fP, p1); hold off;
    title('Welch PSD'); xlabel('Hz'); ylabel('dB/Hz'); legend('Original', 'Equalized');
    if opts.savePlots, print(f1, fullfile(opts.outputDir, 'EQ_Comparison.png'), '-dpng'); end
    if ~opts.showPlots, close(f1); end

    f2 = figure('Name', 'Resampling', 'Color', 'w');
    [f4, ~, p4] = util.computeWelchPSD(mean(y4,2), fs4, 4096, 2048, 8192);
    [fH, ~, pH] = util.computeWelchPSD(mean(yH,2), fsH, 1024, 512,  2048);
    subplot(2,1,1); plot(f4, p4); title('4x Upsampled PSD'); xlabel('Hz');
    subplot(2,1,2); plot(fH, pH); title('0.5x Downsampled PSD'); xlabel('Hz');
    if opts.savePlots, print(f2, fullfile(opts.outputDir, 'EQ_Resampling.png'), '-dpng'); end
    if ~opts.showPlots, close(f2); end

    yAlign = ym; famLbl = '';
    if nargin >= 10 && ~isempty(eqInfo)
        famLbl = eqInfo.family;
        if strcmpi(eqInfo.family, 'FIR')
            lag = util.manualRound(eqInfo.order / 2);
            if lag > 0 && lag < N, yAlign = [ym((lag + 1):end); zeros(lag, 1)]; end
        end
    end
    nSeg = min(N, util.manualRound(0.5 * fs));
    tSeg = (0:(nSeg - 1))' / fs;
    f3 = figure('Name', 'EQ Time-Domain Comparison', 'Color', 'w');
    plot(tSeg, xm(1:nSeg)); hold on; plot(tSeg, yAlign(1:nSeg)); hold off;
    xlabel('Time (s)'); ylabel('Amplitude');
    title(sprintf('Time-Domain Comparison (0-%.2f s, %s)', tSeg(end), famLbl));
    legend('Original', 'Equalized');
    if opts.savePlots, print(f3, fullfile(opts.outputDir, 'EQ_TimeDomain.png'), '-dpng'); end
    if ~opts.showPlots, close(f3); end

    f4 = figure('Name', 'EQ Spectrogram', 'Color', 'w');
    [S0, fS, tS] = util.computeSTFT(xm, fs, 1024, 256, 1024);
    [S1, ~,  ~]  = util.computeSTFT(ym, fs, 1024, 256, 1024);
    cHi = max([S0(:); S1(:)]);
    cLo = max(min([S0(:); S1(:)]), cHi - 100);
    if cHi <= cLo, cHi = cLo + 1; end
    subplot(2,1,1); imagesc(tS, fS, S0); axis xy; ylim([0 min(20000, fs/2)]); caxis([cLo cHi]); colorbar;
    title('Original Spectrogram (dB)'); xlabel('Time (s)'); ylabel('Hz');
    subplot(2,1,2); imagesc(tS, fS, S1); axis xy; ylim([0 min(20000, fs/2)]); caxis([cLo cHi]); colorbar;
    title('Equalized Spectrogram (dB)'); xlabel('Time (s)'); ylabel('Hz');
    if opts.savePlots, print(f4, fullfile(opts.outputDir, 'EQ_Spectrogram.png'), '-dpng'); end
    if ~opts.showPlots, close(f4); end
end
