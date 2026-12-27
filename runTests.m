
function report = runTests()
% RUNTESTS Automated verification and integration test suite for DSP Final Project.
%
% Tests:
%   1. Project structure
%   2. Manual math and window functions
%   3. FIR and IIR filter designers
%   4. Part I: ECG denoising
%   5. Part II: Speech equalizer preset bands
%   6. Part II: Long Sirens audio
%   7. Part II: Custom bands and invalid inputs
%   8. Part II: Resampling and aliasing
%   9. Integration and required assets
%
% Usage:
%   report = runTests();

    util = signalUtilities();

    projectRoot = fileparts(mfilename('fullpath'));
    testOutDir = fullfile(projectRoot, 'output', 'test_artifacts');
    util.ensureFolder(testOutDir);

    fprintf('\n=================================================================\n');
    fprintf('            DSP FINAL PROJECT - AUTOMATED TEST SUITE\n');
    fprintf('=================================================================\n');

    tests = {
        'Project Structure & 5-File Integrity',       @() testProjectStructure(projectRoot);
        'Manual Math & Window Functions',             @() testManualMathAndWindows(util);
        'Manual FIR & IIR Stability and Responses',   @() testFilterDesigners(util);
        'Part I: ECG Denoising End-to-End',           @() testECGDenoising(testOutDir);
        'Part II: Equalizer Preset, Gains & FIR/IIR', @() testEqualizerPresetAndFilters(testOutDir);
        'Part II: Long Sirens Audio Test',            @() testLongAudio(testOutDir, projectRoot);
        'Part II: Custom Bands & Invalid Edge Cases', @() testCustomBandsAndEdgeCases(testOutDir);
        'Part II: 4x & 0.5x Resampling / Aliasing',   @() testResamplingAndAliasing(testOutDir, util);
        'Integration: main.m & Required Assets',      @() testIntegrationAssets(projectRoot);
    };

    nTests = size(tests, 1);
    passedCount = 0;
    resultsCell = cell(nTests, 3);

    for k = 1:nTests
        tName = tests{k, 1};
        tFunc = tests{k, 2};

        try
            detail = tFunc();

            passedCount = passedCount + 1;
            resultsCell{k, 1} = tName;
            resultsCell{k, 2} = 'PASS';
            resultsCell{k, 3} = detail;

            fprintf('  [PASS] %s\n         -> %s\n', tName, detail);

        catch ME
            resultsCell{k, 1} = tName;
            resultsCell{k, 2} = 'FAIL';
            resultsCell{k, 3} = ME.message;

            fprintf('  [FAIL] %s\n         -> %s\n', tName, ME.message);
        end
    end

    fprintf('-----------------------------------------------------------------\n');
    fprintf('Test Summary: %d / %d passed (%d failed).\n', ...
        passedCount, nTests, nTests - passedCount);
    fprintf('=================================================================\n');

    report = struct();
    report.total = nTests;
    report.passed = passedCount;
    report.failed = nTests - passedCount;
    report.details = resultsCell;
end

% =========================================================================
% LOCAL TEST FUNCTIONS
% =========================================================================

function msg = testProjectStructure(projectRoot)

    requiredM = {'main.m', 'ecgDenoising.m', 'speechEqualizer.m', ...
                 'signalUtilities.m', 'runTests.m'};

    for k = 1:numel(requiredM)
        assertCond(isfile(fullfile(projectRoot, requiredM{k})), ...
            sprintf('Missing required MATLAB file: %s', requiredM{k}));
    end

    mFiles = dir(fullfile(projectRoot, '*.m'));

    assertCond(numel(mFiles) == 5, ...
        sprintf('Expected exactly 5 .m files in project root, found %d.', numel(mFiles)));

    reqDirs = {fullfile('data', 'ECG'), fullfile('data', 'Audio'), 'output', 'report'};

    for k = 1:numel(reqDirs)
        assertCond(isfolder(fullfile(projectRoot, reqDirs{k})), ...
            sprintf('Missing required directory: %s', reqDirs{k}));
    end

    msg = 'Exactly 5 main .m files and all required folders verified.';
end

% =========================================================================

