function main()
    outDir = fullfile(fileparts(mfilename('fullpath')), 'output');
    if ~exist(outDir, 'dir'), mkdir(outDir); end

    while true
        fprintf('\n=== DSP FINAL PROJECT ===\n1. Part I: ECG Denoising\n2. Part II: Speech Equalizer\n3. Run Tests\n4. Exit\n');
        c = str2double(strtrim(input('Select [1-4]: ', 's')));
        if isempty(c) || isnan(c) || c < 1 || c > 4 || c ~= floor_m(c)
            fprintf('Invalid choice.\n'); continue;
        end
        try
            switch c
                case 1, ecgDenoising(struct('interactive', true, 'showPlots', true, 'savePlots', true, 'outputDir', outDir));
                case 2, speechEqualizer(struct('interactive', true, 'showPlots', true, 'savePlots', true, 'saveOutput', true, 'runComparison', true, 'plotAllBands', true, 'outputDir', outDir));
                case 3, runTests();
                case 4, break;
            end
        catch ME
            fprintf('[Error] %s\n', ME.message);
        end
    end
end

function n = floor_m(x)
    u = signalUtilities(); n = u.manualFloor(x);
end
