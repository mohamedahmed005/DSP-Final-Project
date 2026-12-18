function util = signalUtilities()
    util.manualFloor   = @manualFloor;
    util.manualCeil    = @manualCeil;
    util.manualRound   = @manualRound;
    util.manualMod     = @manualMod;
    util.manualSqrt    = @(x) x .^ 0.5;
    util.manualProd    = @manualProd;
    util.manualUnwrap  = @manualUnwrap;
    util.ensureFolder  = @(p) ensureFolder(p);
    util.createWindow  = @createWindow;
    util.designFIRWindow  = @designFIRWindow;
    util.designIIRFilter  = @designIIRFilter;
    util.cascadeIIRStages = @cascadeIIRStages;
    util.applyFilter      = @applyFilter;
    util.computeFilterResponses = @computeFilterResponses;
    util.plotFilterAnalysis     = @plotFilterAnalysis;
    util.computeWelchPSD        = @computeWelchPSD;
    util.computeSTFT            = @computeSTFT;
end

function n = manualFloor(x)
    if x == 0, n = 0; return; end
    if x > 0
        s = 1; while s * 2 <= x, s = s * 2; end
        n = 0;
        while s >= 1
            if n + s <= x, n = n + s; end
            s = s / 2;
        end
    else
        f = manualFloor(-x);
        if f == -x, n = -f; else, n = -(f + 1); end
    end
end

function n = manualCeil(x), n = -manualFloor(-x); end
function n = manualRound(x)
    if x >= 0, n = manualFloor(x + 0.5); else, n = manualCeil(x - 0.5); end
end
function r = manualMod(a, b), r = a - b * manualFloor(a / b); end

function p = manualProd(v)
    p = 1;
    for k = 1:length(v), p = p * v(k); end
end

function u = manualUnwrap(ph)
    u = ph; off = 0;
    for k = 2:length(ph)
        d = ph(k) - ph(k - 1);
        while d > pi,  off = off - 2*pi; d = d - 2*pi; end
        while d < -pi, off = off + 2*pi; d = d + 2*pi; end
        u(k) = ph(k) + off;
    end
end

function ensureFolder(p)
    if ~exist(p, 'dir'), mkdir(p); end
end

function w = createWindow(winType, L)
    if L == 1, w = 1; return; end
    n = (0:(L - 1))';
    switch lower(strtrim(char(winType)))
        case 'hamming',          w = 0.54 - 0.46 * cos(2 * pi * n / (L - 1));
        case {'hann','hanning'}, w = 0.50 - 0.50 * cos(2 * pi * n / (L - 1));
        case 'blackman',         w = 0.42 - 0.50 * cos(2 * pi * n / (L - 1)) + 0.08 * cos(4 * pi * n / (L - 1));
        otherwise, error('Unsupported window: %s', winType);
    end
end

function hd = idealLP(wc, N)
    m = (0:N) - N / 2;
    hd = zeros(1, N + 1);
    for k = 1:(N + 1)
        if abs(m(k)) < 1e-12, hd(k) = wc / pi;
        else, hd(k) = sin(wc * m(k)) / (pi * m(k)); end
    end
end

function flt = designFIRWindow(N, fc, fs, fType, winType, doNorm)
    if nargin < 6, doNorm = true; end
    nyq = fs / 2;
    if manualMod(N, 2) ~= 0, N = N + 1; end
    w = createWindow(winType, N + 1)';
    mid = N / 2 + 1;
    ft = lower(strtrim(char(fType)));

    if strcmp(ft, 'low')
        if fc <= 0 || fc >= nyq, error('Invalid cutoff'); end
        b = idealLP(2*pi*fc/fs, N) .* w;
        if doNorm && abs(sum(b)) > 1e-12, b = b / sum(b); end
    elseif strcmp(ft, 'high')
        if fc <= 0 || fc >= nyq, error('Invalid cutoff'); end
        hd = -idealLP(2*pi*fc/fs, N); hd(mid) = hd(mid) + 1;
        b = hd .* w;
        if doNorm
            g = abs(sum(b .* cos(pi * (0:N))));
            if g > 1e-12, b = b / g; end
        end
    elseif strcmp(ft, 'bandpass')
        if length(fc) ~= 2 || fc(1) <= 0 || fc(2) >= nyq || fc(1) >= fc(2), error('Invalid band'); end
        wc1 = 2*pi*fc(1)/fs; wc2 = 2*pi*fc(2)/fs;
        b = (idealLP(wc2, N) - idealLP(wc1, N)) .* w;
        if doNorm
            H0 = abs(sum(b .* exp(-1i * 0.5*(wc1+wc2) * (0:N))));
            if H0 > 1e-12, b = b / H0; end
        end
    elseif any(strcmp(ft, {'stop','bandstop','notch'}))
        if length(fc) ~= 2 || fc(1) <= 0 || fc(2) >= nyq || fc(1) >= fc(2), error('Invalid band'); end
        hd = idealLP(2*pi*fc(1)/fs, N) - idealLP(2*pi*fc(2)/fs, N); hd(mid) = hd(mid) + 1;
        b = hd .* w;
        if doNorm && abs(sum(b)) > 1e-12, b = b / sum(b); end
    else
        error('Invalid filterType');
    end

    flt = struct('b', b, 'a', 1, 'sos', [], 'g', 1, 'z', [], 'p', zeros(N,1), ...
        'k', b(1), 'order', N, 'isIIR', false, 'method', ['FIR (' char(winType) ')'], ...
        'filterType', ft, 'cutoffHz', fc, 'fs', fs);