function msg = testManualMathAndWindows(util)

    assertCond(util.manualFloor(3.9) == 3 && util.manualFloor(-3.1) == -4, ...
        'manualFloor error');

    assertCond(util.manualCeil(3.1) == 4 && util.manualCeil(-3.9) == -3, ...
        'manualCeil error');

    assertCond(util.manualRound(2.6) == 3 && util.manualRound(-2.6) == -3, ...
        'manualRound error');

    assertCond(util.manualMod(17, 5) == 2, 'manualMod error');

    assertCond(abs(util.manualSqrt(25) - 5) < 1e-12, ...
        'manualSqrt error');

    wHam = util.createWindow('hamming', 101);
    wHan = util.createWindow('hann', 101);
    wBlk = util.createWindow('blackman', 101);

    assertCond(length(wHam) == 101 && abs(wHam(51) - 1) < 1e-12, ...
        'Hamming center error');

    assertCond(abs(wHan(1)) < 1e-12 && abs(wHan(end)) < 1e-12, ...
        'Hann endpoint error');

    assertCond(abs(wBlk(51) - 1) < 1e-12, ...
        'Blackman center error');

    msg = 'Manual math helpers and Hamming/Hann/Blackman windows verified.';
end

% =========================================================================

function msg = testFilterDesigners(util)

    % FIR LPF DC gain check
    firLP = util.designFIRWindow(60, 40, 360, 'low', 'hamming', true);

    assertCond(length(firLP.b) == 61 && abs(sum(firLP.b) - 1) < 1e-10, ...
        'FIR LPF DC gain error');

    % Verify IIR stability across all 3 prototypes
    protos = {'butter', 'cheby1', 'cheby2'};

    for k = 1:numel(protos)

        flt = util.designIIRFilter(protos{k}, 4, 80, 360, 'low', 0.5, 40);

        assertCond(all(abs(flt.p) < 1), ...
            sprintf('%s has poles outside unit circle', protos{k}));

        resp = util.computeFilterResponses(flt, 512, 64);

        assertCond(length(resp.hImp) == 64 && length(resp.sStep) == 64, ...
            'Impulse/step length error');

        respDef = util.computeFilterResponses(flt, 512, []);

        assertCond(length(respDef.hImp) == 1000 && length(respDef.sStep) == 1000, ...
            'Default IIR impulse/step length error');

        assertCond(all(isfinite(resp.magDb)) && all(isfinite(resp.phaseDeg)), ...
            'Non-finite frequency response');
    end

    % Invalid cutoff above Nyquist must throw error
    assertThrows(@() util.designFIRWindow(60, 200, 360, 'low', 'hamming', true), ...
        'Cutoff above Nyquist was not rejected');

    msg = 'FIR and Butterworth/Chebyshev I/II IIR stability, responses & cutoff guards verified.';
end

% =========================================================================

function msg = testECGDenoising(testOutDir)

    opts = struct('interactive', false, 'showPlots', false, ...
                  'savePlots', true, 'outputDir', testOutDir);

    res = ecgDenoising(opts);

    N = length(res.ecgData.ecgNoisy);

    assertCond(res.ecgData.fs == 360, ...
        'ECG sampling rate is not 360 Hz');

    assertCond(numel(res.filters) == 3, ...
        'Expected 3 ECG filter designs');

    assertCond(res.filters{1}.order == 940, ...
        'Unexpected cascaded FIR order');

    assertCond(res.filters{2}.order == 14 && res.filters{3}.order == 14, ...
        'Unexpected cascaded IIR order');

    assertCond(res.metrics{1}.lagSamples == 470, ...
        'FIR linear-phase delay should be 470 samples');

    for k = 1:3

        assertCond(length(res.filteredSignals{k}) == N, ...
            'Filtered ECG output length mismatch');

        assertCond(all(isfinite(res.filteredSignals{k})), ...
            'Filtered ECG contains non-finite values');

        assertCond(res.metrics{k}.isStable, ...
            'Unstable ECG filter detected');

        assertCond(res.metrics{k}.snrGainDb > 0, ...
            'Expected positive SNR improvement');

        assertCond(res.metrics{k}.rej50_dB > 35, ...
            'Insufficient 50 Hz interference rejection');
    end

    assertCond(isfile(fullfile(testOutDir, 'ECG_TimeDomain_Comparison.png')), ...
        'Missing ECG time plot');

    assertCond(isfile(fullfile(testOutDir, 'ECG_Welch_PSD_Comparison.png')), ...
        'Missing ECG PSD plot');

    assertCond(isfile(fullfile(testOutDir, 'ECG_STFT_Spectrogram_Comparison.png')), ...
        'Missing ECG STFT plot');

    msg = sprintf('All 3 ECG filters & plots verified (Delta SNR: %+.2f / %+.2f / %+.2f dB).', ...
        res.metrics{1}.snrGainDb, res.metrics{2}.snrGainDb, res.metrics{3}.snrGainDb);
