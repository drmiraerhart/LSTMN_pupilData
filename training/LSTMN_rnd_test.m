clear all; clc; close all;

% Load data
dirdir = "...\lstmn_ms";
ver = "min_preproc"; % "min_preproc", "filtered" or "rnd" ; data pipeline to test a subject for
pwddir = fullfile(dirdir,"training");
basedir = fullfile(dirdir,"preprocessing");
datadir = fullfile(basedir, "datasets\"+ver+"\day_2");
sec = 3; % 1, 3, 5 or 10; seconds that define the MS
blinks = "blink";
modeldir = fullfile(pwddir,"TrainedModels\"+ver+"\s"+string(sec)+"_"+blinks);
name_en = 'EnsembleModel.mat'; % or 'EnsembleModel_binary.mat' if binary vectors are being defined
name_best = 'BestModel.mat'; % or 'BestModel_binary.mat' if binary vectors are being defined
EnsembleModel = load(fullfile(modeldir,name_en)).AllModels;
BestModel = load(fullfile(modeldir,name_best)).bestModel;
time_stamp=299;
k = 5; % number of folds for crossvalidation

% Load train datasets
ms_tbl = load(fullfile(datadir,"microsleep_set.mat")).ms.("s"+string(sec)).(blinks);
cnt_tbl = load(fullfile(datadir,"control_set.mat")).cnt.("s"+string(sec)).(blinks);

am = min(size(cnt_tbl,1),size(ms_tbl,1)); % amount of samples for a balance dataset

% Create datasets the LSTMN can work with
rnd = randperm(size(ms_tbl,1));
ts_aux = ms_tbl(rnd(1:am),:);
all_sub_ts = cell(size(ts_aux,1), 1);
for i = 1:size(ts_aux,1)
    ts = ts_aux(i,end-time_stamp:end);
    blink_aux = ts <= mean(ts)-std(ts); % this can be commented in/out depending if the model using binary blinks is being trained or not
    all_sub_ts{i} = double(blink_aux);
end

rnd = randperm(size(cnt_tbl,1));
cnt_aux = cnt_tbl(rnd(1:end),:);
cnt_aux = cnt_aux(1:am,:);
cnt = cell(size(cnt_aux,1), 1);
for i = 1:size(cnt_aux,1)
    ts = cnt_aux(i,end-time_stamp:end);
    blink_aux = ts <= mean(ts)-std(ts); % this can be commented in/out depending if the model using binary blinks is being trained or not
    cnt{i} = double(blink_aux);
end

% Testing
% Test ensemble models by major voting

numCNT = size(cnt, 1); % Number of control samples
numMS = size(all_sub_ts, 1); % Number of MicroSleep samples

labelsTrain = [repmat({'C'}, numCNT, 1); repmat({'S'}, numMS, 1)];

XTest = [cnt; all_sub_ts];
YTest = categorical(labelsTrain);

r = randperm(size(XTest,1)); 
XTest = XTest(r,:);
YTest = YTest(r,:);

Pred = cell(k,1);

for i = 1:k
    Pred{i} = classify(EnsembleModel{i}, XTest);
end

allPred = cat(2, Pred{:});
testPred = mode(allPred,2);

% Precision, Sensitivity, Specificity
TP_test = sum(testPred=='S' & YTest=='S');
TN_test = sum(testPred=='C' & YTest=='C');
FP_test = sum(testPred=='S' & YTest=='C');
FN_test = sum(testPred=='C' & YTest=='S');

Acc_test = (TP_test+TN_test)/(TP_test + FP_test + TN_test + FN_test);
fprintf('Classification (Ensemble) Accuracy: %.2f%%\n', Acc_test*100);
PPV_test = TP_test/(TP_test + FP_test);
fprintf('Classification (Ensemble) Preccision: %.2f%%\n', PPV_test*100);
sensitivity_test = TP_test/(TP_test + FN_test);
fprintf('Classification (Ensemble) Sensitivity: %.2f%%\n', sensitivity_test*100);
specificity_test = TN_test/(TN_test+FP_test);
fprintf('Classification (Ensemble) Specificity: %.2f%%\n', specificity_test*100);
fprintf('------------------------------------------------------\n');

% Test best model
testPred = classify(BestModel, XTest);

% Precision, Sensitivity, Specificity
TP_test = sum(testPred=='S' & YTest=='S');
TN_test = sum(testPred=='C' & YTest=='C');
FP_test = sum(testPred=='S' & YTest=='C');
FN_test = sum(testPred=='C' & YTest=='S');

Acc_test = (TP_test+TN_test)/(TP_test + FP_test + TN_test + FN_test);
fprintf('Classification (Best Model) Accuracy: %.2f%%\n', Acc_test*100);
PPV_test = TP_test/(TP_test + FP_test);
fprintf('Classification (Best Model) Preccision: %.2f%%\n', PPV_test*100);
sensitivity_test = TP_test/(TP_test + FN_test);
fprintf('Classification (Best Model) Sensitivity: %.2f%%\n', sensitivity_test*100);
specificity_test = TN_test/(TN_test+FP_test);
fprintf('Classification (Best Model) Specificity: %.2f%%\n', specificity_test*100);
fprintf('======================================================\n');
fprintf('======================================================\n');