end

function flt = designIIRFilter(proto, N, fc, fs, fType, Rp, Rs)
    if nargin < 6 || isempty(Rp), Rp = 0.5; end
    if nargin < 7 || isempty(Rs), Rs = 40; end
    nyq = fs / 2;
    kIdx = (1:N)';

    switch lower(strtrim(char(proto)))
        case {'butter','butterworth'}
            pa = exp(1i * pi * (2*kIdx + N - 1) / (2*N)); za = []; ka = 1;
            lbl = 'IIR Butterworth';
        case {'cheby1','chebyshev1'}
            ep = (10^(Rp/10) - 1)^0.5; mu = asinh(1/ep) / N;
            th = pi * (2*kIdx - 1) / (2*N);
            pa = -sinh(mu)*sin(th) + 1i*cosh(mu)*cos(th); za = [];
            ka = real(manualProd(-pa));
            if manualMod(N, 2) == 0, ka = ka / ((1 + ep^2)^0.5); end
            lbl = sprintf('IIR Chebyshev I (Rp=%.2g dB)', Rp);
        case {'cheby2','chebyshev2'}
            ep = 1 / ((10^(Rs/10) - 1)^0.5); mu = asinh(1/ep) / N;
            th = pi * (2*kIdx - 1) / (2*N);
            pa = 1 ./ (-sinh(mu)*sin(th) + 1i*cosh(mu)*cos(th));
            za = [];
            for k = 1:N
                cv = cos(pi*(2*k - 1)/(2*N));
                if abs(cv) > 1e-12, za(end+1, 1) = 1i / cv; end
            end
            if isempty(za), ka = real(manualProd(-pa)); else, ka = real(manualProd(-pa)/manualProd(-za)); end
            lbl = sprintf('IIR Chebyshev II (Rs=%.2g dB)', Rs);
        otherwise, error('Unsupported IIR prototype');
    end

    Na = length(pa); Ma = length(za);
    ft = lower(strtrim(char(fType)));
    if strcmp(ft, 'low')
        if fc <= 0 || fc >= nyq, error('Invalid cutoff'); end
        wa = 2 * tan(pi * fc / fs);
        zt = za * wa; pt = pa * wa; kt = ka * wa^(Na - Ma);
    elseif strcmp(ft, 'high')
        if fc <= 0 || fc >= nyq, error('Invalid cutoff'); end
        wa = 2 * tan(pi * fc / fs);
        pt = wa ./ pa;
        if Ma > 0, zt = [wa ./ za; zeros(Na-Ma,1)]; np = manualProd(-za);
        else, zt = zeros(Na,1); np = 1; end
        kt = real(ka * np / manualProd(-pa));
    elseif strcmp(ft, 'bandpass')
        if length(fc) ~= 2 || fc(1) <= 0 || fc(2) >= nyq || fc(1) >= fc(2), error('Invalid band'); end
        w1 = 2*tan(pi*fc(1)/fs); w2 = 2*tan(pi*fc(2)/fs); Bw = w2 - w1; w0 = (w1*w2)^0.5;
        pt = zeros(2*Na, 1);
        for k = 1:Na
            bt = pa(k)*Bw/2; d = (bt^2 - w0^2)^0.5;
            pt(2*k-1) = bt + d; pt(2*k) = bt - d;
        end
        zt = zeros(2*Ma + (Na - Ma), 1);
        for k = 1:Ma
            bt = za(k)*Bw/2; d = (bt^2 - w0^2)^0.5;
            zt(2*k-1) = bt + d; zt(2*k) = bt - d;
        end
        kt = ka * Bw^(Na - Ma);
    elseif any(strcmp(ft, {'stop','bandstop','notch'}))
        if length(fc) ~= 2 || fc(1) <= 0 || fc(2) >= nyq || fc(1) >= fc(2), error('Invalid band'); end
        w1 = 2*tan(pi*fc(1)/fs); w2 = 2*tan(pi*fc(2)/fs); Bw = w2 - w1; w0 = (w1*w2)^0.5;
        pt = zeros(2*Na, 1);
        for k = 1:Na
            bt = Bw/(2*pa(k)); d = (bt^2 - w0^2)^0.5;
            pt(2*k-1) = bt + d; pt(2*k) = bt - d;
        end
        zt = zeros(2*Na, 1); pos = 1;
        for k = 1:Ma
            bt = Bw/(2*za(k)); d = (bt^2 - w0^2)^0.5;
            zt(pos) = bt + d; zt(pos+1) = bt - d; pos = pos + 2;
        end
        for k = 1:(Na - Ma)
            zt(pos) = 1i*w0; zt(pos+1) = -1i*w0; pos = pos + 2;
        end
        np = 1; if Ma > 0, np = manualProd(-za); end
        kt = real(ka * np / manualProd(-pa));
    else
        error('Invalid filterType');
    end

    c = 2; Nt = length(pt); Mt = length(zt);
    pd = (c + pt) ./ (c - pt);
    if Mt > 0, zd = [(c + zt)./(c - zt); -ones(Nt-Mt,1)]; nb = manualProd(c - zt);
    else, zd = -ones(Nt,1); nb = 1; end
    kd = real(kt * nb / manualProd(c - pt));

    [sos, g] = zp2sos(zd, pd, kd);
    [b, a]   = zp2tf(zd, pd, kd);
    flt = struct('b', real(b), 'a', real(a), 'sos', sos, 'g', g, 'z', zd, 'p', pd, ...
        'k', kd, 'order', length(pd), 'isIIR', true, 'method', lbl, ...
        'filterType', ft, 'cutoffHz', fc, 'fs', fs);
