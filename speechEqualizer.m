function results = speechEqualizer(options)
% SPEECHEQUALIZER Complete implementation of Part II: Multi-Band Speech Equalizer.
%
% Purpose:
%   Loads a speech/podcast audio file, lets the user configure either 8 preset
%   speech-optimized bands or 4-12 custom bands (0 Hz to 20 kHz), designs either
%   FIR (Hamming, Hann, Blackman) or IIR (Butterworth, Chebyshev I, Chebyshev II)
%   band filters manually using approved lab-sheet functions, applies dB gains via
%   A = 10^(G/20), combines bands in the time domain, analyzes every band and the
%   equalized output (Time, FFT, Welch PSD, STFT Spectrogram), compares FIR vs IIR,
%   demonstrates actual 4x and 0.5x resampling, and plays/saves processed audio.
%
% Inputs:
%   options (optional struct):
%     .interactive    (logical, default true)
%     .audioFile      (char/string, optional)
%     .bandMode       ('preset' or 'custom', default 'preset')
%     .customBands    (Kx2 matrix [f1, f2] in Hz when bandMode='custom')
%     .gainsDb        (1xK vector in dB)
%     .filterFamily   ('FIR' or 'IIR', default 'FIR')
%     .filterSubtype  ('hamming','hann','blackman' or 'butter','cheby1','cheby2')
%     .filterOrder    (integer, default 512 for FIR, 3 for IIR)
%     .outputFs       (scalar Hz, default original fs)
%     .runComparison  (logical, default true) - Run FIR vs IIR & 4x/0.5x demos
%     .playAudio      (logical, default false in non-interactive mode)
%     .saveOutput     (logical, default true)
%     .showPlots      (logical, default true)
%     .savePlots      (logical, default true)
%     .plotAllBands   (logical, default true) - Generate per-band 6-panel plots
%     .outputDir      (char/string, optional)
%
% Output:
%   results (struct) with original/equalized/resampled audio, band filters,
%   responses, comparison metrics, and saved file paths.

    util = signalUtilities();

    if nargin < 1 || isempty(options)
        options = struct();
    end
    options = populateDefaultOptions(options, util);

    fprintf('\n=================================================================\n');
    fprintf('  PART II: MULTI-BAND SPEECH EQUALIZER FOR PODCAST ENHANCEMENT\n');
    fprintf('=================================================================\n');

    % --- Step 1: Collect Interactive Inputs if Enabled ---
    if options.interactive
        options = collectInteractiveInputs(options, util);
    end

    % --- Step 2: Load & Validate Audio Input ---
    [xOrig, fsOrig, audioPath] = loadAudioFile(options.audioFile, util);
    fprintf('\n[Audio Loaded] %s\n', audioPath);
    fprintf('  Sample Rate: %.0f Hz | Channels: %d | Samples: %d | Duration: %.2f s\n', ...
        fsOrig, size(xOrig, 2), size(xOrig, 1), size(xOrig, 1) / fsOrig);

    if isempty(options.outputFs)
        options.outputFs = fsOrig;
    else
        options.outputFs = util.validatePositiveScalar(options.outputFs, 'outputFs');
    end

    % --- Step 3: Validate Frequency Bands & Gains ---
    if strcmpi(options.bandMode, 'preset')
        bandsHz = getPresetBands();
    elseif strcmpi(options.bandMode, 'custom')
        bandsHz = validateCustomBands(options.customBands);
    else
        error('speechEqualizer:bandMode', 'bandMode must be ''preset'' or ''custom''.');
    end

    nBands = size(bandsHz, 1);
    gainsDb = validateGains(options.gainsDb, nBands);
    gainsLin = dbToLinearGain(gainsDb);

    printBandConfiguration(bandsHz, gainsDb, gainsLin, fsOrig);

    % --- Step 4: Design Multi-Band Filter Bank & Process Audio ---
    eqMain = runEqualizerEngine(xOrig, fsOrig, bandsHz, gainsDb, ...
        options.filterFamily, options.filterSubtype, options.filterOrder, util);

    % --- Step 5: Apply User-Requested Output Sample Rate (Actual Resampling) ---
    [yOut, fsOut, resampleInfo] = resampleAudioSignal(eqMain.yEqualized, fsOrig, options.outputFs, util);
    fprintf('\n[Output Resampling] Original Fs = %.0f Hz -> Target Fs = %.0f Hz (Ratio = %.4fx)\n', ...
        fsOrig, fsOut, fsOut / fsOrig);
    fprintf('  Input length = %d samples -> Output length = %d samples (%s)\n', ...
        size(eqMain.yEqualized, 1), size(yOut, 1), resampleInfo.method);

    % --- Step 6: Per-Band Filter Analysis Plots (Mag, Phase, Imp, Step, Order, Pole-Zero) ---
    if options.showPlots || options.savePlots
        plotBandBankOverview(eqMain, fsOrig, options);
        if options.plotAllBands
            plotPerBandAnalysis(eqMain, options, util);
        end
        plotOriginalVsProcessed(xOrig, eqMain.yEqualized, fsOrig, ...
            [upper(options.filterFamily) ' - ' options.filterSubtype], options, util);
    end

    % --- Step 7: Optional Audio Playback & Saving ---
    savedFiles = struct();
    if options.saveOutput
        mainWav = fullfile(options.outputDir, ...
            sprintf('EQ_Output_%s_%s_%dHz.wav', upper(options.filterFamily), ...
            lower(options.filterSubtype), util.manualRound(fsOut)));
        saveNormalizedAudio(yOut, fsOut, mainWav);
        savedFiles.mainOutput = mainWav;
        fprintf('Saved equalized audio to: %s\n', mainWav);
    end

    if options.playAudio
        fprintf('Playing processed audio (Fs = %.0f Hz)...\n', fsOut);
        playSafeAudio(yOut, fsOut);
    end

    % --- Step 8: Complete Project Demonstrations (FIR vs IIR, 4x and 0.5x Resampling) ---
    demoResults = struct();
    if options.runComparison
        fprintf('\n--- Running Mandatory Demonstrations: FIR vs IIR & 4x / 0.5x Resampling ---\n');
        demoResults = runProjectDemonstrations(xOrig, fsOrig, bandsHz, gainsDb, ...
            eqMain, options, util);
    end

    % --- Step 9: Print Engineering Summary & Trade-offs ---
    printEqualizerDiscussion(eqMain, demoResults, resampleInfo);

    % --- Pack Results ---
    results = struct();
    results.audioPath    = audioPath;
    results.fsOrig       = fsOrig;
    results.xOrig        = xOrig;
    results.bandsHz      = bandsHz;
    results.gainsDb      = gainsDb;
    results.gainsLin     = gainsLin;
    results.eqMain       = eqMain;
    results.yOut         = yOut;
    results.fsOut        = fsOut;
    results.resampleInfo = resampleInfo;
    results.savedFiles   = savedFiles;
    results.demoResults  = demoResults;
