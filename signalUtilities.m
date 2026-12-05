function util = signalUtilities()
% SIGNALUTILITIES Shared DSP, mathematical helper, validation, and analysis toolkit.
%
% Purpose:
%   Provides operations genuinely shared by both Part I (ecgDenoising.m) and
%   Part II (speechEqualizer.m) without creating extra .m files.
%
% Usage:
%   util = signalUtilities();
%   w    = util.createWindow('hamming', 101);
%
% Compliance Note:
%   - Non-mathematical functions (plotting, UI, validation, file handling) are
%     standard MATLAB built-ins.
%   - All mathematical and DSP calls strictly use functions verified in course
%     lab sheets (Lab 00 through Lab 05). Unlisted DSP/math functions (such as
%     hamming, hann, blackman, fir1, butter, cheby1, cheby2, impz, stepz,
%     pwelch, spectrogram, unwrap, sqrt, floor, ceil, round, mod, conj, imag)
%     are implemented manually below.

    util = struct();

    % --- Manual Elementary Math Helpers (unlisted in lab sheets) ---
    util.manualFloor   = @manualFloor;
    util.manualCeil    = @manualCeil;
    util.manualRound   = @manualRound;
    util.manualMod     = @manualMod;
    util.manualSqrt    = @manualSqrt;
    util.manualImag    = @manualImag;
    util.manualConj    = @manualConj;
    util.manualProd    = @manualProd;
    util.manualUnwrap  = @manualUnwrap;

    % --- Shared Signal & Parameter Validation ---
    util.validateSignal         = @validateSignal;
    util.validatePositiveScalar = @validatePositiveScalar;
    util.validateFilterOrder    = @validateFilterOrder;
    util.ensureFolder           = @ensureFolder;

    % --- Manual Window & Digital Filter Designers ---
    util.createWindow     = @createWindow;
    util.designFIRWindow  = @designFIRWindow;
    util.designIIRFilter  = @designIIRFilter;
    util.applyFilter      = @applyFilter;
    util.cascadeIIRStages = @cascadeIIRStages;

    % --- Shared Filter & Spectral Analysis ---
    util.computeFilterResponses = @computeFilterResponses;
    util.plotFilterAnalysis     = @plotFilterAnalysis;
    util.computeWelchPSD        = @computeWelchPSD;
    util.computeSTFT            = @computeSTFT;
    util.plotSpectrogram        = @plotSpectrogram;
end

% =========================================================================
% SECTION 1: MANUAL ELEMENTARY MATH HELPERS
% =========================================================================

function n = manualFloor(x)
% MANUALFLOOR Computes the greatest integer <= scalar x without built-in floor.
    if ~isscalar(x) || ~isnumeric(x) || ~isfinite(x)
        error('signalUtilities:manualFloor', 'Input must be a finite numeric scalar.');
    end
    if x == 0
        n = 0;
        return;
    end
    if x > 0
        step = 1;
        while step * 2 <= x
            step = step * 2;
        end
        n = 0;
        while step >= 1
            if n + step <= x
                n = n + step;
            end
            step = step / 2;
        end
    else
        posVal = -x;
        fPos = manualFloor(posVal);
        if fPos == posVal
            n = -fPos;
        else
            n = -(fPos + 1);
        end
    end
end

function n = manualCeil(x)
% MANUALCEIL Computes the smallest integer >= scalar x without built-in ceil.
    n = -manualFloor(-x);
end

function n = manualRound(x)
% MANUALROUND Rounds scalar x to nearest integer without built-in round.
    if x >= 0
        n = manualFloor(x + 0.5);
    else
        n = manualCeil(x - 0.5);
    end
end

function r = manualMod(a, b)
% MANUALMOD Computes remainder a mod b (b > 0) without built-in mod.
    if b <= 0
        error('signalUtilities:manualMod', 'Divisor b must be strictly positive.');
    end
    r = a - b * manualFloor(a / b);
end

function y = manualSqrt(x)
% MANUALSQRT Element-wise square root using exponentiation (.^ 0.5).
    y = x .^ 0.5;
end

function im = manualImag(z)
% MANUALIMAG Extracts imaginary part using approved real() function.
    im = (z - real(z)) / 1i;
end

function zc = manualConj(z)
% MANUALCONJ Computes complex conjugate using approved real() function.
    zc = 2 * real(z) - z;
end

function p = manualProd(v)
% MANUALPROD Computes product of vector elements using a basic loop.
    p = 1;
    for idx = 1:numel(v)
        p = p * v(idx);
    end
end