end

function comb = cascadeIIRStages(stages, lbl)
    sos = []; g = 1; z = []; p = []; k = 1; b = 1; a = 1;
    for i = 1:length(stages)
        s = stages{i};
        sos = [sos; s.sos]; g = g * s.g;
        z = [z; s.z(:)]; p = [p; s.p(:)]; k = k * s.k;
        b = conv(b, s.b); a = conv(a, s.a);
    end
    comb = struct('b', real(b), 'a', real(a), 'sos', sos, 'g', g, 'z', z, 'p', p, ...
        'k', k, 'order', length(p), 'isIIR', true, 'method', lbl, ...
        'filterType', 'cascaded', 'cutoffHz', [], 'fs', stages{1}.fs);
end

function y = applyFilter(flt, x)
    if isvector(x), x = x(:); end
    y = zeros(size(x));
    for ch = 1:size(x, 2)
        tmp = double(x(:, ch));
        if flt.isIIR && ~isempty(flt.sos)
            for s = 1:size(flt.sos, 1)
                tmp = filter(flt.sos(s, 1:3), flt.sos(s, 4:6), tmp);
            end
            y(:, ch) = flt.g * tmp;
        else
            y(:, ch) = filter(flt.b, flt.a, tmp);
        end
    end
end

function resp = computeFilterResponses(flt, nPts, impLen)
    if nargin < 2 || isempty(nPts), nPts = 2048; end
    if nargin < 3 || isempty(impLen)
        if flt.isIIR, impLen = 200; else, impLen = max(128, flt.order + 40); end
    end
    w = linspace(0, pi, nPts);
    if flt.isIIR && ~isempty(flt.sos)
        H = flt.g * ones(1, nPts);
        for s = 1:size(flt.sos, 1)
            Hs = freqz(flt.sos(s,1:3), flt.sos(s,4:6), w);
            H = H .* Hs(:).';
        end
    else
        H = freqz(flt.b, flt.a, w); H = H(:).';
    end
    resp = struct('fHz', (w/(2*pi))*flt.fs, 'H', H, 'magLin', abs(H), ...
        'magDb', 20*log10(abs(H) + 1e-12), 'phaseDeg', manualUnwrap(angle(H))*180/pi, ...
        'nIdx', (0:(impLen-1))', 'hImp', applyFilter(flt, [1; zeros(impLen-1,1)]), ...
        'sStep', applyFilter(flt, ones(impLen,1)), 'order', flt.order, 'z', flt.z, 'p', flt.p);
