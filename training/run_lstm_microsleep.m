%% run_lstm_microsleep
% Trains BiLSTM networks for microsleep detection on pupil-dilation time
% series (Day 1) and tests the resulting ensemble and best model on an
% independent data set (Day 2). This script only defines the configuration
% and file paths; all data handling, training and testing are delegated to
% loadSequenceDataset, trainLSTMN and testLSTMN.
%
% Outputs (workspace / files):
%   AllModels, bestModel - trained networks from k-fold cross-validation
%   cvMetrics            - training/test accuracy for every fold
%   results              - ensemble and best-model metrics on Day 2
%   Two .mat files with the trained models, saved in cfg.outDir

clear; clc; close all;
rng(1); % reproducible random selection of balanced samples 

%% Configuration
cfg.baseDataDir = './pupil_raw'; % + "Day1"/"Day2"
cfg.trainDay    = "Day1";   % training day -> .../Day1/pupildil/<ver>/day_1
cfg.testDay     = "Day2";   % test day     -> .../Day2/pupildil/<ver>/day_2

cfg.ver             = "min_preproc"; % "min_preproc", "filtered" or "rnd"
cfg.sec             = 3;         % 1, 3, 5 or 10; seconds as MS threshold
cfg.blinks          = "blink";
cfg.sequenceLength  = 300;        
cfg.useBinaryBlink  = false;      % true: convert each sequence to a binary blink vector

% Network / training options (used by trainLSTMN)
cfg.kFold                = 5;
cfg.numHiddenUnits       = 100;
cfg.maxEpochs            = 200;
cfg.miniBatchSize        = 64;
cfg.initialLearnRate     = 0.0001;
cfg.gradientThreshold    = 0.1;
cfg.classifySequenceLength = 1000; 

% Output folder for the trained models 
cfg.outDir = fullfile(fileparts(mfilename('fullpath')), ...
    "TrainedModels", cfg.ver, "s" + string(cfg.sec) + "_" + cfg.blinks);
if cfg.useBinaryBlink
    nameEnsemble = 'EnsembleModel_binary.mat';
    nameBest     = 'BestModel_binary.mat';
else
    nameEnsemble = 'EnsembleModel.mat';
    nameBest     = 'BestModel.mat';
end

%% Training (Day 1)
[XTrain, YTrain, trainDataDir] = loadSequenceDataset(cfg.baseDataDir, ...
    cfg.trainDay, cfg.ver, cfg.sec, cfg.blinks, ...
    cfg.sequenceLength, cfg.useBinaryBlink);
fprintf('Training data: %s\n', trainDataDir);

[AllModels, bestModel, cvMetrics] = trainLSTMN(XTrain, YTrain, cfg);
disp(cvMetrics);

if ~isfolder(cfg.outDir)
    mkdir(cfg.outDir);
end
save(fullfile(cfg.outDir, nameEnsemble), 'AllModels');
save(fullfile(cfg.outDir, nameBest), 'bestModel');
fprintf('Models saved in: %s\n', cfg.outDir);

%% Testing (Day 2)
[XTest, YTest, testDataDir] = loadSequenceDataset(cfg.baseDataDir, ...
    cfg.testDay, cfg.ver, cfg.sec, cfg.blinks, ...
    cfg.sequenceLength, cfg.useBinaryBlink);
fprintf('Test data: %s\n', testDataDir);

% Shuffle test samples 
r = randperm(numel(YTest));
XTest = XTest(r);
YTest = YTest(r);

results = testLSTMN(AllModels, bestModel, XTest, YTest, cfg.classifySequenceLength);
save(fullfile(cfg.outDir, 'TestResults.mat'), 'results');

close all