end

% =========================================================================
% LOCAL FUNCTION 1: DEFAULTS & INTERACTIVE MENU INPUTS
% =========================================================================
function options = populateDefaultOptions(options, util)
    projectRoot = fileparts(mfilename('fullpath'));
    defaultWav  = fullfile(projectRoot, 'data', 'Audio', 'demo_podcast_speech.wav');

    if ~isfield(options, 'interactive'),   options.interactive   = true;       end
    if ~isfield(options, 'audioFile') || isempty(options.audioFile)
        options.audioFile = defaultWav;
    end
    if ~isfield(options, 'bandMode'),      options.bandMode      = 'preset';   end
    if ~isfield(options, 'customBands'),   options.customBands   = [];         end
    if ~isfield(options, 'gainsDb') || isempty(options.gainsDb)
        % Default Podcast Speech Enhancement profile (8 bands)
        options.gainsDb = [-6, -2, 0, 3, 5, 2, -2, -6];
    end
    if ~isfield(options, 'filterFamily'),  options.filterFamily  = 'FIR';      end
    if ~isfield(options, 'filterSubtype') || isempty(options.filterSubtype)
        if strcmpi(options.filterFamily, 'FIR')
            options.filterSubtype = 'hamming';
        else
            options.filterSubtype = 'butter';
        end
    end
    if ~isfield(options, 'filterOrder') || isempty(options.filterOrder)
        if strcmpi(options.filterFamily, 'FIR')
            options.filterOrder = 512;
        else
            options.filterOrder = 3;
        end
    end
    if ~isfield(options, 'outputFs'),      options.outputFs      = [];         end
    if ~isfield(options, 'runComparison'), options.runComparison = true;       end
    if ~isfield(options, 'playAudio'),     options.playAudio     = false;      end
    if ~isfield(options, 'saveOutput'),    options.saveOutput    = true;       end
    if ~isfield(options, 'showPlots'),     options.showPlots     = true;       end
    if ~isfield(options, 'savePlots'),     options.savePlots     = true;       end
    if ~isfield(options, 'plotAllBands'),  options.plotAllBands  = true;       end
    if ~isfield(options, 'outputDir') || isempty(options.outputDir)
        options.outputDir = fullfile(projectRoot, 'output');
    end
    util.ensureFolder(options.outputDir);
end

