function results = ecgDenoising(options)
    util = signalUtilities();
    if nargin < 1 || isempty(options), options = struct(); end
    if ~isfield(options, 'interactive'), options.interactive = true; end
    if ~isfield(options, 'showPlots'),   options.showPlots   = true; end
    if ~isfield(options, 'savePlots'),   options.savePlots   = true; end
    if ~isfield(options, 'dataFile'),    options.dataFile    = '';   end
    if ~isfield(options, 'outputDir') || isempty(options.outputDir)
        options.outputDir = fullfile(fileparts(mfilename('fullpath')), 'output');
    end
    util.ensureFolder(options.outputDir);

    ecgData = loadOrGenECG(options, util);
    xNoisy = ecgData.ecgNoisy; xClean = ecgData.ecgClean; fs = ecgData.fs; t = ecgData.t;

    stHP = util.designFIRWindow(500, 0.65, fs, 'high', 'hamming', true);
    stNT = util.designFIRWindow(360, [47.5 52.5], fs, 'stop', 'hamming', true);
    stLP = util.designFIRWindow(80,  90,   fs, 'low',  'hamming', true);
    bTot = conv(conv(stHP.b, stNT.b), stLP.b);
    firF = struct('b', bTot, 'a', 1, 'sos', [], 'g', 1, 'z', [], 'p', zeros(length(bTot)-1,1), ...
        'k', bTot(1), 'order', length(bTot)-1, 'isIIR', false, 'method', 'FIR Hamming', 'fs', fs);

    butF = util.cascadeIIRStages({ ...
        util.designIIRFilter('butter', 4, 0.5, fs, 'high'), ...
        util.designIIRFilter('butter', 2, [48 52], fs, 'stop'), ...
        util.designIIRFilter('butter', 6, 90, fs, 'low')}, 'Butterworth IIR');

    chbF = util.cascadeIIRStages({ ...
        util.designIIRFilter('cheby1', 4, 0.5, fs, 'high', 0.5), ...
        util.designIIRFilter('cheby1', 2, [48 52], fs, 'stop', 0.5), ...
        util.designIIRFilter('cheby1', 6, 90, fs, 'low', 0.5)}, 'Chebyshev I IIR');

    filters = {firF, butF, chbF};
    names = {'FIR_Hamming', 'IIR_Butterworth', 'IIR_Chebyshev1'};
    [fPsd, psdInLin, psdInDb] = util.computeWelchPSD(xNoisy, fs, 512, 256, 2048);

    if ~isempty(xClean), snrIn = alignedSNR(xClean, xNoisy, 0, 500);
    else, snrIn = specSNR(fPsd, psdInLin); end

    responses = cell(1,3); filteredSignals = cell(1,3); metrics = cell(1,3);
    fprintf('\n%-18s | %5s | %6s | %7s | %7s | %7s | %7s\n', 'Filter', 'Order', 'MACs', 'OutSNR', 'dSNR', 'Rej50', 'RejEMG');
    for k = 1:3
        flt = filters{k};
        resp = util.computeFilterResponses(flt, 2048, []);
        y = util.applyFilter(flt, xNoisy);
        responses{k} = resp; filteredSignals{k} = y;
        m = evalECG(flt, xNoisy, xClean, y, fPsd, psdInLin, snrIn, fs, util);
        metrics{k} = m;
        fprintf('%-18s | %5d | %6d | %7.2f | %+7.2f | %7.1f | %7.1f\n', ...
            flt.method, m.order, m.macsPerSample, m.snrOutDb, m.snrGainDb, m.rej50_dB, m.rejEMG_dB);

        if options.showPlots || options.savePlots
            sf = ''; if options.savePlots, sf = fullfile(options.outputDir, ['ECG_FilterAnalysis_' names{k} '.png']); end
            fh = util.plotFilterAnalysis(flt, resp, flt.method, sf);
            if ~options.showPlots, close(fh); end
        end
    end

    if options.showPlots || options.savePlots
        plotECG(t, xNoisy, xClean, filteredSignals, filters, metrics, fs, fPsd, psdInDb, options, util);
    end
    if options.savePlots
        save(fullfile(options.outputDir, 'ecg_filter_coefficients.mat'), 'firF', 'butF', 'chbF', 'metrics');
    end

    results = struct('ecgData', ecgData, 'filters', {filters}, 'responses', {responses}, ...
        'filteredSignals', {filteredSignals}, 'metrics', {metrics}, 'snrInputDb', snrIn);
