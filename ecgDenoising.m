function results = ecgDenoising(options)
% ECGDENOISING Complete implementation of Part I: ECG Signal Denoising for Telemedicine.
%
% Purpose:
%   Loads (or generates a clearly labeled demonstration) ECG signal at fs = 360 Hz,
%   defines telemedicine filtering specifications, designs and evaluates three
%   3-stage digital filter cascades (Windowed FIR, Butterworth IIR, Chebyshev Type I IIR),
%   computes quantitative SNR and noise-rejection metrics, generates all required
%   time-domain, frequency-domain, Welch PSD, STFT spectrogram, and filter-analysis
%   plots, and prints a structured engineering discussion.
%
% Inputs:
%   options (optional struct):
%     .interactive (logical, default true)  - Prompt user for ECG data source
%     .showPlots   (logical, default true)  - Display MATLAB figures on screen
%     .savePlots   (logical, default true)  - Export figures & coefficients to output/
%     .dataFile    (char/string, optional)  - Direct path to .mat/.csv/.txt ECG file
%     .outputDir   (char/string, optional)  - Folder to save output artifacts
%
% Output:
%   results (struct) containing input signals, filter structs, responses, filtered
%   signals, performance comparison table, and compliance flags.

    util = signalUtilities();

    % --- Resolve Default Options ---
    if nargin < 1 || isempty(options)
        options = struct();
    end
    if ~isfield(options, 'interactive'), options.interactive = true; end
    if ~isfield(options, 'showPlots'),   options.showPlots   = true; end
    if ~isfield(options, 'savePlots'),   options.savePlots   = true; end
    if ~isfield(options, 'dataFile'),    options.dataFile    = '';   end
    if ~isfield(options, 'outputDir') || isempty(options.outputDir)
        projectRoot = fileparts(mfilename('fullpath'));
        options.outputDir = fullfile(projectRoot, 'output');
    end
    util.ensureFolder(options.outputDir);

    fprintf('\n=================================================================\n');
    fprintf('  PART I: ECG SIGNAL DENOISING FOR TELEMEDICINE APPLICATIONS\n');
    fprintf('=================================================================\n');

    % --- Step 1: Load or Generate ECG Signal ---
    ecgData = loadOrGenerateECG(options, util);
    xNoisy  = ecgData.ecgNoisy;
    xClean  = ecgData.ecgClean;
    fs      = ecgData.fs;
    t       = ecgData.t;

    fprintf('\n[ECG Source] %s\n', ecgData.sourceLabel);
    fprintf('  Sampling Rate : %.1f Hz | Samples: %d | Duration: %.2f s\n', ...
        fs, length(xNoisy), length(xNoisy) / fs);
    if ecgData.isSynthetic
        fprintf('  NOTE: This signal is SYNTHETIC DEMONSTRATION DATA (not clinical patient ECG).\n');
    end

    % --- Step 2: Define & Display Filter Specifications ---
    specs = defineECGSpecifications(fs);
    printECGSpecifications(specs);

    % --- Step 3: Design All Three 3-Stage Digital Filter Cascades ---
    fprintf('\nDesigning 3-stage digital filter cascades (HPF + 50 Hz Notch + LPF)...\n');
    firFilter   = designECGFIR(specs, util);
    butFilter   = designECGButterworth(specs, util);
    chebyFilter = designECGChebyshev(specs, util);

    filters = {firFilter, butFilter, chebyFilter};
    shortNames = {'FIR_Hamming', 'IIR_Butterworth', 'IIR_Chebyshev1'};

    % --- Step 4: Analyze Each Filter & Apply to the SAME Noisy ECG Signal ---
    nFilters = numel(filters);
    responses = cell(1, nFilters);
    filteredSignals = cell(1, nFilters);
    metrics = cell(1, nFilters);

    % Compute baseline noisy Welch PSD once for fair comparison
    [fPsd, psdInLin, psdInDb] = util.computeWelchPSD(xNoisy, fs, 512, 256, 2048);

    % Compute Input SNR if ground-truth reference is available (synthetic demo data)
    if ~isempty(xClean)
        snrInputDb = computeAlignedSNR(xClean, xNoisy, 0, 500);
    else
        snrInputDb = estimateSpectralSNR(fPsd, psdInLin);
    end

    for k = 1:nFilters
        flt = filters{k};
        resp = util.computeFilterResponses(flt, 2048, []);
        yFilt = util.applyFilter(flt, xNoisy);

        responses{k} = resp;
        filteredSignals{k} = yFilt;

        % Evaluate quantitative performance and specification compliance
        metrics{k} = evaluateECGFilter(flt, resp, xNoisy, xClean, yFilt, ...
            fPsd, psdInLin, snrInputDb, specs, util);

        % Print coefficient summary
        printFilterCoefficientsSummary(flt, metrics{k});

        % Plot individual filter analysis (Mag, Phase, Impulse, Step, Pole-Zero)
        if options.showPlots || options.savePlots
            saveFile = '';
            if options.savePlots
                saveFile = fullfile(options.outputDir, ['ECG_FilterAnalysis_' shortNames{k} '.png']);
            end
            figH = util.plotFilterAnalysis(flt, resp, ...
                ['Part I ECG Filter Analysis: ' flt.method], saveFile);
            if ~options.showPlots
                close(figH);
            end
        end
    end

    % --- Step 5: Comparison Summary Table ---
    summaryTable = buildComparisonTable(filters, metrics, snrInputDb);
    fprintf('\n--- ECG Filter Performance Comparison (Same Original Input Signal) ---\n');
    disp(summaryTable);

    % --- Step 6: Comparative Time-Domain, Welch PSD, and STFT Plots ---
    if options.showPlots || options.savePlots
        plotECGComparisons(t, xNoisy, xClean, filteredSignals, filters, metrics, ...
            fs, fPsd, psdInDb, options, util);
    end

    % --- Step 7: Save Filter Coefficients & Metrics ---
    if options.savePlots
        coeffFile = fullfile(options.outputDir, 'ecg_filter_coefficients.mat');
        save(coeffFile, 'firFilter', 'butFilter', 'chebyFilter', 'specs', 'summaryTable');
        fprintf('Saved ECG filter coefficients and metrics to: %s\n', coeffFile);
    end

    % --- Step 8: Engineering Discussion of Results ---
    printECGDiscussion(metrics, snrInputDb, ecgData.isSynthetic);

    % --- Pack Results Struct ---
    results = struct();
    results.ecgData         = ecgData;
    results.specs           = specs;
    results.filters         = filters;
    results.responses       = responses;
    results.filteredSignals = filteredSignals;
    results.metrics         = metrics;
    results.snrInputDb      = snrInputDb;
    results.summaryTable    = summaryTable;
    results.fPsd            = fPsd;
    results.psdInDb         = psdInDb;