function unwrapped = manualUnwrap(phaseRad)
% MANUALUNWRAP Unwraps a phase vector (in radians) by removing 2*pi jumps.
    unwrapped = phaseRad;
    nPts = length(phaseRad);
    if nPts < 2
        return;
    end
    offset = 0;
    for k = 2:nPts
        delta = phaseRad(k) - phaseRad(k - 1);
        while delta > pi
            offset = offset - 2 * pi;
            delta = delta - 2 * pi;
        end
        while delta < -pi
            offset = offset + 2 * pi;
            delta = delta + 2 * pi;
        end
        unwrapped(k) = phaseRad(k) + offset;
    end
end

% =========================================================================
% SECTION 2: SHARED VALIDATION & FILE HELPERS
% =========================================================================

function xOut = validateSignal(x, signalName)
% VALIDATESIGNAL Checks that x is a non-empty, finite numeric vector/matrix.
    if nargin < 2
        signalName = 'signal';
    end
    if isempty(x) || ~isnumeric(x)
        error('signalUtilities:validateSignal', ...
            'Input "%s" must be a non-empty numeric array.', signalName);
    end
    if any(isnan(x(:))) || any(isinf(x(:)))
        error('signalUtilities:validateSignal', ...
            'Input "%s" contains NaN or Inf values.', signalName);
    end
    xOut = double(x);
    if isvector(xOut)
        xOut = xOut(:);
    end
end

function val = validatePositiveScalar(val, paramName)
% VALIDATEPOSITIVESCALAR Verifies val is a finite positive numeric scalar.
    if ~isnumeric(val) || ~isscalar(val) || ~isfinite(val) || val <= 0
        error('signalUtilities:validatePositiveScalar', ...
            'Parameter "%s" must be a positive finite scalar.', paramName);
    end
    val = double(val);
end

function ord = validateFilterOrder(ord, minOrd, maxOrd, paramName)
% VALIDATEFILTERORDER Verifies filter order is an integer in [minOrd, maxOrd].
    if nargin < 4
        paramName = 'filter order';
    end
    if ~isnumeric(ord) || ~isscalar(ord) || ~isfinite(ord)
        error('signalUtilities:validateFilterOrder', ...
            'Parameter "%s" must be a finite numeric scalar.', paramName);
    end
    if ord ~= manualFloor(ord)
        error('signalUtilities:validateFilterOrder', ...
            'Parameter "%s" must be an integer value.', paramName);
    end
    if ord < minOrd || ord > maxOrd
        error('signalUtilities:validateFilterOrder', ...
            'Parameter "%s" must be between %d and %d.', paramName, minOrd, maxOrd);
    end
    ord = double(ord);
end

function ensureFolder(folderPath)
% ENSUREFOLDER Creates folderPath if it does not already exist.
    if ~isfolder(folderPath)
        mkdir(folderPath);
    end
end

% =========================================================================
% SECTION 3: MANUAL WINDOW & DIGITAL FILTER DESIGNERS
% =========================================================================

function w = createWindow(winType, L)
% CREATEWINDOW Manually generates Hamming, Hann (Hanning), or Blackman window.
%
% Mathematical definitions for n = 0, 1, ..., L-1:
%   Hamming : w[n] = 0.54 - 0.46*cos(2*pi*n/(L-1))
%   Hann    : w[n] = 0.50 - 0.50*cos(2*pi*n/(L-1))
%   Blackman: w[n] = 0.42 - 0.50*cos(2*pi*n/(L-1)) + 0.08*cos(4*pi*n/(L-1))
    L = validateFilterOrder(L, 1, 100000, 'window length');
    if L == 1
        w = 1;
        return;
    end
    n = (0:(L - 1))';
    wt = lower(strtrim(char(winType)));
    switch wt
        case 'hamming'
            w = 0.54 - 0.46 * cos(2 * pi * n / (L - 1));
        case {'hann', 'hanning'}
            w = 0.50 - 0.50 * cos(2 * pi * n / (L - 1));
        case 'blackman'
            w = 0.42 - 0.50 * cos(2 * pi * n / (L - 1)) ...
                     + 0.08 * cos(4 * pi * n / (L - 1));
        otherwise
            error('signalUtilities:createWindow', ...
                'Unsupported window "%s". Choose Hamming, Hann, or Blackman.', winType);
    end
end