end

function d = loadOrGenECG(opts, util)
    defMat = fullfile(fileparts(mfilename('fullpath')), 'data', 'ECG', 'demo_ecg_360hz.mat');
    f = opts.dataFile;
    if opts.interactive && isempty(f)
        c = input('ECG Source [1=Default, 2=Custom File, 3=Generate Synthetic]: ');
        if isempty(c) || c == 1, f = defMat;
        elseif c == 2, f = strtrim(input('Path: ', 's'));
        else, d = genSynthECG(360, 10, util); return; end
    elseif isempty(f), f = defMat; end

    if ~exist(f, 'file'), d = genSynthECG(360, 10, util); return; end
    [~, ~, ext] = fileparts(f);
    ecgClean = []; fs = 360;
    if strcmpi(ext, '.mat')
        r = load(f);
        if isfield(r, 'ecg_noisy'), x = r.ecg_noisy; elseif isfield(r, 'ecg'), x = r.ecg;
        else, fn = fieldnames(r); x = r.(fn{1}); end
        if isfield(r, 'ecg_clean'), ecgClean = double(r.ecg_clean(:)); end
        if isfield(r, 'fs'), fs = double(r.fs(1)); end
    else
        m = load(f); x = m(:, min(2, size(m,2)));
    end
    x = double(x(:));
    d = struct('ecgNoisy', x, 'ecgClean', ecgClean, 'fs', fs, 't', (0:(length(x)-1))'/fs);
end

function d = genSynthECG(fs, dur, util)
    N = util.manualRound(fs * dur); t = (0:(N-1))' / fs;
    xC = zeros(N, 1);
    w = [0.16 0.14 0.025; 0.27 -0.15 0.010; 0.30 1.25 0.012; 0.33 -0.25 0.011; 0.50 0.30 0.045];
    b0 = 0;
    while b0 < dur
        for i = 1:5, xC = xC + w(i,2)*exp(-0.5*((t - (b0+w(i,1)))/w(i,3)).^2); end
        b0 = b0 + 60/72;
    end
    xC = xC - mean(xC);
    bw  = 0.35*sin(2*pi*0.22*t) + 0.18*cos(2*pi*0.38*t);
    pli = 0.28*sin(2*pi*50*t + 0.4);
    emg = util.applyFilter(util.designFIRWindow(100, [20 150], fs, 'bandpass', 'hamming', true), randn(N,1));
    emg = 0.09 * emg / (std(emg) + 1e-12);
    d = struct('ecgNoisy', xC + bw + pli + emg, 'ecgClean', xC, 'fs', fs, 't', t);
end

function m = evalECG(flt, xN, xC, y, fPsd, psdIn, snrIn, fs, util)
    if ~flt.isIIR, lag = util.manualRound(flt.order / 2);
    else
        ref = xN; if ~isempty(xC), ref = xC; end
        bestC = -1e30; lag = 0;
        for L = 0:30
            c = sum(ref(501:end-30) .* y(501+L:end-30+L));
            if c > bestC, bestC = c; lag = L; end
        end
    end
    [fO, psdO, psdODb] = util.computeWelchPSD(y(501:end), fs, 512, 256, 2048);
    if ~isempty(xC), snrO = alignedSNR(xC, y, lag, 500); else, snrO = specSNR(fO, psdO); end
    [~, i50] = min(abs(fPsd - 50));
    iBW = fPsd < 0.5; iEM = (fPsd >= 105) & (fPsd <= 150);
    m = struct('order', flt.order, 'lagSamples', lag, 'latencyMs', lag*1000/fs, ...
        'macsPerSample', flt.order + 1, 'isStable', true, 'snrOutDb', snrO, ...
        'snrGainDb', snrO - snrIn, 'psdOutDb', psdODb, ...
        'rejBW_dB', 10*log10((sum(psdIn(iBW))+1e-15)/(sum(psdO(iBW))+1e-15)), ...
        'rej50_dB', 10*log10((psdIn(i50)+1e-15)/(psdO(i50)+1e-15)), ...
        'rejEMG_dB', 10*log10((sum(psdIn(iEM))+1e-15)/(sum(psdO(iEM))+1e-15)));
    if flt.isIIR
        m.macsPerSample = 5*size(flt.sos,1) + 1;
        m.isStable = all(abs(flt.p) < 1);
    end
end

function s = alignedSNR(c, y, lag, m)
    N = length(c); i1 = m+1; i2 = N-m-lag;
    cs = c(i1:i2); ys = y(i1+lag:i2+lag);
    s = 10 * log10(sum(cs.^2) / (sum((ys - cs).^2) + 1e-12));
end

function s = specSNR(f, p)
    inB = (f >= 0.5) & (f <= 100) & ~((f >= 48) & (f <= 52));
    s = 10 * log10((sum(p(inB)) + 1e-15) / (sum(p(~inB)) + 1e-15));
end

function plotECG(t, xN, xC, ys, flts, ms, fs, fPsd, psdInDb, opts, util)
    idx = (t >= 3) & (t <= 6);
    f1 = figure('Name', 'ECG Time', 'Color', 'w');
    subplot(4,1,1); plot(t(idx), xN(idx)); title('Noisy ECG');
    for k = 1:3
        subplot(4,1,k+1);
        L = ms{k}.lagSamples; yS = [ys{k}(L+1:end); zeros(L,1)];
        plot(t(idx), yS(idx));
        if ~isempty(xC), hold on; plot(t(idx), xC(idx), 'k:'); hold off; end
        title(sprintf('%s (dSNR=%+.2f dB)', flts{k}.method, ms{k}.snrGainDb));
    end
    if opts.savePlots, print(f1, fullfile(opts.outputDir, 'ECG_TimeDomain_Comparison.png'), '-dpng'); end
    if ~opts.showPlots, close(f1); end

    f2 = figure('Name', 'ECG PSD', 'Color', 'w');
    plot(fPsd, psdInDb); hold on;
    for k = 1:3, plot(fPsd, ms{k}.psdOutDb); end
    hold off; xlim([0 fs/2]); xlabel('Hz'); ylabel('dB/Hz'); title('Welch PSD');
    if opts.savePlots, print(f2, fullfile(opts.outputDir, 'ECG_Welch_PSD_Comparison.png'), '-dpng'); end
    if ~opts.showPlots, close(f2); end

    f3 = figure('Name', 'ECG STFT', 'Color', 'w');
    [S0, f0, t0] = util.computeSTFT(xN, fs, 180, 36, 512);
    subplot(2,2,1); plot(f0, mean(S0, 2)); title('Noisy Mean STFT (dB)'); xlabel('Hz');
    for k = 1:3
        [Sk, fk, ~] = util.computeSTFT(ys{k}, fs, 180, 36, 512);
        subplot(2,2,k+1); plot(fk, mean(Sk, 2)); title(flts{k}.method); xlabel('Hz');
    end
    if opts.savePlots, print(f3, fullfile(opts.outputDir, 'ECG_STFT_Spectrogram_Comparison.png'), '-dpng'); end
    if ~opts.showPlots, close(f3); end
end