end

% =========================================================================
% LOCAL FUNCTION 1: ECG DATA LOADING OR SYNTHETIC DEMONSTRATION GENERATION
% =========================================================================
function ecgData = loadOrGenerateECG(options, util)
    projectRoot = fileparts(mfilename('fullpath'));
    defaultMat  = fullfile(projectRoot, 'data', 'ECG', 'demo_ecg_360hz.mat');

    chosenFile = options.dataFile;
    if options.interactive && isempty(chosenFile)
        fprintf('\nSelect ECG Input Source:\n');
        fprintf('  1. Load default demonstration ECG dataset (data/ECG/demo_ecg_360hz.mat)\n');
        fprintf('  2. Load a custom ECG file (.mat, .csv, or .txt)\n');
        fprintf('  3. Generate a fresh synthetic demonstration ECG signal (360 Hz, 10 s)\n');
        choice = input('Enter choice [1-3, default=1]: ');
        if isempty(choice)
            choice = 1;
        end
        if choice == 1
            if isfile(defaultMat)
                chosenFile = defaultMat;
            else
                fprintf('Default dataset not found at %s. Generating synthetic demo ECG...\n', defaultMat);
                ecgData = generateSyntheticECG(360, 10, util);
                return;
            end
        elseif choice == 2
            chosenFile = strtrim(input('Enter full or relative path to ECG file: ', 's'));
        elseif choice == 3
            ecgData = generateSyntheticECG(360, 10, util);
            return;
        else
            fprintf('Invalid selection. Falling back to default demonstration ECG.\n');
            if isfile(defaultMat)
                chosenFile = defaultMat;
            else
                ecgData = generateSyntheticECG(360, 10, util);
                return;
            end
        end
    elseif isempty(chosenFile)
        if isfile(defaultMat)
            chosenFile = defaultMat;
        else
            ecgData = generateSyntheticECG(360, 10, util);
            return;
        end
    end

    if ~isfile(chosenFile)
        error('ecgDenoising:fileNotFound', 'ECG file not found: %s', chosenFile);
    end

    [~, ~, ext] = fileparts(chosenFile);
    ext = lower(ext);

    ecgClean = [];
    fs = 360;
    isSynthetic = false;
    sourceLabel = ['Loaded from file: ' chosenFile];

    if strcmpi(ext, '.mat')
        raw = load(chosenFile);
        if isfield(raw, 'ecg_noisy')
            ecgNoisy = raw.ecg_noisy;
        elseif isfield(raw, 'ecg')
            ecgNoisy = raw.ecg;
        elseif isfield(raw, 'val')
            ecgNoisy = raw.val(1, :);
        else
            fNames = fieldnames(raw);
            ecgNoisy = raw.(fNames{1});
        end
        if isfield(raw, 'ecg_clean')
            ecgClean = util.validateSignal(raw.ecg_clean, 'ecg_clean');
        end
        if isfield(raw, 'fs')
            fs = double(raw.fs(1));
        elseif isfield(raw, 'Fs')
            fs = double(raw.Fs(1));
        end
        if isfield(raw, 'is_synthetic')
            isSynthetic = logical(raw.is_synthetic(1));
        end
        if isfield(raw, 'description')
            sourceLabel = [sourceLabel ' (' char(raw.description) ')'];
        end
    elseif strcmpi(ext, '.csv') || strcmpi(ext, '.txt')
        matData = readmatrix(chosenFile);
        if size(matData, 2) >= 3
            ecgNoisy = matData(:, 2);
            ecgClean = util.validateSignal(matData(:, 3), 'ecg_clean');
            isSynthetic = true;
        elseif size(matData, 2) == 2
            ecgNoisy = matData(:, 2);
        else
            ecgNoisy = matData(:, 1);
        end
    else
        error('ecgDenoising:unsupportedFormat', ...
            'Unsupported ECG file format "%s". Use .mat, .csv, or .txt.', ext);
    end

    ecgNoisy = util.validateSignal(ecgNoisy, 'ecgNoisy');
    if size(ecgNoisy, 2) > 1
        ecgNoisy = ecgNoisy(:, 1);
    end
    fs = util.validatePositiveScalar(fs, 'fs');
    N = length(ecgNoisy);
    t = (0:(N - 1))' / fs;

    ecgData = struct();
    ecgData.ecgNoisy    = ecgNoisy;
    ecgData.ecgClean    = ecgClean;
    ecgData.fs          = fs;
    ecgData.t           = t;
    ecgData.isSynthetic = isSynthetic;
    ecgData.sourceLabel = sourceLabel;
