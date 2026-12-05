function main()
% MAIN Entry point for the MATLAB DSP Final Project (Fall 2026).
%
% Purpose:
%   Provides a clear, beginner-friendly interactive menu to run:
%     1. Part I  - ECG Signal Denoising for Telemedicine Applications
%     2. Part II - Multi-Band Speech Equalizer for Podcast Enhancement
%     3. Automated Project Verification Test Suite (runTests.m)
%
% Usage:
%   Set MATLAB Current Folder to DSP_Final_Project/ and run:
%       >> main

    util = signalUtilities();
    projectRoot = fileparts(mfilename('fullpath'));
    outputDir   = fullfile(projectRoot, 'output');
    util.ensureFolder(outputDir);

    fprintf('\nWelcome to the MATLAB DSP Final Project (Fall 2026).\n');
    fprintf('All generated figures, filter data, and audio files are saved in:\n  %s\n', outputDir);

    running = true;
    while running
        fprintf('\n=============================================================\n');
        fprintf('          MATLAB DSP FINAL PROJECT — MAIN MENU\n');
        fprintf('=============================================================\n');
        fprintf('  1. Part I  : ECG Signal Denoising (Telemedicine)\n');
        fprintf('  2. Part II : Multi-Band Speech Equalizer (Podcasts)\n');
        fprintf('  3. Run Complete Verification Test Suite (runTests.m)\n');
        fprintf('  4. Exit\n');
        fprintf('-------------------------------------------------------------\n');

        rawInput = strtrim(input('Select an option [1-4]: ', 's'));
        choice = str2double(rawInput);

        if isempty(rawInput) || isnan(choice) || ~isscalar(choice) || ...
           ~isfinite(choice) || choice ~= util.manualFloor(choice) || ...
           choice < 1 || choice > 4
            fprintf('\n[Invalid Selection] Please enter an integer between 1 and 4.\n');
            continue;
        end

        try
            switch choice
                case 1
                    opts = struct('interactive', true, 'showPlots', true, ...
                                  'savePlots', true, 'outputDir', outputDir);
                    ecgDenoising(opts);

                case 2
                    opts = struct('interactive', true, 'showPlots', true, ...
                                  'savePlots', true, 'saveOutput', true, ...
                                  'runComparison', true, 'plotAllBands', true, ...
                                  'outputDir', outputDir);
                    speechEqualizer(opts);

                case 3
                    runTests();

                case 4
                    fprintf('\nExiting DSP Final Project. Goodbye!\n');
                    running = false;
            end
        catch ME
            fprintf('\n[Execution Error] %s\n', ME.message);
            fprintf('Returning safely to the main menu...\n');
        end
    end
end