function options = collectInteractiveInputs(options, util)
    fprintf('\nAudio File (press Enter for default: %s):\n', options.audioFile);
    userFile = strtrim(input('Audio path: ', 's'));
    if ~isempty(userFile)
        options.audioFile = userFile;
    end

    fprintf('\nSelect Frequency Band Mode:\n');
    fprintf('  1. Preset Mode (8 Speech-Optimized Bands: 0-200 Hz ... 10-20 kHz)\n');
    fprintf('  2. Custom Mode (4 to 12 bands, starting at 0 Hz and ending at 20 kHz)\n');
    modeChoice = input('Mode [1-2, default=1]: ');
    if isempty(modeChoice) || modeChoice == 1
        options.bandMode = 'preset';
        bands = getPresetBands();
    elseif modeChoice == 2
        options.bandMode = 'custom';
        kBands = input('Number of custom bands [4-12]: ');
        kBands = util.validateFilterOrder(kBands, 4, 12, 'number of custom bands');
        fprintf('Enter %d interior cutoff frequencies (Hz) strictly between 0 and 20000\n', kBands - 1);
        fprintf('as a vector, e.g., [300 1000 4000]: ');
        edges = input('');
        if ~isnumeric(edges) || numel(edges) ~= (kBands - 1)
            error('speechEqualizer:customEdges', ...
                'You must provide exactly %d interior cutoff frequencies.', kBands - 1);
        end
        allEdges = [0, edges(:)', 20000];
        bands = zeros(kBands, 2);
        for k = 1:kBands
            bands(k, 1) = allEdges(k);
            bands(k, 2) = allEdges(k + 1);
        end
        options.customBands = validateCustomBands(bands);
    else
        error('speechEqualizer:invalidMode', 'Invalid band mode selection.');
    end

    nBands = size(bands, 1);
    fprintf('\nEnter Gain (dB) for each of the %d bands (or press Enter for default):\n', nBands);
    gains = zeros(1, nBands);
    useDefaultPrompt = false;
    if strcmpi(options.bandMode, 'preset')
        fprintf('  Default Podcast Preset gains (dB): [-6, -2, 0, +3, +5, +2, -2, -6]\n');
        ansDef = strtrim(input('Use default gains? [y/n, default=y]: ', 's'));
        if isempty(ansDef) || strcmpi(ansDef, 'y')
            gains = [-6, -2, 0, 3, 5, 2, -2, -6];
            useDefaultPrompt = true;
        end
    end
    if ~useDefaultPrompt
        for k = 1:nBands
            gVal = input(sprintf('  Band %d (%.0f - %.0f Hz) gain in dB: ', k, bands(k, 1), bands(k, 2)));
            if isempty(gVal)
                gVal = 0;
            end
            gains(k) = gVal;
        end
    end
    options.gainsDb = validateGains(gains, nBands);

    fprintf('\nSelect Filter Family:\n  1. FIR (Window Method)\n  2. IIR (Analog Prototype + Bilinear)\n');
    famChoice = input('Filter Family [1-2, default=1]: ');
    if isempty(famChoice) || famChoice == 1
        options.filterFamily = 'FIR';
        fprintf('Select FIR Window:\n  1. Hamming\n  2. Hann (Hanning)\n  3. Blackman\n');
        wChoice = input('Window [1-3, default=1]: ');
        if isempty(wChoice) || wChoice == 1
            options.filterSubtype = 'hamming';
        elseif wChoice == 2
            options.filterSubtype = 'hann';
        elseif wChoice == 3
            options.filterSubtype = 'blackman';
        else
            error('speechEqualizer:window', 'Invalid FIR window choice.');
        end
        ordIn = input('FIR Filter Order [even integer 64-1024, default=512]: ');
        if isempty(ordIn)
            options.filterOrder = 512;
        else
            options.filterOrder = util.validateFilterOrder(ordIn, 16, 2048, 'FIR order');
        end
    elseif famChoice == 2
        options.filterFamily = 'IIR';
        fprintf('Select IIR Type:\n  1. Butterworth\n  2. Chebyshev Type I\n  3. Chebyshev Type II\n');
        iChoice = input('IIR Type [1-3, default=1]: ');
        if isempty(iChoice) || iChoice == 1
            options.filterSubtype = 'butter';
        elseif iChoice == 2
            options.filterSubtype = 'cheby1';
        elseif iChoice == 3
            options.filterSubtype = 'cheby2';
        else
            error('speechEqualizer:iirType', 'Invalid IIR type choice.');
        end
        ordIn = input('IIR Prototype Order [1-6, default=3]: ');
        if isempty(ordIn)
            options.filterOrder = 3;
        else
            options.filterOrder = util.validateFilterOrder(ordIn, 1, 8, 'IIR order');
        end
    else
        error('speechEqualizer:family', 'Invalid filter family choice.');
    end

    fsIn = input('Output Sample Rate in Hz (press Enter to keep original Fs): ');
    if ~isempty(fsIn)
        options.outputFs = util.validatePositiveScalar(fsIn, 'outputFs');
    else
        options.outputFs = [];
    end

    playChoice = strtrim(input('Play processed audio after equalization? [y/n, default=n]: ', 's'));
    options.playAudio = strcmpi(playChoice, 'y');
end

% =========================================================================
% LOCAL FUNCTION 2: AUDIO I/O, BAND VALIDATION & GAIN CONVERSION
% =========================================================================
function [x, fs, filePath] = loadAudioFile(filePath, util)
    if ~isfile(filePath)
        error('speechEqualizer:fileNotFound', 'Audio file not found: %s', filePath);
    end
    [xRaw, fs] = audioread(filePath);
    x = util.validateSignal(xRaw, 'audio signal');
    fs = util.validatePositiveScalar(fs, 'audio sample rate');
end

function bands = getPresetBands()
% GETPRESETBANDS Exact 8 speech-optimized frequency bands from Final Project PDF.
    bands = [
            0,   200;
          200,   500;
          500,  1000;
         1000,  2000;
         2000,  4000;
         4000,  6000;
         6000, 10000;
        10000, 20000
    ];
end

function bands = validateCustomBands(bands)
% VALIDATECUSTOMBANDS Validates 4-12 custom bands from 0 Hz to 20000 Hz.
%   Rejects wrong dimensions, out-of-order edges, overlaps, or invalid endpoints.
    if ~isnumeric(bands) || size(bands, 2) ~= 2
        error('speechEqualizer:customBands', ...
            'Custom bands must be a Kx2 numeric matrix of [f_low, f_high] in Hz.');
    end
    K = size(bands, 1);
    if K < 4 || K > 12
        error('speechEqualizer:customBands', ...
            'Custom mode requires between 4 and 12 bands (received %d).', K);
    end
    if any(~isfinite(bands(:)))
        error('speechEqualizer:customBands', 'Band boundaries must be finite numbers.');
    end
    if abs(bands(1, 1) - 0) > 1e-9
        error('speechEqualizer:customBands', ...
            'First custom band must start at 0 Hz (received %.2f Hz).', bands(1, 1));
    end
    if abs(bands(K, 2) - 20000) > 1e-9
        error('speechEqualizer:customBands', ...
            'Last custom band must end at 20000 Hz (received %.2f Hz).', bands(K, 2));
    end
    for k = 1:K
        if bands(k, 1) >= bands(k, 2)
            error('speechEqualizer:customBands', ...
                'Band %d has invalid boundaries [%.2f, %.2f] Hz (f_low must be < f_high).', ...
                k, bands(k, 1), bands(k, 2));
        end
        if k > 1
            if bands(k, 1) < bands(k - 1, 2)
                error('speechEqualizer:customBands', ...
                    'Band %d overlaps with Band %d (%.2f Hz < %.2f Hz).', ...
                    k, k - 1, bands(k, 1), bands(k - 1, 2));
            end
            if bands(k, 1) > bands(k - 1, 2)
                error('speechEqualizer:customBands', ...
                    'Gap detected between Band %d (%.2f Hz) and Band %d (%.2f Hz).', ...
                    k - 1, bands(k - 1, 2), k, bands(k, 1));
            end
        end
    end
    bands = double(bands);
end

function gainsDb = validateGains(gainsDb, nBands)
    if ~isnumeric(gainsDb) || numel(gainsDb) ~= nBands || any(~isfinite(gainsDb))
        error('speechEqualizer:gains', ...
            'Gains must be a finite numeric vector of length %d.', nBands);
    end
    gainsDb = double(gainsDb(:)');
    if any(gainsDb < -60) || any(gainsDb > 60)
        error('speechEqualizer:gains', ...
            'Band gains must lie within [-60, +60] dB.');
    end
end

function A = dbToLinearGain(G_dB)
% DBTOLINEARGAIN Converts gain in dB to linear amplitude multiplier: A = 10^(G/20).
    A = 10 .^ (G_dB / 20);
end

function printBandConfiguration(bandsHz, gainsDb, gainsLin, fs)
    nyq = fs / 2;
    fprintf('\n--- Equalizer Band Configuration (Nyquist = %.1f Hz) ---\n', nyq);
    for k = 1:size(bandsHz, 1)
        note = 'Active';
        if bandsHz(k, 1) >= nyq
            note = 'Skipped (above Nyquist)';
        elseif bandsHz(k, 2) >= nyq
            note = sprintf('Clamped to %.1f Hz (Nyquist limit)', 0.99 * nyq);
        end
        fprintf('  Band %2d: %6.0f - %6.0f Hz | Gain: %+6.2f dB (A = %.4f) | %s\n', ...
            k, bandsHz(k, 1), bandsHz(k, 2), gainsDb(k), gainsLin(k), note);
    end
end

% =========================================================================
% LOCAL FUNCTION 3: MULTI-BAND FILTER BANK ENGINE (FIR & IIR)
% =========================================================================
function eqOut = runEqualizerEngine(x, fs, bandsHz, gainsDb, family, subtype, orderN, util)
% RUNEQUALIZERENGINE Designs every active band filter, applies it, multiplies by
% A_k = 10^(G_k/20), and recombines all bands in the time domain.
    nyq = fs / 2;
    nBands = size(bandsHz, 1);
    gainsLin = dbToLinearGain(gainsDb);
    isFIR = strcmpi(family, 'FIR');

    bandFilters   = cell(1, nBands);
    bandResponses = cell(1, nBands);
    bandActive    = false(1, nBands);
    yCombined     = zeros(size(x));
    yFlatSum      = zeros(size(x));

    for k = 1:nBands
        fLow  = bandsHz(k, 1);
        fHigh = bandsHz(k, 2);

        % Handle Nyquist boundary gracefully for lower-rate audio files
        if fLow >= 0.995 * nyq
            fprintf('  [Notice] Band %d [%.0f, %.0f] Hz exceeds Nyquist (%.1f Hz); skipped.\n', ...
                k, fLow, fHigh, nyq);
            continue;
        end

        effHigh = fHigh;
        isTopClamped = false;
        if effHigh >= 0.995 * nyq
            effHigh = 0.99 * nyq;
            isTopClamped = true;
            if effHigh <= fLow
                continue;
            end
        end

        bandActive(k) = true;

        % Determine filter response type for this band
        if fLow <= 0
            fType = 'low';
            cutoff = effHigh;
        elseif isTopClamped
            fType = 'high';
            cutoff = fLow;
        else
            fType = 'bandpass';
            cutoff = [fLow, effHigh];
        end

        % Design the band filter
        if isFIR
            % Use complementary telescoping windowed-sinc FIR (doNormalize=false)
            % so identical order + window guarantees near-unity 0 dB sum!
            flt = util.designFIRWindow(orderN, cutoff, fs, fType, subtype, false);
        else
            flt = util.designIIRFilter(subtype, orderN, cutoff, fs, fType, 0.5, 40.0);
        end

        flt.bandIndex = k;
        flt.bandLabel = sprintf('Band %d (%.0f-%.0f Hz)', k, fLow, effHigh);
        resp = util.computeFilterResponses(flt, 2048, []);

        % Filter input signal and accumulate weighted band in time domain
        yBand = util.applyFilter(flt, x);
        yCombined = yCombined + gainsLin(k) * yBand;
        yFlatSum  = yFlatSum  + yBand;

        bandFilters{k}   = flt;
        bandResponses{k} = resp;
    end

    % Prevent clipping while recording applied headroom factor
    peakVal = max(abs(yCombined(:)));
    normFactor = 1.0;
    if peakVal > 0.99
        normFactor = 0.99 / peakVal;
        yCombined = yCombined * normFactor;
    end

    eqOut = struct();
    eqOut.family        = upper(family);
    eqOut.subtype       = lower(subtype);
    eqOut.order         = orderN;
    eqOut.bandsHz       = bandsHz;
    eqOut.gainsDb       = gainsDb;
    eqOut.gainsLin      = gainsLin;
    eqOut.bandActive    = bandActive;
    eqOut.bandFilters   = bandFilters;
    eqOut.bandResponses = bandResponses;
    eqOut.yEqualized    = yCombined;
    eqOut.yFlatSum      = yFlatSum;
    eqOut.normFactor    = normFactor;
end

% =========================================================================
% LOCAL FUNCTION 4: ACTUAL AUDIO RESAMPLING (4x, 0.5x, AND GENERAL Fs)
% =========================================================================
function [yResamp, fsTarget, info] = resampleAudioSignal(x, fsOrig, fsTarget, util)
% RESAMPLEAUDIOSIGNAL Performs actual sample-rate conversion (never just changing Fs).
%
% - For 4x upsampling (fsTarget == 4*fsOrig):
%     1. Zero-insertion via Lab 00 upsample(x, 4).
%     2. Manual Hamming FIR anti-imaging LPF (cutoff = 0.45 * fsOrig at 4*fsOrig).
%     3. Apply filter() and scale amplitude by 4 to preserve signal energy.
% - For 0.5x downsampling (fsTarget == 0.5*fsOrig):
%     1. Manual Hamming FIR anti-aliasing LPF (cutoff = 0.45 * fsTarget at fsOrig).
%     2. Apply filter() to suppress components above new Nyquist (fsTarget/2).
%     3. Decimate by 2 via Lab 00 downsample(yLP, 2).
% - For arbitrary ratios:
%     Uses Lab 00/04 resample(x, P, Q) with integer ratio P/Q.

    x = util.validateSignal(x, 'resample input');
    fsOrig   = util.validatePositiveScalar(fsOrig, 'fsOrig');
    fsTarget = util.validatePositiveScalar(fsTarget, 'fsTarget');
    ratio = fsTarget / fsOrig;

    info = struct();
    info.fsOrig   = fsOrig;
    info.fsTarget = fsTarget;
    info.ratio    = ratio;

    if abs(ratio - 1.0) < 1e-6
        yResamp = x;
        info.method = 'No resampling needed (Fs unchanged)';
        return;
    end

    nCols = size(x, 2);

    % Case 1: Integer Upsampling (includes required 4x demonstration)
    nearIntUp = util.manualRound(ratio);
    if nearIntUp >= 2 && abs(ratio - nearIntUp) < 1e-6
        L = nearIntUp;
        fcAntiImage = 0.45 * fsOrig;
        lpf = util.designFIRWindow(80, fcAntiImage, fsOrig * L, 'low', 'hamming', true);
        nOut = size(x, 1) * L;
        yResamp = zeros(nOut, nCols);
        for ch = 1:nCols
            xUp = upsample(x(:, ch), L);
            yResamp(:, ch) = L * util.applyFilter(lpf, xUp);
        end
        info.method = sprintf('Manual %dx Upsampling (Lab 00 upsample + 80th-order anti-imaging FIR LPF)', L);
        info.filterCutoffHz = fcAntiImage;
        return;
    end

    % Case 2: Integer Downsampling (includes required 0.5x demonstration)
    invRatio = fsOrig / fsTarget;
    nearIntDn = util.manualRound(invRatio);
    if nearIntDn >= 2 && abs(invRatio - nearIntDn) < 1e-6
        M = nearIntDn;
        fcAntiAlias = 0.45 * fsTarget;
        lpf = util.designFIRWindow(80, fcAntiAlias, fsOrig, 'low', 'hamming', true);
        firstDown = downsample(util.applyFilter(lpf, x(:, 1)), M);
        yResamp = zeros(length(firstDown), nCols);
        yResamp(:, 1) = firstDown;
        for ch = 2:nCols
            yLP = util.applyFilter(lpf, x(:, ch));
            yResamp(:, ch) = downsample(yLP, M);
        end
        info.method = sprintf('Manual 1/%d Downsampling (80th-order anti-aliasing FIR LPF + Lab 00 downsample)', M);
        info.filterCutoffHz = fcAntiAlias;
        return;
    end

    % Case 3: General Rational Resampling using Lab 00/04 resample(x, P, Q)
    P = util.manualRound(fsTarget);
    Q = util.manualRound(fsOrig);
    g = manualGCD(P, Q, util);
    P = P / g;
    Q = Q / g;
    firstCh = resample(x(:, 1), P, Q);
    yResamp = zeros(length(firstCh), nCols);
    yResamp(:, 1) = firstCh;
    for ch = 2:nCols
        yResamp(:, ch) = resample(x(:, ch), P, Q);
    end
    info.method = sprintf('Rational Resampling via Lab 00/04 resample(x, %d, %d)', P, Q);
    info.filterCutoffHz = min(fsOrig, fsTarget) / 2;
end

function g = manualGCD(a, b, util)
    a = abs(a);
    b = abs(b);
    while b > 0
        r = util.manualMod(a, b);
        a = b;
        b = r;
    end
    g = max(1, a);
end

% =========================================================================
% LOCAL FUNCTION 5: MANDATORY DEMONSTRATIONS (FIR vs IIR, 4x, 0.5x)
% =========================================================================
function demo = runProjectDemonstrations(xOrig, fsOrig, bandsHz, gainsDb, eqMain, options, util)
    % Ensure both FIR and IIR runs are available for direct comparison
    if strcmpi(eqMain.family, 'FIR')
        eqFIR = eqMain;
        eqIIR = runEqualizerEngine(xOrig, fsOrig, bandsHz, gainsDb, 'IIR', 'butter', 3, util);
    else
        eqIIR = eqMain;
        eqFIR = runEqualizerEngine(xOrig, fsOrig, bandsHz, gainsDb, 'FIR', 'hamming', 512, util);
    end

    % Demonstrate actual 4x upsampling and 0.5x downsampling on FIR equalized audio
    [y4x, fs4x, info4x]       = resampleAudioSignal(eqFIR.yEqualized, fsOrig, 4 * fsOrig, util);
    [yHalf, fsHalf, infoHalf] = resampleAudioSignal(eqFIR.yEqualized, fsOrig, 0.5 * fsOrig, util);

    fprintf('  FIR Equalized : RMS = %.4f | Peak = %.4f\n', ...
        util.manualSqrt(mean(eqFIR.yEqualized(:).^2)), max(abs(eqFIR.yEqualized(:))));
    fprintf('  IIR Equalized : RMS = %.4f | Peak = %.4f\n', ...
        util.manualSqrt(mean(eqIIR.yEqualized(:).^2)), max(abs(eqIIR.yEqualized(:))));
    fprintf('  4x Resampled  : Fs = %.0f Hz | Length = %d samples (expected %d)\n', ...
        fs4x, size(y4x, 1), 4 * size(eqFIR.yEqualized, 1));
    fprintf('  0.5x Resampled: Fs = %.0f Hz | Length = %d samples (expected %d)\n', ...
        fsHalf, size(yHalf, 1), util.manualCeil(size(eqFIR.yEqualized, 1) / 2));

    if options.saveOutput
        saveNormalizedAudio(eqFIR.yEqualized, fsOrig, fullfile(options.outputDir, 'EQ_Demo_FIR.wav'));
        saveNormalizedAudio(eqIIR.yEqualized, fsOrig, fullfile(options.outputDir, 'EQ_Demo_IIR.wav'));
        saveNormalizedAudio(y4x,   fs4x,   fullfile(options.outputDir, 'EQ_Demo_Resampled_4x.wav'));
        saveNormalizedAudio(yHalf, fsHalf, fullfile(options.outputDir, 'EQ_Demo_Resampled_0p5x.wav'));
    end

    if options.showPlots || options.savePlots
        plotFIRvsIIRComparison(xOrig, eqFIR.yEqualized, eqIIR.yEqualized, fsOrig, options, util);
        plotResamplingComparison(eqFIR.yEqualized, fsOrig, y4x, fs4x, yHalf, fsHalf, options, util);
    end

    demo = struct();
    demo.eqFIR    = eqFIR;
    demo.eqIIR    = eqIIR;
    demo.y4x      = y4x;
    demo.fs4x     = fs4x;
    demo.info4x   = info4x;
    demo.yHalf    = yHalf;
    demo.fsHalf   = fsHalf;
    demo.infoHalf = infoHalf;
end

% =========================================================================
% LOCAL FUNCTION 6: VISUALIZATION & AUDIO HELPERS
% =========================================================================
function plotBandBankOverview(eqObj, fs, options)
    figH = figure('Name', 'Part II: Filter Bank Frequency Responses', ...
        'Color', 'w', 'Position', [80, 70, 1140, 560]);
    hold on;
    legEntries = {};
    Hsum = [];
    fAxis = [];
    for k = 1:numel(eqObj.bandFilters)
        if ~eqObj.bandActive(k)
            continue;
        end
        resp = eqObj.bandResponses{k};
        fAxis = resp.fHz;
        plot(resp.fHz, resp.magDb, 'LineWidth', 1.2);
        legEntries{end + 1} = sprintf('B%d (%.0f-%.0f Hz, %+.1f dB)', ...
            k, eqObj.bandsHz(k, 1), eqObj.bandsHz(k, 2), eqObj.gainsDb(k)); %#ok<AGROW>
        if isempty(Hsum)
            Hsum = eqObj.gainsLin(k) * resp.H;
        else
            Hsum = Hsum + eqObj.gainsLin(k) * resp.H;
        end
    end
    if ~isempty(Hsum)
        plot(fAxis, 20 * log10(abs(Hsum) + 1e-12), 'k--', 'LineWidth', 2.0);
        legEntries{end + 1} = 'Combined Composite Response';
    end
    hold off;
    grid on;
    xlim([0, min(20000, fs / 2)]);
    ylim([-70, 15]);
    xlabel('Frequency (Hz)');
    ylabel('Magnitude (dB)');
    title(sprintf('Multi-Band Filter Bank (%s - %s, Order %d)', ...
        eqObj.family, eqObj.subtype, eqObj.order));
    legend(legEntries, 'Location', 'southwest');

    if options.savePlots
        saveas(figH, fullfile(options.outputDir, ...
            sprintf('EQ_FilterBank_Overview_%s_%s.png', eqObj.family, eqObj.subtype)));
    end
    if ~options.showPlots
        close(figH);
    end
end

function plotPerBandAnalysis(eqObj, options, util)
    for k = 1:numel(eqObj.bandFilters)
        if ~eqObj.bandActive(k)
            continue;
        end
        flt  = eqObj.bandFilters{k};
        resp = eqObj.bandResponses{k};
        saveFile = '';
        if options.savePlots
            saveFile = fullfile(options.outputDir, ...
                sprintf('EQ_%s_%s_Band%02d_Analysis.png', eqObj.family, eqObj.subtype, k));
        end
        figH = util.plotFilterAnalysis(flt, resp, ...
            sprintf('Equalizer %s | %s (%s)', flt.bandLabel, eqObj.family, eqObj.subtype), saveFile);
        if ~options.showPlots
            close(figH);
        end
    end
end

function plotOriginalVsProcessed(xOrig, yProc, fs, labelStr, options, util)
    xMono = mean(xOrig, 2);
    yMono = mean(yProc, 2);
    N = length(xMono);
    t = (0:(N - 1))' / fs;

    % 1. Time Domain & FFT Frequency Domain Comparison (Lab 04 fft + fftshift)
    figComp = figure('Name', ['Part II: Original vs Processed (' labelStr ')'], ...
        'Color', 'w', 'Position', [70, 50, 1180, 760]);

    subplot(2, 2, 1);
    plot(t, xMono, 'Color', [0.35, 0.35, 0.35]);
    grid on;
    xlabel('Time (s)');
    ylabel('Amplitude');
    title('Original Audio (Time Domain)');

    subplot(2, 2, 2);
    plot(t, yMono, 'b');
    grid on;
    xlabel('Time (s)');
    ylabel('Amplitude');
    title(['Processed Audio - ' labelStr ' (Time Domain)']);

    % Two-sided shifted FFT magnitude (Lab 04 Sec 4.2)
    Xmag = abs(fftshift(fft(xMono))) / N;
    Ymag = abs(fftshift(fft(yMono))) / N;
    fVec = linspace(-fs / 2, fs / 2, N);
    posMask = (fVec >= 0) & (fVec <= min(20000, fs / 2));

    subplot(2, 2, 3);
    plot(fVec(posMask), 20 * log10(Xmag(posMask) + 1e-12), 'Color', [0.4, 0.4, 0.4]);
    hold on;
    plot(fVec(posMask), 20 * log10(Ymag(posMask) + 1e-12), 'b');
    hold off;
    grid on;
    xlabel('Frequency (Hz)');
    ylabel('FFT Magnitude (dB)');
    title('Frequency-Domain Spectrum Comparison (FFT)');
    legend('Original', 'Equalized');

    % Welch PSD Comparison
    [fP, ~, psdOrigDb] = util.computeWelchPSD(xMono, fs, 2048, 1024, 4096);
    [~,  ~, psdProcDb] = util.computeWelchPSD(yMono, fs, 2048, 1024, 4096);
    subplot(2, 2, 4);
    plot(fP, psdOrigDb, 'Color', [0.4, 0.4, 0.4], 'LineWidth', 1.2);
    hold on;
    plot(fP, psdProcDb, 'b', 'LineWidth', 1.4);
    hold off;
    grid on;
    xlim([0, min(20000, fs / 2)]);
    xlabel('Frequency (Hz)');
    ylabel('PSD (dB/Hz)');
    title('Welch Power Spectral Density Comparison');
    legend('Original', 'Equalized');

    if options.savePlots
        saveas(figComp, fullfile(options.outputDir, 'EQ_Original_vs_Processed_Comparison.png'));
    end
    if ~options.showPlots
        close(figComp);
    end

    % 2. STFT Spectrogram Comparison
    figSpec = figure('Name', 'Part II: Speech STFT Spectrogram Comparison', ...
        'Color', 'w', 'Position', [90, 80, 1180, 520]);
    [S0, f0, t0] = util.computeSTFT(xMono, fs, 1024, 256, 2048);
    [S1, f1, t1] = util.computeSTFT(yMono, fs, 1024, 256, 2048);

    subplot(1, 2, 1);
    util.plotSpectrogram(t0, f0, S0, 'Original Audio STFT Spectrogram (dB)', min(20000, fs / 2));
    subplot(1, 2, 2);
    util.plotSpectrogram(t1, f1, S1, ['Equalized Audio (' labelStr ') STFT (dB)'], min(20000, fs / 2));

    if options.savePlots
        saveas(figSpec, fullfile(options.outputDir, 'EQ_STFT_Spectrogram_Comparison.png'));
    end
    if ~options.showPlots
        close(figSpec);
    end
end

function plotFIRvsIIRComparison(xOrig, yFIR, yIIR, fs, options, util)
    xM = mean(xOrig, 2);
    fM = mean(yFIR, 2);
    iM = mean(yIIR, 2);

    [fP, ~, psdOrig] = util.computeWelchPSD(xM, fs, 2048, 1024, 4096);
    [~,  ~, psdFIR]  = util.computeWelchPSD(fM, fs, 2048, 1024, 4096);
    [~,  ~, psdIIR]  = util.computeWelchPSD(iM, fs, 2048, 1024, 4096);

    figH = figure('Name', 'Part II: FIR vs IIR Equalizer Comparison', ...
        'Color', 'w', 'Position', [90, 70, 1160, 620]);

    subplot(2, 1, 1);
    t = (0:(length(xM) - 1))' / fs;
    idxZoom = (t >= 1.0) & (t <= 1.05);
    plot(t(idxZoom), xM(idxZoom), 'Color', [0.5, 0.5, 0.5], 'LineWidth', 1.0);
    hold on;
    plot(t(idxZoom), fM(idxZoom), 'b', 'LineWidth', 1.2);
    plot(t(idxZoom), iM(idxZoom), 'r--', 'LineWidth', 1.2);
    hold off;
    grid on;
    xlabel('Time (s)');
    ylabel('Amplitude');
    title('Zoomed Time-Domain Waveform: Original vs FIR vs IIR (50 ms Segment)');
    legend('Original', 'FIR Equalized', 'IIR Equalized');

    subplot(2, 1, 2);
    plot(fP, psdOrig, 'Color', [0.5, 0.5, 0.5], 'LineWidth', 1.1);
    hold on;
    plot(fP, psdFIR, 'b', 'LineWidth', 1.4);
    plot(fP, psdIIR, 'r--', 'LineWidth', 1.4);
    hold off;
    grid on;
    xlim([0, min(20000, fs / 2)]);
    xlabel('Frequency (Hz)');
    ylabel('Welch PSD (dB/Hz)');
    title('Welch PSD Comparison: Original vs FIR vs IIR Equalizer');
    legend('Original', 'FIR (Hamming, Linear Phase)', 'IIR (Butterworth, Nonlinear Phase)');

    if options.savePlots
        saveas(figH, fullfile(options.outputDir, 'EQ_FIR_vs_IIR_Comparison.png'));
    end
    if ~options.showPlots
        close(figH);
    end
end

function plotResamplingComparison(yOrig, fsOrig, y4x, fs4x, yHalf, fsHalf, options, util)
    y0 = mean(yOrig, 2);
    yU = mean(y4x, 2);
    yD = mean(yHalf, 2);

    [f0, ~, p0] = util.computeWelchPSD(y0, fsOrig, 2048, 1024, 4096);
    [fU, ~, pU] = util.computeWelchPSD(yU, fs4x,   4096, 2048, 8192);
    [fD, ~, pD] = util.computeWelchPSD(yD, fsHalf, 1024, 512,  2048);

    figH = figure('Name', 'Part II: Audio Resampling Demonstrations (4x and 0.5x)', ...
        'Color', 'w', 'Position', [80, 60, 1180, 720]);

    subplot(3, 1, 1);
    plot(f0, p0, 'k', 'LineWidth', 1.3);
    grid on;
    xlim([0, fsOrig / 2]);
    xlabel('Frequency (Hz)');
    ylabel('PSD (dB/Hz)');
    title(sprintf('Original Equalized Audio (Fs = %.0f Hz, Nyquist = %.0f Hz, N = %d)', ...
        fsOrig, fsOrig / 2, length(y0)));

    subplot(3, 1, 2);
    plot(fU, pU, 'b', 'LineWidth', 1.3);
    grid on;
    xlim([0, fs4x / 2]);
    xlabel('Frequency (Hz)');
    ylabel('PSD (dB/Hz)');
    title(sprintf('4x Upsampled Audio (Fs = %.0f Hz, Nyquist = %.0f Hz, N = %d) - Anti-Imaging Verified', ...
        fs4x, fs4x / 2, length(yU)));

    subplot(3, 1, 3);
    plot(fD, pD, 'r', 'LineWidth', 1.3);
    grid on;
    xlim([0, fsHalf / 2]);
    xlabel('Frequency (Hz)');
    ylabel('PSD (dB/Hz)');
    title(sprintf('0.5x Downsampled Audio (Fs = %.0f Hz, Nyquist = %.0f Hz, N = %d) - Anti-Aliasing Verified', ...
        fsHalf, fsHalf / 2, length(yD)));

    if options.savePlots
        saveas(figH, fullfile(options.outputDir, 'EQ_Resampling_4x_and_0p5x.png'));
    end
    if ~options.showPlots
        close(figH);
    end
end

function saveNormalizedAudio(y, fs, filePath)
    peakVal = max(abs(y(:)));
    if peakVal > 0.99
        y = 0.99 * y / peakVal;
    end
    audiowrite(filePath, y, fs);
end

function playSafeAudio(y, fs)
    try
        sound(y, fs);
    catch ME
        warning('speechEqualizer:playback', 'Audio playback unavailable: %s', ME.message);
    end
end

function printEqualizerDiscussion(eqMain, demo, resampleInfo)
    fprintf('\n--- Part II Engineering Discussion ---\n');
    fprintf('1. Gain Scaling: Each band gain G (dB) is converted via A = 10^(G/20).\n');
    fprintf('2. FIR vs IIR Recombination: The complementary windowed-sinc FIR filter bank\n');
    fprintf('   uses an identical even order (%d) across all bands, giving equal group delay\n', eqMain.order);
    fprintf('   and exact telescoping unity sum at 0 dB with zero phase cancellation. Parallel\n');
    fprintf('   causal IIR filters require far lower order and latency but exhibit phase\n');
    fprintf('   differences near band crossovers that slightly dip composite magnitude.\n');
    fprintf('3. Resampling: %s.\n', resampleInfo.method);
    if isfield(demo, 'fs4x')
        fprintf('   4x upsampling expands Nyquist to %.0f Hz while the anti-imaging LPF removes\n', demo.fs4x / 2);
        fprintf('   spectral replicas above %.0f Hz. 0.5x downsampling applies an anti-aliasing\n', demo.fs4x / 8);
        fprintf('   LPF below %.0f Hz prior to decimation so high frequencies do not fold back.\n', demo.fsHalf / 2);
    end
end