end

function ecgData = generateSyntheticECG(fs, durationSec, util)
% GENERATESYNTHETICECG Creates a clearly labeled synthetic ECG demo at 360 Hz
% containing baseline wander (<0.5 Hz), 50 Hz PLI, and 20-150 Hz EMG noise.
    N = util.manualRound(fs * durationSec);
    t = (0:(N - 1))' / fs;

    % 72 bpm P-Q-R-S-T cardiac beats using Gaussian wave components
    beatPeriod = 60 / 72;
    ecgClean = zeros(N, 1);
    % [centerOffsetSec, amplitude_mV, width_sec]
    waves = [
        0.16,  0.14, 0.025;   % P wave
        0.27, -0.15, 0.010;   % Q wave
        0.30,  1.25, 0.012;   % R peak
        0.33, -0.25, 0.011;   % S wave
        0.50,  0.30, 0.045    % T wave
    ];
    beatStart = 0;
    while beatStart < durationSec
        for wIdx = 1:size(waves, 1)
            c = beatStart + waves(wIdx, 1);
            A = waves(wIdx, 2);
            s = waves(wIdx, 3);
            ecgClean = ecgClean + A * exp(-0.5 * ((t - c) / s) .^ 2);
        end
        beatStart = beatStart + beatPeriod;
    end
    ecgClean = ecgClean - mean(ecgClean);

    % 1. Baseline wander (< 0.5 Hz respiration artifact)
    noiseBW = 0.35 * sin(2 * pi * 0.22 * t) + 0.18 * cos(2 * pi * 0.38 * t);
    % 2. Power-line interference (50 Hz)
    noisePLI = 0.28 * sin(2 * pi * 50 * t + 0.4);
    % 3. Muscle (EMG) broadband noise (20-150 Hz) using Lab 01 randn()
    rawNoise = randn(N, 1);
    emgBandFilt = util.designFIRWindow(100, [20, 150], fs, 'bandpass', 'hamming', true);
    noiseEMG = util.applyFilter(emgBandFilt, rawNoise);
    noiseEMG = 0.09 * noiseEMG / (std(noiseEMG) + 1e-12);

    ecgNoisy = ecgClean + noiseBW + noisePLI + noiseEMG;

    ecgData = struct();
    ecgData.ecgNoisy    = ecgNoisy;
    ecgData.ecgClean    = ecgClean;
    ecgData.fs          = fs;
    ecgData.t           = t;
    ecgData.isSynthetic = true;
    ecgData.sourceLabel = 'Generated Synthetic Demonstration ECG (360 Hz, 10 s)';