end

% =========================================================================

function msg = testEqualizerPresetAndFilters(testOutDir)

    gains = [-6, -2, 0, 3, 5, 2, -2, -6];

    opts = struct('interactive', false, 'bandMode', 'preset', ...
                  'gainsDb', gains, ...
                  'filterFamily', 'FIR', 'filterSubtype', 'hamming', 'filterOrder', 128, ...
                  'runComparison', true, 'playAudio', false, 'saveOutput', true, ...
                  'showPlots', false, 'savePlots', true, 'plotAllBands', true, ...
                  'outputDir', testOutDir);

    res = speechEqualizer(opts);

    % Verify exact 8 preset boundaries
    expectedBands = [0, 200; 200, 500; 500, 1000; 1000, 2000; ...
                     2000, 4000; 4000, 6000; 6000, 10000; 10000, 20000];

    assertCond(all(size(res.bandsHz) == size(expectedBands)), ...
        'Preset band matrix size mismatch');

    assertCond(max(abs(res.bandsHz(:) - expectedBands(:))) == 0, ...
        'Preset band edges mismatch');

    % Verify dB-to-linear gain conversion
    expectedLin = 10 .^ (gains / 20);

    assertCond(max(abs(res.gainsLin - expectedLin)) < 1e-12, ...
        'dB-to-linear gain conversion error');

    % Verify output dimensions for FIR and IIR
    assertCond(all(size(res.eqMain.yEqualized) == size(res.xOrig)), ...
        'FIR output dimensions mismatch');

    assertCond(all(size(res.demoResults.eqIIR.yEqualized) == size(res.xOrig)), ...
        'IIR output dimensions mismatch');

    % Verify all 8 preset-band filters
    assertCond(numel(res.eqMain.bandFilters) == 8, ...
        'Expected 8 analyzed preset-band filters');

    for k = 1:8

        assertCond(~isempty(res.eqMain.bandFilters{k}), ...
            sprintf('Band %d filter was not created', k));

        bandPlot = fullfile(testOutDir, sprintf('EQ_Band_%d_FIR.png', k));

        assertCond(isfile(bandPlot), ...
            sprintf('Missing analysis plot for preset band %d', k));
    end

    assertCond(isfile(res.savedFiles.mainOutput), ...
        'Saved WAV file not found');

    assertCond(isfile(res.savedFiles.output4x), ...
        'Saved 4x WAV file not found');

    assertCond(isfile(res.savedFiles.outputHalf), ...
        'Saved 0.5x WAV file not found');

    assertCond(isfile(fullfile(testOutDir, 'EQ_TimeDomain.png')), ...
        'Missing EQ time-domain plot');

    assertCond(isfile(fullfile(testOutDir, 'EQ_Spectrogram.png')), ...
        'Missing EQ spectrogram plot');

    assertCond(isfile(fullfile(testOutDir, 'EQ_FIR_vs_IIR.png')), ...
        'Missing EQ FIR vs IIR PSD plot');

    msg = '8 preset bands, dB gain math, FIR/IIR processing, audio save & plots verified.';
end

% =========================================================================
% NEW TEST: LONG SIRENS AUDIO
% =========================================================================

function msg = testLongAudio(testOutDir, projectRoot)

    audioFolder = fullfile(projectRoot, 'data', 'Audio');

    % Locate Sirens audio regardless of its extension
    audioFiles = dir(fullfile(audioFolder, 'Sirens*'));

    assertCond(~isempty(audioFiles), ...
        'Sirens audio file was not found in data/Audio.');

    assertCond(numel(audioFiles) == 1, ...
        'More than one Sirens file found. Keep only one matching file.');

    audioPath = fullfile(audioFolder, audioFiles(1).name);

    % Configure equalizer for long audio processing
    opts = struct( ...
        'interactive', false, ...
        'audioFile', audioPath, ...
        'bandMode', 'preset', ...
        'gainsDb', [-6, -2, 0, 3, 5, 2, -2, -6], ...
        'filterFamily', 'FIR', ...
        'filterSubtype', 'hamming', ...
        'filterOrder', 128, ...
        'runComparison', false, ...
        'playAudio', false, ...
        'saveOutput', true, ...
        'showPlots', false, ...
        'savePlots', false, ...
        'plotAllBands', false, ...
        'outputDir', testOutDir);

    res = speechEqualizer(opts);

    % Verify input and output
    assertCond(~isempty(res.xOrig), ...
        'Sirens input audio is empty.');

    assertCond(~isempty(res.yOut), ...
        'Sirens equalized output is empty.');

    assertCond(all(size(res.xOrig) == size(res.yOut)), ...
        'Sirens output dimensions do not match input.');

    assertCond(all(isfinite(res.yOut(:))), ...
        'Sirens output contains NaN or Inf values.');

    % Verify saved output
    assertCond(isfile(res.savedFiles.mainOutput), ...
        'Sirens equalized output file was not saved.');

    durationSec = size(res.xOrig, 1) / res.fsOrig;

    msg = sprintf( ...
        'Sirens audio processed successfully (%.2f seconds, Fs = %.0f Hz).', ...
        durationSec, res.fsOrig);
