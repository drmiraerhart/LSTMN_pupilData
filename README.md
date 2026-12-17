# LSTM model for MicroSleep Prediction

This repository contains the code to train and test a machine learning model based on a Long Short-Term Memory architecture for Microsleep (MS) prediction with pupillometric data.

The approach is inspired by the [Classify ECG Signals Using Long Short-Term Memory Networks](https://es.mathworks.com/help/signal/ug/classify-ecg-signals-using-long-short-term-memory-networks.html) MATLAB tutorial.

Pupillometric data have been recorded during approx. 6.30 min resting-state functional neuroimaging scans in a cohort of transdiagnostic psychiatric patients and healthy controls ([Brückl et al., 2020](https://link.springer.com/article/10.1186/s12888-020-02541-z)).

This analysis aims to validate the previous training/testing results obtained from using a Long Short-Term Memory Network (LSTMN) for the prediction of MS. The input is the pupillometric time series, where an MS is defined as a time period of 10 s, 5 s, 3 s or 1 s during which pupil size is very small or equal to 0.

Moreover, the performance of this architecture in the prediction of MS will be tested and compared between two preprocessing strategies: either with a minimal preprocessing approach or on the filtered timeseries.

## More Information

Current manteiner: Dr. Mira Erhart

Authors: Iraïs Garcés de Marcilla Lappin & Dr. Mira Erhart

Last update: 17.12.2026

Note: This project is under current development. Scripts and functions will be changed and optimized constantly.
Data availability: The data is not publicly available. 

## Folder structure

```
└── .../lstmn_ms
     ├── preprocessing (necessary functions to preprocess pupillometric time series and create the MATLAB structures needed for training of the LSTMN models)
     |    ├── +pupil
     |    |    └── ...
     |    ├── preproc_main.m (preprocess resting state pupil information to extract pupillometric time series)
     |    ├── segmentation.m (creates a control and MS dataset)
     |    └── subject.mat (base MATLAB structure to read the information from resting state files)
     ├── training
     |    ├── LSTMN_rnd_test.m (script to test trained models with random data)
     |    ├── run_lstm_microsleep.m (loads, trains and tests the LSTMN with pupillometric data and generates a BestModel and an EnsembleModel)
     |    ├── loadSequenceDataset.m (loads one day of preprocessed data, balances the classes and cuts the sequences)
     |    ├── trainLSTMN.m (trains the BiLSTM networks in a 5-fold cross-validation)
     |    └── testLSTMN.m (tests the ensemble and the best model and prints the performance metrics)
     ├── install_toolboxes.m (run this to identify which toolboxes are needed for this pipeline)
     └── README.md
```

`run_lstm_microsleep.m`, `loadSequenceDataset.m`, `trainLSTMN.m` and `testLSTMN.m` must be in the same folder.

## Libraries & Functions needed

The pipeline has been built under MATLAB R2025b. The following MATLAB toolboxes are required:

- Deep Learning Toolbox
- Signal Processing Toolbox
- Statistics and Machine Learning Toolbox
- Bioinformatics Toolbox

You can check whether all necessary toolboxes are installed or which ones are missing by running `install_toolboxes.m`.

## How to run

1. Adapt the data paths: `datapath` in `preproc_main.m`, and `cfg.baseDataDir` and `cfg.outDir` in `run_lstm_microsleep.m`.
2. Run `preproc_main.m` with `day = 1` (training set) and the desired `ver`; repeat with `day = 2` (test set).
3. Run `run_lstm_microsleep.m` with `cfg.ver`, `cfg.sec` and `cfg.blinks` matching the preprocessing run.
4. The trained models and the test results are written to `./training/TrainedModels/<ver>/s<sec>_<blinks>`.

## Analysis pipeline

1. Preprocessing

   `preproc_main.m` -> expects raw .asc files as inputs for extraction and preprocessing of pupil traces; the script will generate a MATLAB structure for all subjects in the datapath directory (`ts_int` and `ts_blink`, saved as `ts_int.mat` and `ts_blink.mat` in `.../pupil_raw/DayN/pupildil/<ver>/day_N`). The files must be named `sub-<id>_task-rest_run-<day>_bold.asc`; the subject ID is read from characters 5-11 of the file name. The extraction is called with 155 of 162 scans and TR = 2500 ms (`NrScans`, `Tot_Scan`, `TR` under `experimental settings`). **Important Note** The data have been recorded at 250 Hz and downsampled to 10 Hz. This can be adjusted under `experimental settings` in the script. Subjects with more than 50 % missing samples were excluded. Blink periods (zero samples) were either interpolated with the mean of the 0.1 s before and after each blink or left in place and masked (samples at or below mean − 1 SD set to zero).

   Following these basic steps three different preprocessing versions are possible (provided as a string: "min_preproc", "filtered", "rnd"). The version is selected with `ver` at the top of the script:

   - `min_preproc`: the least processing. Both series are only downsampled, and `ts_int` is blink-interpolated. There is no filtering and no extra blink masking.
   - `filtered`: `min_preproc` plus a 0.1 Hz low-pass filter on both series, with 10 samples mirrored onto each end to limit edge effects. In `ts_blink`, every sample at or below mean − 1 SD is set to zero after filtering.
   - `rnd`: a control condition. `ts_int` is the same as in `min_preproc`, but `ts_blink` is replaced by Gaussian noise of the same length (random integer mean and SD). The original values are put back at the blink-mask positions. If the model still detects microsleeps from this, it is relying on blink-related information rather than on pupil dynamics.

   `segmentation.m` -> is called from within `preproc_main`; the function generates control and MS MATLAB structures for training/testing the LSTMN at 4 different MS thresholds (1, 3, 5 and 10 seconds). They are saved as `control_set.mat` and `microsleep_set.mat` in the same folder (fields `cnt.s<sec>.<blink|int>` and `ms.s<sec>.<blink|int>`).

2. Training

   2.1. `run_lstm_microsleep.m` -> first, loads the output from the previously preprocessed and segmented pupil data. Second, balances the classes by randomly drawing rows from both sets down to the size of the smaller one. Each example is the last 300 samples of a row (30 s at 10 Hz); control sequences come first, followed by the MS sequences, labelled `C` and `S`. Optionally converts each sequence into a binary blink vector (`ts <= mean(ts) - std(ts)`); this is off by default (`cfg.useBinaryBlink`). `cfg.baseDataDir`, `cfg.trainDay`, `cfg.testDay`, `cfg.ver`, `cfg.sec` and `cfg.blinks` have to match the preprocessing run.

   **2.1.1 Training:**

   - Sequence input (1 feature), BiLSTM with 100 hidden units using the last time step, fully connected layer with 2 outputs, softmax, classification layer.
   - Adam, 200 epochs, mini-batch size 64, initial learn rate 0.0001, sequence length 300, gradient threshold 0.1.
   - `crossvalind` assigns 5 random folds. Each network trains on four fifths of Day 1 and is scored on the held-out fifth. `bestModel` is the fold with the highest validation accuracy, and `cvMetrics` lists the training and validation accuracy per fold.
   - `cfg` also holds `kFold`, `numHiddenUnits`, `maxEpochs`, `miniBatchSize`, `initialLearnRate`, `gradientThreshold` and `classifySequenceLength`.
   - `rng(1)` fixes the random draws for class balancing, fold assignment and shuffling, so that the results are reproducible.

   **2.1.2 Testing:**

   Day 2 is loaded and balanced the same way, then shuffled. Every fold model classifies the test sequences, and the ensemble prediction is the majority vote across the five models. `bestModel` is evaluated separately. For both, the function prints and returns accuracy, precision, sensitivity, specificity, the confusion matrix [TN FP; FN TP] and the predictions. Because the test set is balanced by undersampling, the metrics describe a balanced sample and not the natural prevalence of microsleeps.

   2.2. `LSTMN_rnd_test.m` -> requires the output from the preprocessing and segmentation (1) as input; the script will display the performance metrics of the indicated models (different preprocessing pipelines and MS thresholds as described in Section 1) in the chosen dataset (no training). This serves as a control.

3. Output

   - The results of the different models are saved under `./training/TrainedModels`. `run_lstm_microsleep.m` writes `EnsembleModel.mat`, `BestModel.mat` and `TestResults.mat` to `./training/TrainedModels/<ver>/s<sec>_<blinks>`; with binary blink vectors the model files are named `EnsembleModel_binary.mat` and `BestModel_binary.mat`.