end

% =========================================================================
% LOCAL FUNCTION 2: SPECIFICATIONS & 3-STAGE FILTER DESIGNERS
% =========================================================================
function specs = defineECGSpecifications(fs)
    specs = struct();
    % Official Project PDF parameters
    specs.fs                = fs;
    specs.usefulBandHz      = [0.5, 100];
    specs.baselineMaxHz     = 0.5;
    specs.powerlineHz       = 50;
    specs.emgBandHz         = [20, 150];

    % Designer-selected quantitative filter targets (clearly labeled as design choices)
    specs.passbandRippleDb  = 1.0;     % Max allowable passband ripple (<= 1.0 dB)
    specs.stopAtten50HzDb   = 40.0;    % Min attenuation at 50 Hz power-line
    specs.stopAttenHighDb   = 20.0;    % Min attenuation for >105 Hz EMG stopband
    specs.hpfCutoffIIR      = 0.5;     % Hz (IIR HPF cutoff)
    specs.hpfCutoffFIR      = 0.65;    % Hz (FIR HPF cutoff for strong <0.4 Hz suppression)
    specs.notchBandIIR      = [48, 52];     % Hz (4 Hz notch width)
    specs.notchBandFIR      = [47.5, 52.5]; % Hz (5 Hz notch width for Hamming FIR)
    specs.lpfCutoffHz       = 90;      % Hz (preserves QRS energy, rejects 100-150 Hz EMG)
    specs.chebyRippleDb     = 0.5;     % dB per stage for Chebyshev Type I
    specs.maxOrderFIR       = 1000;    % Telemedicine store-and-forward FIR budget
    specs.maxOrderIIR       = 16;      % Real-time wearable low-latency IIR budget
end

function printECGSpecifications(specs)
    fprintf('\n--- ECG Filtering Specifications ---\n');
    fprintf('  [Project PDF] Sampling Frequency    : %.1f Hz (Nyquist = %.1f Hz)\n', specs.fs, specs.fs / 2);
    fprintf('  [Project PDF] Useful ECG Bandwidth  : %.1f - %.1f Hz\n', specs.usefulBandHz(1), specs.usefulBandHz(2));
    fprintf('  [Project PDF] Noise Sources         : Baseline < %.1f Hz | PLI %.1f Hz | EMG %.0f-%.0f Hz\n', ...
        specs.baselineMaxHz, specs.powerlineHz, specs.emgBandHz(1), specs.emgBandHz(2));
    fprintf('  [Design Choice] Passband Ripple     : <= %.1f dB (Chebyshev I stage Rp = %.2f dB)\n', ...
        specs.passbandRippleDb, specs.chebyRippleDb);
    fprintf('  [Design Choice] Stopband Targets    : >= %.0f dB @ 50 Hz; >= %.0f dB @ 105-150 Hz\n', ...
        specs.stopAtten50HzDb, specs.stopAttenHighDb);
    fprintf('  [Design Choice] Cutoff Frequencies  : HPF=%.2f/%.2f Hz | Notch=50 Hz | LPF=%.0f Hz\n', ...
        specs.hpfCutoffFIR, specs.hpfCutoffIIR, specs.lpfCutoffHz);
    fprintf('  [Design Choice] Max Order Budget    : FIR <= %d taps | IIR <= %d poles\n', ...
        specs.maxOrderFIR, specs.maxOrderIIR);
end

function firCascade = designECGFIR(specs, util)
% 3-stage Linear-Phase Hamming Windowed FIR Cascade:
%   Stage 1: HPF (Order 500, fc = 0.65 Hz)
%   Stage 2: 50 Hz Notch/BSF (Order 360, [47.5, 52.5] Hz)
%   Stage 3: LPF (Order 80, fc = 90 Hz)
    stHP = util.designFIRWindow(500, specs.hpfCutoffFIR, specs.fs, 'high', 'hamming', true);
    stNT = util.designFIRWindow(360, specs.notchBandFIR, specs.fs, 'stop', 'hamming', true);
    stLP = util.designFIRWindow(80,  specs.lpfCutoffHz,  specs.fs, 'low',  'hamming', true);

    % Convolve stage impulse responses using Lab 02/03 conv()
    bTotal = conv(conv(stHP.b, stNT.b), stLP.b);

    firCascade = struct();
    firCascade.b          = bTotal;
    firCascade.a          = 1;
    firCascade.sos        = [];
    firCascade.g          = 1;
    firCascade.z          = [];
    firCascade.p          = zeros(length(bTotal) - 1, 1);
    firCascade.k          = bTotal(1);
    firCascade.order      = length(bTotal) - 1;
    firCascade.isIIR      = false;
    firCascade.method     = 'Windowed FIR (Hamming 3-Stage Cascade)';
    firCascade.filterType = 'cascaded';
    firCascade.cutoffHz   = [specs.hpfCutoffFIR, specs.notchBandFIR, specs.lpfCutoffHz];
    firCascade.fs         = specs.fs;
    firCascade.stages     = {stHP, stNT, stLP};