function hd = idealLowpassImpulse(wcRad, orderN)
% IDEALLOWPASSIMPULSE Computes ideal truncated LPF impulse response (Lab 05 Eq. 1.2).
%   h_LP[n] = sin(wc*(n - alpha)) / (pi*(n - alpha)),  alpha = N/2
%   with h_LP[alpha] = wc / pi.
    alpha = orderN / 2;
    n = 0:orderN;
    m = n - alpha;
    hd = zeros(1, orderN + 1);
    for idx = 1:(orderN + 1)
        if abs(m(idx)) < 1e-12
            hd(idx) = wcRad / pi;
        else
            hd(idx) = sin(wcRad * m(idx)) / (pi * m(idx));
        end
    end
end

function filt = designFIRWindow(orderN, cutoffHz, fs, filterType, winType, doNormalize)
% DESIGNFIRWINDOW Designs a linear-phase Type I FIR filter using the window method.
%
% Inputs:
%   orderN      - Filter order (automatically made even for Type I symmetry)
%   cutoffHz    - Scalar cutoff (low/high) or [f1, f2] (bandpass/stop) in Hz
%   fs          - Sampling frequency in Hz
%   filterType  - 'low', 'high', 'bandpass', or 'stop'
%   winType     - 'hamming', 'hann'/'hanning', or 'blackman'
%   doNormalize - Optional logical (default true). Set false for telescoping
%                 parallel filter banks so bands sum cleanly to unity.
%
% Output:
%   filt        - Struct containing b, a, sos, g, z, p, k, order, isIIR,
%                 method, filterType, cutoffHz, fs.

    if nargin < 6
        doNormalize = true;
    end
    fs = validatePositiveScalar(fs, 'fs');
    nyq = fs / 2;
    orderN = validateFilterOrder(orderN, 2, 4000, 'FIR order');

    % Enforce even order for Type I symmetric linear-phase FIR (supports HPF/BSF)
    if manualMod(orderN, 2) ~= 0
        orderN = orderN + 1;
    end

    w = createWindow(winType, orderN + 1)';
    ft = lower(strtrim(char(filterType)));
    centerIdx = orderN / 2 + 1;

    switch ft
        case 'low'
            fc = validateCutoffScalar(cutoffHz, nyq);
            wc = 2 * pi * fc / fs;
            hd = idealLowpassImpulse(wc, orderN);
            b = hd .* w;
            if doNormalize
                gainDC = sum(b);
                if abs(gainDC) > 1e-12
                    b = b / gainDC;
                end
            end

        case 'high'
            fc = validateCutoffScalar(cutoffHz, nyq);
            wc = 2 * pi * fc / fs;
            % Spectral inversion of ideal LPF: delta[n - N/2] - h_LP[n]
            hd = -idealLowpassImpulse(wc, orderN);
            hd(centerIdx) = hd(centerIdx) + 1;
            b = hd .* w;
            if doNormalize
                nIdx = 0:orderN;
                altSigns = cos(pi * nIdx);
                gainNyq = abs(sum(b .* altSigns));
                if gainNyq > 1e-12
                    b = b / gainNyq;
                end
            end

        case 'bandpass'
            fcPair = validateCutoffPair(cutoffHz, nyq);
            wc1 = 2 * pi * fcPair(1) / fs;
            wc2 = 2 * pi * fcPair(2) / fs;
            hd = idealLowpassImpulse(wc2, orderN) - idealLowpassImpulse(wc1, orderN);
            b = hd .* w;
            if doNormalize
                wCenter = 0.5 * (wc1 + wc2);
                nIdx = 0:orderN;
                H0 = sum(b .* exp(-1i * wCenter * nIdx));
                if abs(H0) > 1e-12
                    b = b / abs(H0);
                end
            end

        case {'stop', 'bandstop', 'notch'}
            fcPair = validateCutoffPair(cutoffHz, nyq);
            wc1 = 2 * pi * fcPair(1) / fs;
            wc2 = 2 * pi * fcPair(2) / fs;
            % Bandstop = delta[n - N/2] - (h_LP(wc2) - h_LP(wc1))
            hd = idealLowpassImpulse(wc1, orderN) - idealLowpassImpulse(wc2, orderN);
            hd(centerIdx) = hd(centerIdx) + 1;
            b = hd .* w;
            if doNormalize
                gainDC = sum(b);
                if abs(gainDC) > 1e-12
                    b = b / gainDC;
                end
            end

        otherwise
            error('signalUtilities:designFIRWindow', ...
                'Unsupported filterType "%s". Use low, high, bandpass, or stop.', filterType);
    end

    a = 1;
    filt = struct();
    filt.b          = b;
    filt.a          = a;
    filt.sos        = [];
    filt.g          = 1;
    filt.z          = [];
    filt.p          = zeros(orderN, 1);
    filt.k          = b(1);
    filt.order      = orderN;
    filt.isIIR      = false;
    filt.method     = ['FIR (' char(winType) ')'];
    filt.filterType = ft;
    filt.cutoffHz   = cutoffHz;
    filt.fs         = fs;