end

% =========================================================================

function msg = testCustomBandsAndEdgeCases(testOutDir)

    % Valid 5 custom bands with Chebyshev Type II IIR
    goodBands = [0, 250; 250, 1000; 1000, 3500; 3500, 8000; 8000, 20000];

    optsBase = struct('interactive', false, 'bandMode', 'custom', ...
                      'customBands', goodBands, 'gainsDb', [-3, 0, 4, 2, -4], ...
                      'filterFamily', 'IIR', 'filterSubtype', 'cheby2', 'filterOrder', 2, ...
                      'runComparison', false, 'playAudio', false, 'saveOutput', false, ...
                      'showPlots', false, 'savePlots', false, 'plotAllBands', false, ...
                      'outputDir', testOutDir);

    resGood = speechEqualizer(optsBase);

    assertCond(all(size(resGood.yOut) == size(resGood.xOrig)), ...
        'Custom band output size error');

    % Overlapping custom bands MUST be rejected
    optsOverlap = optsBase;
    optsOverlap.customBands = [0, 500; 400, 2000; 2000, 8000; 8000, 20000];
    optsOverlap.gainsDb = [0, 0, 0, 0];

    assertThrows(@() speechEqualizer(optsOverlap), ...
        'Overlapping custom bands were not rejected');

    % Fewer than 4 bands MUST be rejected
    optsFew = optsBase;
    optsFew.customBands = [0, 1000; 1000, 6000; 6000, 20000];
    optsFew.gainsDb = [0, 0, 0];

    assertThrows(@() speechEqualizer(optsFew), ...
        'Fewer than 4 custom bands were not rejected');

    % Wrong upper endpoint MUST be rejected
    optsEnd = optsBase;
    optsEnd.customBands = [0, 500; 500, 2000; 2000, 6000; 6000, 15000];
    optsEnd.gainsDb = [0, 0, 0, 0];

    assertThrows(@() speechEqualizer(optsEnd), ...
        'Invalid upper endpoint was not rejected');

    % Non-zero start frequency MUST be rejected
    optsStart = optsBase;
    optsStart.customBands = [50, 500; 500, 2000; 2000, 6000; 6000, 20000];
    optsStart.gainsDb = [0, 0, 0, 0];

    assertThrows(@() speechEqualizer(optsStart), ...
        'Non-zero starting frequency was not rejected');

    % Missing audio file MUST be rejected
    optsMissing = optsBase;
    optsMissing.audioFile = fullfile(testOutDir, 'nonexistent_audio_file.wav');

    assertThrows(@() speechEqualizer(optsMissing), ...
        'Missing audio file was not rejected');

    msg = 'Valid custom bands accepted; overlaps, <4 bands, bad endpoints & missing file rejected.';
end

% =========================================================================