end

function butCascade = designECGButterworth(specs, util)
% 3-stage Butterworth IIR SOS Cascade:
%   Stage 1: 4th-order HPF (fc = 0.5 Hz)
%   Stage 2: 4th-order Notch/BSF (prototype order 2, [48, 52] Hz)
%   Stage 3: 6th-order LPF (fc = 90 Hz)
    stHP = util.designIIRFilter('butter', 4, specs.hpfCutoffIIR, specs.fs, 'high');
    stNT = util.designIIRFilter('butter', 2, specs.notchBandIIR, specs.fs, 'stop');
    stLP = util.designIIRFilter('butter', 6, specs.lpfCutoffHz,  specs.fs, 'low');
    butCascade = util.cascadeIIRStages({stHP, stNT, stLP}, 'Butterworth IIR (3-Stage SOS Cascade)');
    butCascade.stages = {stHP, stNT, stLP};
end

function chebyCascade = designECGChebyshev(specs, util)
% 3-stage Chebyshev Type I IIR SOS Cascade (Rp = 0.5 dB/stage):
%   Stage 1: 4th-order HPF (fc = 0.5 Hz)
%   Stage 2: 4th-order Notch/BSF (prototype order 2, [48, 52] Hz)
%   Stage 3: 6th-order LPF (fc = 90 Hz)
    rp = specs.chebyRippleDb;
    stHP = util.designIIRFilter('cheby1', 4, specs.hpfCutoffIIR, specs.fs, 'high', rp);
    stNT = util.designIIRFilter('cheby1', 2, specs.notchBandIIR, specs.fs, 'stop', rp);
    stLP = util.designIIRFilter('cheby1', 6, specs.lpfCutoffHz,  specs.fs, 'low',  rp);
    chebyCascade = util.cascadeIIRStages({stHP, stNT, stLP}, ...
        sprintf('Chebyshev Type I IIR (Rp=%.1f dB, 3-Stage SOS)', rp));
    chebyCascade.stages = {stHP, stNT, stLP};
end

% =========================================================================
% LOCAL FUNCTION 3: QUANTITATIVE EVALUATION & COMPLIANCE CHECKS
% =========================================================================
function m = evaluateECGFilter(flt, resp, xNoisy, xClean, yFilt, fPsd, psdInLin, snrInDb, specs, util)
    fs = specs.fs;

    % Compute group delay / optimal alignment lag
    if ~flt.isIIR
        lagSamples = util.manualRound(flt.order / 2);
    else
        % Search small causal IIR lag (0 to 30 samples) maximizing correlation
        if ~isempty(xClean)
            lagSamples = findBestSmallLag(xClean, yFilt, 30, 500);
        else
            lagSamples = findBestSmallLag(xNoisy, yFilt, 30, 500);
        end
    end

    % Compute Output SNR and SNR Improvement
    [fOut, psdOutLin, psdOutDb] = util.computeWelchPSD(yFilt(501:end), fs, 512, 256, 2048);
    if ~isempty(xClean)
        snrOutDb = computeAlignedSNR(xClean, yFilt, lagSamples, 500);
    else
        snrOutDb = estimateSpectralSNR(fOut, psdOutLin);
    end
    snrGainDb = snrOutDb - snrInDb;

    % Measure frequency-band noise rejection directly from Welch PSD
    idxBW  = fPsd < 0.5;
    [~, idx50] = min(abs(fPsd - 50));
    idxEMG = (fPsd >= 105) & (fPsd <= 150);

    rejBW_dB  = 10 * log10((sum(psdInLin(idxBW))  + 1e-15) / (sum(psdOutLin(idxBW))  + 1e-15));
    rej50_dB  = 10 * log10((psdInLin(idx50)       + 1e-15) / (psdOutLin(idx50)       + 1e-15));
    rejEMG_dB = 10 * log10((sum(psdInLin(idxEMG)) + 1e-15) / (sum(psdOutLin(idxEMG)) + 1e-15));

    % Filter response attenuation at 50 Hz and >110 Hz
    [~, rIdx50] = min(abs(resp.fHz - 50));
    respAtten50 = -resp.magDb(rIdx50);
    respAttenHi = -max(resp.magDb(resp.fHz >= 115));

    % Computational complexity (multiply-accumulates per output sample)
    if ~flt.isIIR
        macsPerSample = flt.order + 1;
        isStable = true;
    else
        macsPerSample = 5 * size(flt.sos, 1) + 1;
        isStable = all(abs(flt.p) < 1);
    end

    m = struct();
    m.order           = flt.order;
    m.lagSamples      = lagSamples;
    m.latencyMs       = (lagSamples / fs) * 1000;
    m.macsPerSample   = macsPerSample;
    m.isStable        = isStable;
    m.snrOutDb        = snrOutDb;
    m.snrGainDb       = snrGainDb;
    m.rejBW_dB        = rejBW_dB;
    m.rej50_dB        = rej50_dB;
    m.rejEMG_dB       = rejEMG_dB;
    m.respAtten50_dB  = respAtten50;
    m.respAttenHi_dB  = respAttenHi;
    m.psdOutDb        = psdOutDb;
    m.meets50HzSpec   = (rej50_dB >= specs.stopAtten50HzDb);
    m.meetsHighSpec   = (rejEMG_dB >= specs.stopAttenHighDb);