end

function filt = designIIRFilter(protoType, orderN, cutoffHz, fs, filterType, rippleDb, stopAttenDb)
% DESIGNIIRFILTER Manually designs digital Butterworth, Chebyshev Type I, or
% Chebyshev Type II IIR filters via analog prototype + bilinear transform.
%
% Design Pipeline (using only lab-approved math + zp2sos/zp2tf from Lab 03):
%   1. Compute normalized analog lowpass prototype poles/zeros (za, pa, ka).
%   2. Frequency pre-warping: Omega = 2 * tan(pi * f / fs).
%   3. Exact analog LP-to-{LP, HP, BP, BS} pole-zero transformation.
%   4. Bilinear transform s = 2*(z - 1)/(z + 1) -> discrete (zd, pd, kd).
%   5. Factor into numerically robust Second-Order Sections via zp2sos().

    if nargin < 6 || isempty(rippleDb)
        rippleDb = 0.5;
    end
    if nargin < 7 || isempty(stopAttenDb)
        stopAttenDb = 40.0;
    end

    fs = validatePositiveScalar(fs, 'fs');
    nyq = fs / 2;
    orderN = validateFilterOrder(orderN, 1, 20, 'IIR prototype order');
    rippleDb = validatePositiveScalar(rippleDb, 'rippleDb');
    stopAttenDb = validatePositiveScalar(stopAttenDb, 'stopAttenDb');

    % Step 1: Normalized analog lowpass prototype (wc = 1 rad/s)
    pt = lower(strtrim(char(protoType)));
    switch pt
        case {'butter', 'butterworth'}
            kIdx = (1:orderN)';
            angles = pi * (2 * kIdx + orderN - 1) / (2 * orderN);
            pa = exp(1i * angles);
            za = [];
            ka = 1;
            methodLabel = 'IIR Butterworth';

        case {'cheby1', 'chebyshev1', 'chebyshev type i'}
            epsC = manualSqrt(10^(rippleDb / 10) - 1);
            mu = (1 / orderN) * asinh(1 / epsC);
            kIdx = (1:orderN)';
            theta = pi * (2 * kIdx - 1) / (2 * orderN);
            pa = -sinh(mu) * sin(theta) + 1i * cosh(mu) * cos(theta);
            za = [];
            ka = real(manualProd(-pa));
            if manualMod(orderN, 2) == 0
                ka = ka / manualSqrt(1 + epsC^2);
            end
            methodLabel = sprintf('IIR Chebyshev I (Rp=%.2g dB)', rippleDb);

        case {'cheby2', 'chebyshev2', 'chebyshev type ii'}
            epsS = 1 / manualSqrt(10^(stopAttenDb / 10) - 1);
            mu = (1 / orderN) * asinh(1 / epsS);
            kIdx = (1:orderN)';
            theta = pi * (2 * kIdx - 1) / (2 * orderN);
            pInv = -sinh(mu) * sin(theta) + 1i * cosh(mu) * cos(theta);
            pa = 1 ./ pInv;
            zaList = [];
            for idx = 1:orderN
                cVal = cos(pi * (2 * idx - 1) / (2 * orderN));
                if abs(cVal) > 1e-12
                    zaList(end + 1, 1) = 1i / cVal; %#ok<AGROW>
                end
            end
            za = zaList;
            if isempty(za)
                ka = real(manualProd(-pa));
            else
                ka = real(manualProd(-pa) / manualProd(-za));
            end
            methodLabel = sprintf('IIR Chebyshev II (Rs=%.2g dB)', stopAttenDb);

        otherwise
            error('signalUtilities:designIIRFilter', ...
                'Unsupported IIR prototype "%s". Use butter, cheby1, or cheby2.', protoType);
    end

    % Step 2 & 3: Pre-warping and analog frequency transformation
    ft = lower(strtrim(char(filterType)));
    Na = length(pa);
    Ma = length(za);

    switch ft
        case 'low'
            fc = validateCutoffScalar(cutoffHz, nyq);
            wa = 2 * tan(pi * fc / fs);
            zt = za * wa;
            ptAnalog = pa * wa;
            kt = ka * (wa ^ (Na - Ma));

        case 'high'
            fc = validateCutoffScalar(cutoffHz, nyq);
            wa = 2 * tan(pi * fc / fs);
            ptAnalog = wa ./ pa;
            if Ma > 0
                zt = [wa ./ za; zeros(Na - Ma, 1)];
                numProd = manualProd(-za);
            else
                zt = zeros(Na, 1);
                numProd = 1;
            end
            kt = real(ka * numProd / manualProd(-pa));

        case 'bandpass'
            fcPair = validateCutoffPair(cutoffHz, nyq);
            w1 = 2 * tan(pi * fcPair(1) / fs);
            w2 = 2 * tan(pi * fcPair(2) / fs);
            Bw = w2 - w1;
            w0 = manualSqrt(w1 * w2);

            ptAnalog = zeros(2 * Na, 1);
            for idx = 1:Na
                bTerm = pa(idx) * Bw / 2;
                disc = manualSqrt(bTerm^2 - w0^2);
                ptAnalog(2 * idx - 1) = bTerm + disc;
                ptAnalog(2 * idx)     = bTerm - disc;
            end

            ztList = zeros(2 * Ma + (Na - Ma), 1);
            pos = 1;
            for idx = 1:Ma
                bTerm = za(idx) * Bw / 2;
                disc = manualSqrt(bTerm^2 - w0^2);
                ztList(pos)     = bTerm + disc;
                ztList(pos + 1) = bTerm - disc;
                pos = pos + 2;
            end
            zt = ztList;
            kt = ka * (Bw ^ (Na - Ma));

        case {'stop', 'bandstop', 'notch'}
            fcPair = validateCutoffPair(cutoffHz, nyq);
            w1 = 2 * tan(pi * fcPair(1) / fs);
            w2 = 2 * tan(pi * fcPair(2) / fs);
            Bw = w2 - w1;
            w0 = manualSqrt(w1 * w2);

            ptAnalog = zeros(2 * Na, 1);
            for idx = 1:Na
                bTerm = Bw / (2 * pa(idx));
                disc = manualSqrt(bTerm^2 - w0^2);
                ptAnalog(2 * idx - 1) = bTerm + disc;
                ptAnalog(2 * idx)     = bTerm - disc;
            end

            ztList = zeros(2 * Na, 1);
            pos = 1;
            for idx = 1:Ma
                bTerm = Bw / (2 * za(idx));
                disc = manualSqrt(bTerm^2 - w0^2);
                ztList(pos)     = bTerm + disc;
                ztList(pos + 1) = bTerm - disc;
                pos = pos + 2;
            end
            for idx = 1:(Na - Ma)
                ztList(pos)     =  1i * w0;
                ztList(pos + 1) = -1i * w0;
                pos = pos + 2;
            end
            zt = ztList;
            numProd = 1;
            if Ma > 0
                numProd = manualProd(-za);
            end
            kt = real(ka * numProd / manualProd(-pa));

        otherwise
            error('signalUtilities:designIIRFilter', ...
                'Unsupported filterType "%s". Use low, high, bandpass, or stop.', filterType);
    end

    % Step 4: Bilinear transformation s = 2*(z - 1)/(z + 1)
    c = 2;
    Nt = length(ptAnalog);
    Mt = length(zt);
    pd = (c + ptAnalog) ./ (c - ptAnalog);
    if Mt > 0
        zd = [(c + zt) ./ (c - zt); -ones(Nt - Mt, 1)];
        numBilin = manualProd(c - zt);
    else
        zd = -ones(Nt, 1);
        numBilin = 1;
    end
    kd = real(kt * numBilin / manualProd(c - ptAnalog));

    % Step 5: Convert to Second-Order Sections (Lab 03) and TF form (Lab 03)
    [sos, g] = zp2sos(zd, pd, kd);
    [b, a]   = zp2tf(zd, pd, kd);
    b = real(b);
    a = real(a);

    filt = struct();
    filt.b          = b;
    filt.a          = a;
    filt.sos        = sos;
    filt.g          = g;
    filt.z          = zd;
    filt.p          = pd;
    filt.k          = kd;
    filt.order      = length(pd);
    filt.isIIR      = true;
    filt.method     = methodLabel;
    filt.filterType = ft;
    filt.cutoffHz   = cutoffHz;
    filt.fs         = fs;
