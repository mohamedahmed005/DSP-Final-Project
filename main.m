function main()

    % Get project output directory
    projectRoot = fileparts(mfilename('fullpath'));
    outDir = fullfile(projectRoot, 'output');

    % Create output folder if it does not exist
    if ~exist(outDir, 'dir')
        mkdir(outDir);
    end

    clc;

    fprintf('\n');
    fprintf('====================================================\n');
    fprintf('              DSP FINAL PROJECT\n');
    fprintf('       Digital Signal Processing Application\n');
    fprintf('====================================================\n');

    fprintf('\nWelcome to the DSP Final Project!\n');
    fprintf('This application contains two main parts:\n');
    fprintf('  1. ECG Signal Denoising\n');
    fprintf('  2. Speech Audio Equalizer\n');
    fprintf('  3. Automated Project Tests\n');

    fprintf('\nAll generated results will be saved in:\n');
    fprintf('  %s\n', outDir);

    while true

        % Display main menu
        fprintf('\n');
        fprintf('====================================================\n');
        fprintf('                    MAIN MENU\n');
        fprintf('====================================================\n');

        fprintf('\n');
        fprintf('  [1] ECG Signal Denoising\n');
        fprintf('      Remove noise from ECG signals using FIR and IIR filters.\n');

        fprintf('\n');
        fprintf('  [2] Speech Audio Equalizer\n');
        fprintf('      Adjust audio frequency bands using different filters.\n');

        fprintf('\n');
        fprintf('  [3] Run Automated Tests\n');
        fprintf('      Check project functions and integration.\n');

        fprintf('\n');
        fprintf('  [4] Exit\n');
        fprintf('      Close the application.\n');

        fprintf('\n----------------------------------------------------\n');

        % Get user choice
        choiceText = input('Enter your choice [1-4]: ', 's');
        c = str2double(strtrim(choiceText));

        % Validate user input
        if isempty(choiceText) || isnan(c) || ...
                c < 1 || c > 4 || c ~= floor_m(c)

            fprintf('\n[Warning] Invalid choice.\n');
            fprintf('Please enter a whole number from 1 to 4.\n');
            continue;
        end

        try

            switch c

                % ==========================================
                % OPTION 1: ECG DENOISING
                % ==========================================
                case 1

                    fprintf('\n');
                    fprintf('====================================================\n');
                    fprintf('             PART I: ECG DENOISING\n');
                    fprintf('====================================================\n');

                    fprintf('\nThis part processes an ECG signal and reduces noise.\n');

                    fprintf('\nAvailable filter approaches:\n');
                    fprintf('  - FIR Hamming Window Filter\n');
                    fprintf('  - Butterworth IIR Filter\n');
                    fprintf('  - Chebyshev Type I IIR Filter\n');

                    fprintf('\nWhat will happen:\n');
                    fprintf('  1. Load an ECG signal or generate a synthetic signal.\n');
                    fprintf('  2. Add or process noise components.\n');
                    fprintf('  3. Design and apply the filters.\n');
                    fprintf('  4. Evaluate the filtering performance.\n');
                    fprintf('  5. Display and save analysis plots and results.\n');

                    fprintf('\nStarting ECG Denoising...\n');
                    fprintf('----------------------------------------------------\n');

                    ecgDenoising(struct( ...
                        'interactive', true, ...
                        'showPlots', true, ...
                        'savePlots', true, ...
                        'outputDir', outDir));

                    fprintf('\n[Success] ECG Denoising finished.\n');
                    fprintf('Check the output folder for generated results.\n');


                % ==========================================
                % OPTION 2: SPEECH EQUALIZER
                % ==========================================
                case 2

                    fprintf('\n');
                    fprintf('====================================================\n');
                    fprintf('           PART II: SPEECH EQUALIZER\n');
                    fprintf('====================================================\n');

                    fprintf('\nThis part allows you to modify the frequency content\n');
                    fprintf('of an audio signal using a multi-band equalizer.\n');

                    fprintf('\nAvailable features:\n');
                    fprintf('  - Preset or Custom Frequency Bands\n');
                    fprintf('  - FIR or IIR Filter Design\n');
                    fprintf('  - Different Filter Types and Windows\n');
                    fprintf('  - Audio Resampling\n');
                    fprintf('  - Frequency Response and Spectral Analysis\n');

                    fprintf('\nBefore starting:\n');
                    fprintf('  1. Make sure your audio file exists in the project.\n');
                    fprintf('  2. Follow the interactive instructions.\n');
                    fprintf('  3. Select your equalizer settings and frequency gains.\n');
                    fprintf('  4. The processed audio can be saved and played.\n');

                    fprintf('\nStarting Speech Equalizer...\n');
                    fprintf('----------------------------------------------------\n');

                    speechEqualizer(struct( ...
                        'interactive', true, ...
                        'showPlots', true, ...
                        'savePlots', true, ...
                        'saveOutput', true, ...
                        'playAudio', true, ...
                        'runComparison', true, ...
                        'plotAllBands', true, ...
                        'outputDir', outDir));

                    fprintf('\n[Success] Speech Equalizer finished.\n');
                    fprintf('Check the output folder for the processed audio and plots.\n');


                % ==========================================
                % OPTION 3: AUTOMATED TESTS
                % ==========================================
                case 3

                    fprintf('\n');
                    fprintf('====================================================\n');
                    fprintf('              AUTOMATED TEST SUITE\n');
                    fprintf('====================================================\n');

                    fprintf('\nThe test suite checks the main project components:\n');
                    fprintf('  1. Project Structure and Required Files\n');
                    fprintf('  2. Manual Math and Window Functions\n');
                    fprintf('  3. FIR and IIR Filter Design\n');
                    fprintf('  4. ECG Denoising\n');
                    fprintf('  5. Speech Equalizer Preset and Filter Modes\n');
                    fprintf('  6. Custom Bands and Invalid Inputs\n');
                    fprintf('  7. Audio Resampling and Aliasing\n');
                    fprintf('  8. Main Integration and Required Assets\n');
                    fprintf('  9. Long Sirens Audio Processing\n');

                    fprintf('\nPlease wait while the tests are running...\n');
                    fprintf('----------------------------------------------------\n');

                    runTests();

                    fprintf('\nTest execution completed.\n');
                    fprintf('Review the test summary above for PASS or FAIL results.\n');


                % ==========================================
                % OPTION 4: EXIT
                % ==========================================
                case 4

                    fprintf('\n');
                    fprintf('====================================================\n');
                    fprintf('       Thank you for using the DSP Project!\n');
                    fprintf('                 Goodbye!\n');
                    fprintf('====================================================\n');

                    break;

            end

        catch ME

            fprintf('\n');
            fprintf('====================================================\n');
            fprintf('                  EXECUTION ERROR\n');
            fprintf('====================================================\n');

            fprintf('\nAn error occurred while running the selected operation.\n');
            fprintf('Error message:\n%s\n', ME.message);

            fprintf('\nPlease check the input files and project configuration.\n');

        end

        % Return to menu after completing an operation
        fprintf('\n----------------------------------------------------\n');
        input('Press Enter to return to the Main Menu...', 's');

    end

end


% Helper function for integer validation
function n = floor_m(x)

    u = signalUtilities();
    n = u.manualFloor(x);

endfunction main()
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