end

function figH = plotFilterAnalysis(flt, resp, figTitle, savePath)
    figH = figure('Name', figTitle, 'Color', 'w');
    subplot(2,3,1); plot(resp.fHz, resp.magDb); ylim([-100 10]); title(sprintf('Mag dB (N=%d)', resp.order)); xlabel('Hz'); ylabel('dB');
    subplot(2,3,2); plot(resp.fHz, resp.magLin); title('Mag Linear'); xlabel('Hz');
    subplot(2,3,3); plot(resp.fHz, resp.phaseDeg); title('Phase (deg)'); xlabel('Hz');
    subplot(2,3,4); stem(resp.nIdx, resp.hImp); title('Impulse'); xlabel('n');
    subplot(2,3,5); plot(resp.nIdx, resp.sStep); title('Step'); xlabel('n');
    subplot(2,3,6);
    if flt.isIIR && ~isempty(flt.p), zplane(flt.z(:), flt.p(:));
    elseif length(flt.b) <= 220, zplane(flt.b, flt.a);
    else
        th = linspace(0, 2*pi, 360); plot(cos(th), sin(th), 'k--'); hold on; plot(0, 0, 'rx'); hold off;
    end
    title('Pole-Zero');
    if nargin >= 4 && ~isempty(savePath), print(figH, savePath, '-dpng'); end
end

function [fHz, psdLin, psdDb] = computeWelchPSD(x, fs, segLen, overlap, nfft)
    if size(x, 2) > 1, x = mean(x, 2); end
    x = x(:); N = length(x);
    segLen = min(segLen, N); overlap = min(overlap, segLen - 1);
    if manualMod(nfft, 2) ~= 0, nfft = nfft + 1; end
    step = max(1, segLen - overlap);
    w = createWindow('hann', segLen); wPow = sum(w .^ 2);
    nSeg = max(1, manualFloor((N - segLen) / step) + 1);
    hBins = nfft / 2 + 1; acc = zeros(hBins, 1);
    for k = 1:nSeg
        i1 = (k - 1)*step + 1; i2 = i1 + segLen - 1;
        if i2 <= N, seg = x(i1:i2); else, seg = [x(i1:N); zeros(i2-N,1)]; end
        sw = seg .* w;
        if length(sw) < nfft, sp = [sw; zeros(nfft-length(sw),1)]; else, sp = sw(1:nfft); end
        P = (abs(fft(sp)).^2) / (fs * wPow); P = P(1:hBins);
        if hBins > 2, P(2:hBins-1) = 2 * P(2:hBins-1); end
        acc = acc + P;
    end
    psdLin = acc / nSeg;
    psdDb  = 10 * log10(psdLin + 1e-15);
    fHz    = linspace(0, fs/2, hBins)';
end

function [Sdb, fHz, tSec] = computeSTFT(x, fs, winLen, hop, nfft)
    if size(x, 2) > 1, x = mean(x, 2); end
    x = x(:); N = length(x); winLen = min(winLen, N);
    if manualMod(nfft, 2) ~= 0, nfft = nfft + 1; end
    w = createWindow('hann', winLen); wNorm = sum(w) + 1e-12;
    nFr = max(1, manualFloor((N - winLen) / hop) + 1);
    hBins = nfft / 2 + 1; Sdb = zeros(hBins, nFr); tSec = zeros(1, nFr);
    for k = 1:nFr
        i1 = (k - 1)*hop + 1; i2 = i1 + winLen - 1;
        if i2 <= N, fr = x(i1:i2); else, fr = [x(i1:N); zeros(i2-N,1)]; end
        fw = fr .* w;
        if length(fw) < nfft, fp = [fw; zeros(nfft-length(fw),1)]; else, fp = fw(1:nfft); end
        X = fft(fp); Sdb(:, k) = 20 * log10(abs(X(1:hBins)) / wNorm + 1e-12);
        tSec(k) = (i1 + winLen/2 - 1) / fs;
    end
    fHz = linspace(0, fs/2, hBins)';
end