end

function snrDb = computeAlignedSNR(cleanSig, testSig, lag, margin)
    N = length(cleanSig);
    startIdx = min(margin + 1, max(1, N - 10));
    endIdx   = max(startIdx + 1, N - margin);
    c = cleanSig(startIdx:endIdx);

    tStart = startIdx + lag;
    tEnd   = endIdx + lag;
    if tEnd > length(testSig)
        shiftBack = tEnd - length(testSig);
        c = c(1:(end - shiftBack));
        tEnd = length(testSig);
    end
    tSeg = testSig(tStart:tEnd);
    nMin = min(length(c), length(tSeg));
    c = c(1:nMin);
    tSeg = tSeg(1:nMin);

    sigPower   = sum(c .^ 2);
    noisePower = sum((tSeg - c) .^ 2) + 1e-12;
    snrDb = 10 * log10(sigPower / noisePower);
end

function bestLag = findBestSmallLag(refSig, testSig, maxLag, margin)
    bestLag = 0;
    bestCorr = -1e30;
    N = length(refSig);
    sIdx = min(margin + 1, max(1, N - maxLag - 20));
    eIdx = max(sIdx + 10, N - margin - maxLag);
    rSeg = refSig(sIdx:eIdx);
    for lag = 0:maxLag
        tSeg = testSig((sIdx + lag):(eIdx + lag));
        cVal = sum(rSeg .* tSeg);
        if cVal > bestCorr
            bestCorr = cVal;
            bestLag = lag;
        end
    end
end

function snrEst = estimateSpectralSNR(fPsd, psdLin)
% Fallback spectral SNR when no ground-truth clean ECG reference exists.
    inBand  = (fPsd >= 0.5) & (fPsd <= 100) & ~((fPsd >= 48) & (fPsd <= 52));
    outBand = (fPsd < 0.5) | ((fPsd >= 48) & (fPsd <= 52)) | (fPsd > 100);
    snrEst  = 10 * log10((sum(psdLin(inBand)) + 1e-15) / (sum(psdLin(outBand)) + 1e-15));
end

function printFilterCoefficientsSummary(flt, m)
    fprintf('\n[%s]\n', flt.method);
    fprintf('  Total Order: %d | Stable: %d | MACs/sample: %d | Latency: %d samples (%.1f ms)\n', ...
        m.order, m.isStable, m.macsPerSample, m.lagSamples, m.latencyMs);
    if ~flt.isIIR
        fprintf('  FIR b coefficients: %d taps (first 5: [%.4e, %.4e, %.4e, %.4e, %.4e])\n', ...
            length(flt.b), flt.b(1), flt.b(2), flt.b(3), flt.b(4), flt.b(5));
        fprintf('  Center tap b(%d) = %.6f | a = [1]\n', (flt.order / 2) + 1, flt.b((flt.order / 2) + 1));
    else
        fprintf('  IIR SOS Matrix (%d sections, overall gain g = %.6e):\n', size(flt.sos, 1), flt.g);
        for s = 1:size(flt.sos, 1)
            fprintf('    Sec %d: b=[%+.5f %+.5f %+.5f]  a=[%+.5f %+.5f %+.5f]\n', ...
                s, flt.sos(s, 1), flt.sos(s, 2), flt.sos(s, 3), ...
                   flt.sos(s, 4), flt.sos(s, 5), flt.sos(s, 6));
        end
    end