end

function combined = cascadeIIRStages(stageCell, methodLabel)
% CASCADEIIRSTAGES Combines multiple IIR filter structs into one cascaded SOS filter.
    sosAll = [];
    gAll = 1;
    zAll = [];
    pAll = [];
    kAll = 1;
    bAll = 1;
    aAll = 1;
    fsVal = stageCell{1}.fs;

    for idx = 1:numel(stageCell)
        st = stageCell{idx};
        sosAll = [sosAll; st.sos]; %#ok<AGROW>
        gAll = gAll * st.g;
        zAll = [zAll; st.z(:)]; %#ok<AGROW>
        pAll = [pAll; st.p(:)]; %#ok<AGROW>
        kAll = kAll * st.k;
        bAll = conv(bAll, st.b);
        aAll = conv(aAll, st.a);
    end

    combined = struct();
    combined.b          = real(bAll);
    combined.a          = real(aAll);
    combined.sos        = sosAll;
    combined.g          = gAll;
    combined.z          = zAll;
    combined.p          = pAll;
    combined.k          = kAll;
    combined.order      = length(pAll);
    combined.isIIR      = true;
    combined.method     = methodLabel;
    combined.filterType = 'cascaded';
    combined.cutoffHz   = [];
    combined.fs         = fsVal;