function msg = testResamplingAndAliasing(testOutDir, util)

    opts = struct('interactive', false, 'bandMode', 'preset', ...
                  'gainsDb', [0, 0, 0, 0, 0, 0, 0, 0], ...
                  'filterFamily', 'FIR', 'filterSubtype', 'hann', 'filterOrder', 128, ...
                  'runComparison', true, 'playAudio', false, 'saveOutput', false, ...
                  'showPlots', false, 'savePlots', false, 'plotAllBands', false, ...
                  'outputDir', testOutDir);

    res = speechEqualizer(opts);

    Norig = size(res.xOrig, 1);
    fsOrig = res.fsOrig;

    % Check actual sample rate and output length
    assertCond(abs(res.demoResults.fs4x - 4 * fsOrig) < 1e-6, ...
        '4x output Fs incorrect');

    assertCond(abs(res.demoResults.fsHalf - 0.5 * fsOrig) < 1e-6, ...
        '0.5x output Fs incorrect');

    assertCond(size(res.demoResults.y4x, 1) == 4 * Norig, ...
        '4x resampled length mismatch');

    assertCond(size(res.demoResults.yHalf, 1) == util.manualCeil(Norig / 2), ...
        '0.5x resampled length mismatch');

    % Verify anti-imaging in 4x
    [f4x, psd4x, ~] = util.computeWelchPSD( ...
        res.demoResults.y4x, res.demoResults.fs4x, 2048, 1024, 4096);

    inBand4x = f4x <= 0.42 * fsOrig;
    imgBand4x = f4x >= 0.58 * fsOrig;

    imgAttenDb = 10 * log10( ...
        (sum(psd4x(inBand4x)) + 1e-15) / ...
        (sum(psd4x(imgBand4x)) + 1e-15));

    assertCond(imgAttenDb > 25, ...
        sprintf('4x anti-imaging attenuation too low (%.1f dB)', imgAttenDb));

    % Verify anti-aliasing in 0.5x using synthetic high-frequency tone
    fsTest = 44100;
    tTest = (0:(fsTest - 1))' / fsTest;

    xAliasTest = sin(2 * pi * 1000 * tTest) + ...
                 sin(2 * pi * 16000 * tTest);

    lpfAA = util.designFIRWindow(80, 0.45 * (fsTest / 2), ...
                                 fsTest, 'low', 'hamming', true);

    yFiltered = util.applyFilter(lpfAA, xAliasTest);
    yDown = yFiltered(1:2:end);

    [fD, psdD, ~] = util.computeWelchPSD( ...
        yDown, fsTest / 2, 1024, 512, 4096);

    % 16 kHz aliases to 6050 Hz without anti-aliasing
    [~, idx1k] = min(abs(fD - 1000));
    [~, idxAlias] = min(abs(fD - 6050));

    aliasRejDb = 10 * log10( ...
        (psdD(idx1k) + 1e-15) / (psdD(idxAlias) + 1e-15));

    assertCond(aliasRejDb > 35, ...
        sprintf('0.5x anti-aliasing rejection too low (%.1f dB)', aliasRejDb));

    msg = sprintf('4x (anti-imaging %.1f dB) & 0.5x (anti-aliasing %.1f dB) verified.', ...
        imgAttenDb, aliasRejDb);
end

% =========================================================================

function msg = testIntegrationAssets(projectRoot)

    assertCond(~isempty(which('main')), ...
        'main.m is not on the MATLAB path');

    hasReadme = isfile(fullfile(projectRoot, 'README.txt')) || ...
                isfile(fullfile(projectRoot, 'README.md'));

    assertCond(hasReadme, ...
        'README.txt or README.md missing');

    reportCandidates = { ...
        fullfile(projectRoot, 'report', 'DSP_Final_Project_Report.pdf'), ...
        fullfile(projectRoot, 'report', 'reportDSB_full_code.pdf'), ...
        fullfile(projectRoot, 'DSP_Final_Project_Report.pdf'), ...
        fullfile(projectRoot, 'reportDSB_full_code.pdf')};

    hasReport = false;

    for k = 1:numel(reportCandidates)
        if isfile(reportCandidates{k})
            hasReport = true;
            break;
        end
    end

    assertCond(hasReport, ...
        'Project PDF report was not found in the accepted report locations');

    assertCond(isfile(fullfile(projectRoot, 'data', 'ECG', 'demo_ecg_360hz.mat')), ...
        'Default demo ECG .mat missing');

    assertCond(isfile(fullfile(projectRoot, 'data', 'Audio', 'demo_podcast_speech.wav')), ...
        'Default demo audio .wav missing');

    msg = 'main.m, README, project PDF report, and demo datasets all verified.';
end

% =========================================================================
% ASSERTION HELPERS
% =========================================================================

function assertCond(cond, errMsg)

    if ~cond
        error('runTests:assertionFailed', '%s', errMsg);
    end
end

function assertThrows(fnHandle, errMsg)

    didThrow = false;

    try
        fnHandle();
    catch
        didThrow = true;
    end

    if ~didThrow
        error('runTests:expectedError', '%s', errMsg);
    end
end