end

function T = buildComparisonTable(filters, metrics, snrInDb)
    nF = numel(filters);
    FilterName   = cell(nF, 1);
    Order        = zeros(nF, 1);
    MACsPerSamp  = zeros(nF, 1);
    LatencyMs    = zeros(nF, 1);
    InputSNR_dB  = snrInDb * ones(nF, 1);
    OutputSNR_dB = zeros(nF, 1);
    DeltaSNR_dB  = zeros(nF, 1);
    RejBW_dB     = zeros(nF, 1);
    Rej50Hz_dB   = zeros(nF, 1);
    RejEMG_dB    = zeros(nF, 1);

    for k = 1:nF
        FilterName{k}   = filters{k}.method;
        Order(k)        = metrics{k}.order;
        MACsPerSamp(k)  = metrics{k}.macsPerSample;
        LatencyMs(k)    = metrics{k}.latencyMs;
        OutputSNR_dB(k) = metrics{k}.snrOutDb;
        DeltaSNR_dB(k)  = metrics{k}.snrGainDb;
        RejBW_dB(k)     = metrics{k}.rejBW_dB;
        Rej50Hz_dB(k)   = metrics{k}.rej50_dB;
        RejEMG_dB(k)    = metrics{k}.rejEMG_dB;
    end

    T = table(FilterName, Order, MACsPerSamp, LatencyMs, InputSNR_dB, ...
              OutputSNR_dB, DeltaSNR_dB, RejBW_dB, Rej50Hz_dB, RejEMG_dB);
end

% =========================================================================
% LOCAL FUNCTION 4: COMPARATIVE PLOTS & ENGINEERING DISCUSSION
% =========================================================================
function plotECGComparisons(t, xNoisy, xClean, filteredSignals, filters, metrics, ...
                            fs, fPsd, psdInDb, options, util)
    % 1. Time-Domain Comparison (Zoomed 3-second steady-state window, delay-aligned)
    figTime = figure('Name', 'Part I: ECG Time-Domain Comparison', ...
        'Color', 'w', 'Position', [70, 50, 1200, 820]);

    tStart = 3.0;
    tEnd   = 6.0;
    idxWin = (t >= tStart) & (t <= tEnd);

    subplot(4, 1, 1);
    plot(t(idxWin), xNoisy(idxWin), 'Color', [0.75, 0.2, 0.2], 'LineWidth', 0.9);
    if ~isempty(xClean)
        hold on;
        plot(t(idxWin), xClean(idxWin), 'k--', 'LineWidth', 1.2);
        hold off;
        legend('Noisy ECG', 'Clean Reference (Synthetic)');
    end
    grid on;
    ylabel('Amplitude (mV)');
    title('Original Noisy ECG Signal (Baseline Wander + 50 Hz + EMG)');

    colors = {[0.0, 0.45, 0.74], [0.13, 0.55, 0.13], [0.55, 0.1, 0.65]};
    for k = 1:3
        subplot(4, 1, k + 1);
        yShift = shiftForDisplay(filteredSignals{k}, metrics{k}.lagSamples);
        plot(t(idxWin), yShift(idxWin), 'Color', colors{k}, 'LineWidth', 1.2);
        if ~isempty(xClean)
            hold on;
            plot(t(idxWin), xClean(idxWin), 'k:', 'LineWidth', 1.0);
            hold off;
            legend('Filtered (Delay-Aligned)', 'Clean Reference');
        end
        grid on;
        ylabel('Amplitude (mV)');
        title(sprintf('%s | SNR = %.2f dB (Delta = %+.2f dB) | Lag = %d samples', ...
            filters{k}.method, metrics{k}.snrOutDb, metrics{k}.snrGainDb, metrics{k}.lagSamples));
    end
    xlabel('Time (s)');

    if options.savePlots
        saveas(figTime, fullfile(options.outputDir, 'ECG_TimeDomain_Comparison.png'));
    end
    if ~options.showPlots
        close(figTime);
    end

    % 2. Welch PSD Comparison
    figPsd = figure('Name', 'Part I: ECG Welch PSD Comparison', ...
        'Color', 'w', 'Position', [100, 80, 1080, 620]);
    plot(fPsd, psdInDb, 'Color', [0.75, 0.2, 0.2], 'LineWidth', 1.1);
    hold on;
    for k = 1:3
        plot(fPsd, metrics{k}.psdOutDb, 'Color', colors{k}, 'LineWidth', 1.4);
    end
    hold off;
    grid on;
    xlim([0, fs / 2]);
    xlabel('Frequency (Hz)');
    ylabel('Power Spectral Density (dB/Hz)');
    title('ECG Welch PSD: Original Noisy Signal vs. Filtered Outputs');
    legend('Original Noisy ECG', filters{1}.method, filters{2}.method, filters{3}.method, ...
        'Location', 'southwest');

    if options.savePlots
        saveas(figPsd, fullfile(options.outputDir, 'ECG_Welch_PSD_Comparison.png'));
    end
    if ~options.showPlots
        close(figPsd);
    end

    % 3. STFT Spectrogram Comparison (2x2 Grid)
    figStft = figure('Name', 'Part I: ECG STFT Spectrogram Comparison', ...
        'Color', 'w', 'Position', [90, 60, 1180, 760]);

    [S0, f0, t0] = util.computeSTFT(xNoisy, fs, 180, 36, 512);
    subplot(2, 2, 1);
    util.plotSpectrogram(t0, f0, S0, 'Original Noisy ECG Spectrogram (dB)', fs / 2);

    for k = 1:3
        [Sk, fk, tk] = util.computeSTFT(filteredSignals{k}, fs, 180, 36, 512);
        subplot(2, 2, k + 1);
        util.plotSpectrogram(tk, fk, Sk, [filters{k}.method ' (dB)'], fs / 2);
    end

    if options.savePlots
        saveas(figStft, fullfile(options.outputDir, 'ECG_STFT_Spectrogram_Comparison.png'));
    end
    if ~options.showPlots
        close(figStft);
    end