end

function y = applyFilter(filt, x)
% APPLYFILTER Applies FIR or cascaded SOS IIR filter using approved filter() (Lab 02/03).
    x = validateSignal(x, 'filter input');
    nCols = size(x, 2);
    y = zeros(size(x));

    for ch = 1:nCols
        col = x(:, ch);
        if filt.isIIR && ~isempty(filt.sos)
            tmp = col;
            nSec = size(filt.sos, 1);
            for s = 1:nSec
                bSec = filt.sos(s, 1:3);
                aSec = filt.sos(s, 4:6);
                tmp = filter(bSec, aSec, tmp);
            end
            y(:, ch) = filt.g * tmp;
        else
            y(:, ch) = filter(filt.b, filt.a, col);
        end
    end
end

function fc = validateCutoffScalar(cutoffHz, nyq)
    if ~isnumeric(cutoffHz) || ~isscalar(cutoffHz) || ~isfinite(cutoffHz)
        error('signalUtilities:cutoff', 'Cutoff frequency must be a finite scalar.');
    end
    if cutoffHz <= 0 || cutoffHz >= nyq
        error('signalUtilities:cutoff', ...
            'Cutoff frequency (%.3f Hz) must lie strictly inside (0, %.3f) Hz.', cutoffHz, nyq);
    end
    fc = double(cutoffHz);
end

function fcPair = validateCutoffPair(cutoffHz, nyq)
    if ~isnumeric(cutoffHz) || numel(cutoffHz) ~= 2 || any(~isfinite(cutoffHz))
        error('signalUtilities:cutoff', 'Bandpass/bandstop cutoff must be a 2-element vector [f1, f2].');
    end
    f1 = double(cutoffHz(1));
    f2 = double(cutoffHz(2));
    if f1 <= 0 || f2 >= nyq || f1 >= f2
        error('signalUtilities:cutoff', ...
            'Cutoff pair [%.3f, %.3f] Hz must satisfy 0 < f1 < f2 < %.3f Hz.', f1, f2, nyq);
    end
    fcPair = [f1, f2];
end

% =========================================================================
% SECTION 4: SHARED FILTER & SPECTRAL ANALYSIS
% =========================================================================

function resp = computeFilterResponses(filt, nFreqPts, impLen)
% COMPUTEFILTERRESPONSES Computes magnitude, unwrapped phase, impulse, step,
% and pole/zero data using Lab 03 freqz() and filter().
    if nargin < 2 || isempty(nFreqPts)
        nFreqPts = 2048;
    end
    if nargin < 3 || isempty(impLen)
        if filt.isIIR
            impLen = 200;
        else
            impLen = max(128, filt.order + 40);
        end
    end

    w = linspace(0, pi, nFreqPts);
    fHz = (w / (2 * pi)) * filt.fs;

    % Compute frequency response H(e^jw) using Lab 03 freqz()
    if filt.isIIR && ~isempty(filt.sos)
        H = filt.g * ones(1, nFreqPts);
        nSec = size(filt.sos, 1);
        for s = 1:nSec
            Hs = freqz(filt.sos(s, 1:3), filt.sos(s, 4:6), w);
            Hs = Hs(:).';
            H = H .* Hs;
        end
    else
        H = freqz(filt.b, filt.a, w);
        H = H(:).';
    end

    magLin = abs(H);
    magDb  = 20 * log10(magLin + 1e-12);
    phaseRad = manualUnwrap(angle(H));
    phaseDeg = phaseRad * (180 / pi);

    % Impulse and step responses via Lab 03 filter() on delta and unit step
    delta = [1; zeros(impLen - 1, 1)];
    uStep = ones(impLen, 1);
    hImp  = applyFilter(filt, delta);
    sStep = applyFilter(filt, uStep);

    resp = struct();
    resp.fHz      = fHz;
    resp.wRad     = w;
    resp.H        = H;
    resp.magLin   = magLin;
    resp.magDb    = magDb;
    resp.phaseDeg = phaseDeg;
    resp.nIdx     = (0:(impLen - 1))';
    resp.hImp     = hImp;
    resp.sStep    = sStep;
    resp.order    = filt.order;
    resp.z        = filt.z;
    resp.p        = filt.p;
