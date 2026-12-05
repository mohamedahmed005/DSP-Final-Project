========================================================================
MATLAB DSP FINAL PROJECT — FALL 2026
Part I:  ECG Signal Denoising for Telemedicine Applications
Part II: Multi-Band Speech Equalizer for Podcast Enhancement
========================================================================

1. PROJECT OVERVIEW
-------------------
This project implements two complete Digital Signal Processing (DSP)
systems in MATLAB using strictly five source files:

  * Part I  — ECG Signal Denoising (fs = 360 Hz):
    Removes baseline wander (< 0.5 Hz), power-line interference (50 Hz),
    and high-frequency EMG noise (20-150 Hz) while preserving diagnostic
    P-QRS-T cardiac morphology (0.5-100 Hz). Implements and compares three
    3-stage digital filter cascades (HPF + 50 Hz Notch + LPF):
      1) Windowed-Sinc Linear-Phase FIR (Hamming window)
      2) Butterworth IIR (Second-Order Sections)
      3) Chebyshev Type I IIR (Rp = 0.5 dB/stage, Second-Order Sections)

  * Part II — Multi-Band Speech Equalizer (Podcast Enhancement):
    Supports 8 speech-optimized preset bands (0-200 Hz up to 10-20 kHz)
    and 4-12 validated custom bands (0 Hz to 20 kHz). Supports FIR windows
    (Hamming, Hann, Blackman) and IIR prototypes (Butterworth, Chebyshev
    Type I, Chebyshev Type II), gain conversion via A = 10^(G/20),
    time-domain recombination, per-band analysis, FIR vs. IIR comparison,
    and actual 4x upsampling and 0.5x downsampling with anti-imaging and
    anti-aliasing filtering.

2. PROJECT FOLDER STRUCTURE
---------------------------
DSP_Final_Project/
├── main.m                  Interactive entry point and project menu
├── ecgDenoising.m          Complete Part I implementation & local helpers
├── speechEqualizer.m       Complete Part II implementation & local helpers
├── signalUtilities.m       Shared manual DSP algorithms & validation helpers
├── runTests.m              Automated unit, edge-case & integration tests
├── data/
│   ├── ECG/
│   │   ├── demo_ecg_360hz.mat   Labeled synthetic demonstration ECG (360 Hz)
│   │   └── demo_ecg_360hz.csv   CSV copy of the same demo ECG dataset
│   └── Audio/
│       └── demo_podcast_speech.wav  Labeled synthetic speech-like demo WAV (44.1 kHz)
├── output/                 Generated figures, coefficients & processed WAVs
├── report/
│   └── DSP_Final_Project_Report.pdf  Complete 24-section technical report
└── README.txt              This instruction file

3. MATLAB VERSION & TOOLBOX REQUIREMENTS
----------------------------------------
- Recommended MATLAB Version: R2018b or newer (uses audioread, audiowrite,
  readmatrix, isfile, isfolder, and sgtitle with graceful fallback).
- Required Toolbox: Signal Processing Toolbox ONLY for lab-sheet functions
  covered in Labs 00, 03, and 04:
    * freqz, zplane, zp2sos, zp2tf (Lab 03)
    * upsample, downsample, resample (Lab 00 & Lab 04)
- Strictly Restricted Mathematical/DSP Compliance:
  No unlisted built-in DSP or math functions are used anywhere in the code.
  All of the following are implemented manually inside signalUtilities.m:
    * Hamming, Hann (Hanning), and Blackman windows
    * Windowed-sinc FIR LPF, HPF, BPF, and Notch/BSF filters
    * Butterworth, Chebyshev Type I, and Chebyshev Type II IIR filters
      (analytical analog prototypes -> pre-warping -> analog frequency
      transformations -> bilinear transform)
    * Impulse and step responses (via Lab 02/03 filter())
    * Welch Power Spectral Density (via Lab 04 fft() + manual Hann window)
    * STFT Spectrogram (via Lab 04 fft() + manual Hann window)
    * Phase unwrapping, SNR calculation, and elementary math helpers
      (manualFloor, manualCeil, manualRound, manualMod, manualSqrt,
      manualImag, manualConj, manualProd)

4. HOW TO RUN THE PROJECT
-------------------------
Step 1: Extract DSP_Final_Project.zip to a local folder.
Step 2: Open MATLAB and change the Current Folder to:
            DSP_Final_Project/
Step 3: Start the interactive menu by running:
            >> main
Step 4: Select from the menu:
        [1] Run Part I — ECG Signal Denoising
            - Choose option 1 to use data/ECG/demo_ecg_360hz.mat,
              option 2 to load your own .mat/.csv/.txt ECG file, or
              option 3 to generate a fresh synthetic 360 Hz ECG.
        [2] Run Part II — Multi-Band Speech Equalizer
            - Press Enter to use data/Audio/demo_podcast_speech.wav or
              type the path to your own .wav file.
            - Select Preset Mode (8 bands) or Custom Mode (4-12 bands).
            - Enter gains in dB, choose FIR or IIR + subtype + order,
              and specify the output sampling rate.
            - Automatically runs FIR vs. IIR comparison and 4x / 0.5x
              resampling demonstrations.
        [3] Run Automated Test Suite (or run `>> runTests` directly)
            - Verifies folder layout, manual DSP functions, Part I ECG
              filters, Part II preset/custom bands, gain math, resampling
              lengths/anti-aliasing/anti-imaging, and error handling.
        [4] Exit

5. WHERE TO PLACE YOUR OWN INPUT DATA
-------------------------------------
- ECG Data: Place custom .mat (variables ecg_noisy or ecg, optional fs and
  ecg_clean), .csv, or .txt files inside:
      DSP_Final_Project/data/ECG/
- Audio Data: Place custom speech/podcast .wav files inside:
      DSP_Final_Project/data/Audio/

6. WHERE GENERATED RESULTS ARE SAVED
------------------------------------
All plots (.png), saved ECG coefficients (ecg_filter_coefficients.mat),
and equalized/resampled audio files (.wav) are automatically saved into:
    DSP_Final_Project/output/
Automated test artifacts are isolated inside:
    DSP_Final_Project/output/test_artifacts/

7. ASSUMPTIONS, LIMITATIONS & EXECUTION DISCLOSURE
--------------------------------------------------
1. Demonstration Datasets: No external clinical MIT-BIH ECG files or
   recorded podcast WAVs were supplied during packaging. Both included
   datasets (demo_ecg_360hz.mat/.csv and demo_podcast_speech.wav) are
   clearly labeled synthetic demonstration signals designed to exhibit
   all required spectral characteristics.
2. Live MATLAB Execution Notice: A live MATLAB desktop runtime was not
   available inside the packaging environment. Every DSP equation, filter
   coefficient routine, SNR metric, Welch PSD, STFT, and resampling path
   was numerically verified against an exact independent double-precision
   reference implementation, and all five .m files underwent static syntax
   and function-compliance auditing. Please run `runTests` and `main` on
   your local MATLAB installation to confirm native runtime execution and
   generate native MATLAB figures.
3. In-Band EMG Overlap: Muscle noise between 20-90 Hz spectrally overlaps
   QRS complexes; linear LTI filters cannot fully remove in-band EMG
   without attenuating QRS sharpness.