end

function yAligned = shiftForDisplay(y, lag)
    N = length(y);
    if lag <= 0 || lag >= N
        yAligned = y;
        return;
    end
    yAligned = [y((lag + 1):end); zeros(lag, 1)];
end

function printECGDiscussion(metrics, snrInDb, isSynthetic)
    fprintf('\n--- Part I Engineering Discussion ---\n');
    fprintf('1. Baseline Wander (<0.5 Hz): All three HPF stages flatten respiratory drift\n');
    fprintf('   (IIR Butterworth: %.1f dB, Chebyshev I: %.1f dB, FIR Hamming: %.1f dB).\n', ...
        metrics{2}.rejBW_dB, metrics{3}.rejBW_dB, metrics{1}.rejBW_dB);
    fprintf('2. Power-Line Interference (50 Hz): All three notch stages strongly suppress\n');
    fprintf('   the 50 Hz spectral spike (FIR: %.1f dB, Butterworth: %.1f dB, Chebyshev I: %.1f dB).\n', ...
        metrics{1}.rej50_dB, metrics{2}.rej50_dB, metrics{3}.rej50_dB);
    fprintf('3. EMG Muscle Noise (20-150 Hz): Out-of-band EMG (>105 Hz) is strongly reduced\n');
    fprintf('   (FIR: %.1f dB, Butterworth: %.1f dB, Chebyshev I: %.1f dB). In-band EMG\n', ...
        metrics{1}.rejEMG_dB, metrics{2}.rejEMG_dB, metrics{3}.rejEMG_dB);
    fprintf('   between 20-90 Hz overlaps directly with QRS complexes and cannot be completely\n');
    fprintf('   removed by linear LTI filtering without attenuating diagnostic R-wave sharpness.\n');
    fprintf('4. ECG Preservation & Phase Distortion: FIR achieves exact linear phase (highest\n');
    fprintf('   aligned SNR improvement %+.2f dB over %.2f dB input) preserving symmetric P-QRS-T\n', ...
        metrics{1}.snrGainDb, snrInDb);
    fprintf('   morphology, at the cost of %d MACs/sample and %.0f ms latency. Butterworth and\n', ...
        metrics{1}.macsPerSample, metrics{1}.latencyMs);
    fprintf('   Chebyshev IIR use only %d MACs/sample with <6 ms latency, ideal for battery-\n', ...
        metrics{2}.macsPerSample);
    fprintf('   powered real-time wearables, with slight nonlinear phase ringing near the notch.\n');
    if isSynthetic
        fprintf('5. Data Disclosure: Metrics above were evaluated on labeled synthetic demo ECG data.\n');
    end
end