end

function figHandle = plotFilterAnalysis(filt, resp, figTitle, savePath)
% PLOTFILTERANALYSIS Displays Magnitude, Phase, Impulse, Step, and Pole-Zero plots.
    if nargin < 4
        savePath = '';
    end

    figHandle = figure('Name', figTitle, 'Color', 'w', 'Position', [80, 60, 1180, 760]);

    % 1. Magnitude Response (dB)
    subplot(2, 3, 1);
    plot(resp.fHz, resp.magDb, 'b', 'LineWidth', 1.4);
    grid on;
    ylim([-100, 10]);
    xlabel('Frequency (Hz)');
    ylabel('Magnitude (dB)');
    title(sprintf('Magnitude Response (Order = %d)', resp.order));

    % 2. Magnitude Response (Linear)
    subplot(2, 3, 2);
    plot(resp.fHz, resp.magLin, 'k', 'LineWidth', 1.4);
    grid on;
    xlabel('Frequency (Hz)');
    ylabel('|H(f)|');
    title('Linear Magnitude Response');

    % 3. Phase Response (Degrees)
    subplot(2, 3, 3);
    plot(resp.fHz, resp.phaseDeg, 'r', 'LineWidth', 1.3);
    grid on;
    xlabel('Frequency (Hz)');
    ylabel('Phase (degrees)');
    title('Unwrapped Phase Response');

    % 4. Impulse Response
    subplot(2, 3, 4);
    if length(resp.nIdx) <= 120
        stem(resp.nIdx, resp.hImp, 'b', 'MarkerSize', 3);
    else
        plot(resp.nIdx, resp.hImp, 'b', 'LineWidth', 1.1);
    end
    grid on;
    xlabel('Sample Index (n)');
    ylabel('h[n]');
    title('Impulse Response');

    % 5. Step Response
    subplot(2, 3, 5);
    plot(resp.nIdx, resp.sStep, 'm', 'LineWidth', 1.3);
    grid on;
    xlabel('Sample Index (n)');
    ylabel('s[n]');
    title('Step Response');

    % 6. Pole-Zero Plot (using Lab 03 zplane)
    subplot(2, 3, 6);
    if filt.isIIR && ~isempty(filt.p)
        zplane(filt.z(:), filt.p(:));
        title('Pole-Zero Diagram (Z-Plane)');
    else
        if length(filt.b) <= 220
            zplane(filt.b, filt.a);
            title('Pole-Zero Diagram (FIR)');
        else
            % High-order FIR: roots() of 500+ degree polynomial is ill-conditioned;
            % show exact unit circle and poles at origin z = 0 clearly.
            theta = linspace(0, 2 * pi, 360);
            plot(cos(theta), sin(theta), 'k--');
            hold on;
            plot(0, 0, 'rx', 'MarkerSize', 10, 'LineWidth', 1.8);
            hold off;
            axis equal;
            xlim([-1.4, 1.4]);
            ylim([-1.4, 1.4]);
            grid on;
            xlabel('Real Part');
            ylabel('Imaginary Part');
            title(sprintf('FIR Poles at z=0 (Order %d, All-Zero)', filt.order));
        end
    end

    if exist('sgtitle', 'file')
        sgtitle(figTitle);
    end

    if ~isempty(savePath)
        saveas(figHandle, savePath);
    end
end

function [fHz, psdLin, psdDb] = computeWelchPSD(x, fs, segLen, overlap, nfft)
% COMPUTEWELCHPSD Manual implementation of Welch's averaged periodogram method.
%
% Uses only Lab 04 fft() and our manual Hann window (no pwelch built-in):
%   1. Divide signal into overlapping segments of length segLen.
%   2. Multiply each segment by manual Hann window w[n].
%   3. Compute FFT of length nfft and one-sided power spectral density.
%   4. Average across all segments.

    x = validateSignal(x, 'Welch PSD input');
    if size(x, 2) > 1
        x = mean(x, 2);
    end
    x = x(:);
    fs = validatePositiveScalar(fs, 'fs');
    N = length(x);

    if nargin < 3 || isempty(segLen)
        segLen = min(512, N);
    end
    segLen = min(segLen, N);
    if nargin < 4 || isempty(overlap)
        overlap = manualFloor(segLen / 2);
    end
    overlap = min(overlap, segLen - 1);
    if nargin < 5 || isempty(nfft)
        nfft = max(1024, segLen);
    end
    if manualMod(nfft, 2) ~= 0
        nfft = nfft + 1;
    end

    step = max(1, segLen - overlap);
    w = createWindow('hann', segLen);
    winPower = sum(w .^ 2);

    numSegs = manualFloor((N - segLen) / step) + 1;
    if numSegs < 1
        numSegs = 1;
    end

    halfBins = nfft / 2 + 1;
    psdAcc = zeros(halfBins, 1);

    for k = 1:numSegs
        idxStart = (k - 1) * step + 1;
        idxEnd = idxStart + segLen - 1;
        if idxEnd <= N
            seg = x(idxStart:idxEnd);
        else
            seg = [x(idxStart:N); zeros(idxEnd - N, 1)];
        end
        segWin = seg .* w;
        if length(segWin) < nfft
            segPad = [segWin; zeros(nfft - length(segWin), 1)];
        else
            segPad = segWin(1:nfft);
        end
        Xk = fft(segPad);
        Pxx = (abs(Xk(1:halfBins)) .^ 2) / (fs * winPower);
        if halfBins > 2
            Pxx(2:(halfBins - 1)) = 2 * Pxx(2:(halfBins - 1));
        end
        psdAcc = psdAcc + Pxx;
    end

    psdLin = psdAcc / numSegs;
    psdDb  = 10 * log10(psdLin + 1e-15);
    fHz    = linspace(0, fs / 2, halfBins)';
end

function [Sdb, fHz, tSec] = computeSTFT(x, fs, winLen, hopSize, nfft)
% COMPUTESTFT Manual implementation of Short-Time Fourier Transform (STFT).
%
% Uses only Lab 04 fft() and our manual Hann window (no spectrogram built-in).
    x = validateSignal(x, 'STFT input');
    if size(x, 2) > 1
        x = mean(x, 2);
    end
    x = x(:);
    fs = validatePositiveScalar(fs, 'fs');
    N = length(x);

    if nargin < 3 || isempty(winLen)
        winLen = min(256, N);
    end
    winLen = min(winLen, N);
    if nargin < 4 || isempty(hopSize)
        hopSize = max(1, manualFloor(winLen / 4));
    end
    if nargin < 5 || isempty(nfft)
        nfft = max(512, winLen);
    end
    if manualMod(nfft, 2) ~= 0
        nfft = nfft + 1;
    end

    w = createWindow('hann', winLen);
    winNorm = sum(w) + 1e-12;
    nFrames = manualFloor((N - winLen) / hopSize) + 1;
    if nFrames < 1
        nFrames = 1;
    end

    halfBins = nfft / 2 + 1;
    Sdb = zeros(halfBins, nFrames);
    tSec = zeros(1, nFrames);

    for k = 1:nFrames
        idxStart = (k - 1) * hopSize + 1;
        idxEnd = idxStart + winLen - 1;
        if idxEnd <= N
            frame = x(idxStart:idxEnd);
        else
            frame = [x(idxStart:N); zeros(idxEnd - N, 1)];
        end
        frameWin = frame .* w;
        if length(frameWin) < nfft
            framePad = [frameWin; zeros(nfft - length(frameWin), 1)];
        else
            framePad = frameWin(1:nfft);
        end
        Xk = fft(framePad);
        mag = abs(Xk(1:halfBins)) / winNorm;
        Sdb(:, k) = 20 * log10(mag + 1e-12);
        tSec(k) = (idxStart + winLen / 2 - 1) / fs;
    end

    fHz = linspace(0, fs / 2, halfBins)';
end

function plotSpectrogram(tSec, fHz, Sdb, titleStr, maxFreqHz)
% PLOTSPECTROGRAM Renders a manual STFT spectrogram using imagesc().
    if nargin < 5 || isempty(maxFreqHz)
        maxFreqHz = max(fHz);
    end
    mask = fHz <= maxFreqHz;
    imagesc(tSec, fHz(mask), Sdb(mask, :));
    set(gca, 'YDir', 'normal');
    colorbar;
    xlabel('Time (s)');
    ylabel('Frequency (Hz)');
    title(titleStr);
end
