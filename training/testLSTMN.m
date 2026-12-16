function results = testLSTMN(AllModels, bestModel, XTest, YTest, classifySequenceLength)
%TESTLSTMN Test the fold ensemble and the best single model on unseen but repeated measurement data on the second study day.
%   RESULTS = TESTLSTMN(ALLMODELS, BESTMODEL, XTEST, YTEST, CLASSIFYSEQUENCELENGTH)
%   classifies XTEST with every network in ALLMODELS, combines the
%   predictions by majority vote and evaluates accuracy, precision,
%   sensitivity and specificity against YTEST. BESTMODEL is evaluated in the
%   same way and all values are printed to the command window.
%
%   Inputs:
%     AllModels   - cell array of trained networks (output of trainLSTMN)
%     bestModel   - single trained network (output of trainLSTMN)
%     XTest       - cell array (numSamples-by-1) of pupil-dilation sequences
%     YTest       - categorical labels (numSamples-by-1), 'C' = control, 'S' = microsleep
%     classifySequenceLength - 'SequenceLength' passed to classify (optional, default 1000)
%   Outputs:
%     results - struct with the fields ensemble and bestModel, each holding
%               accuracy, precision, sensitivity, specificity, the
%               confusion matrix [TN FP; FN TP] and the predictions

if nargin < 5 || isempty(classifySequenceLength)
    classifySequenceLength = 1000;
end
if isempty(AllModels) || isempty(bestModel)
    error('testLSTMN:NoModels', ...
        'AllModels and bestModel must contain trained networks; run trainLSTMN first.');
end

numModels = numel(AllModels);
modelPredictions = cell(numModels, 1);
for modelIdx = 1:numModels
    modelPredictions{modelIdx} = classify(AllModels{modelIdx}, XTest, ...
        'SequenceLength', classifySequenceLength);
end

% Majority vote over all fold models; with an even number of models mode
% resolves a tie towards the category that comes first ('C').
ensemblePred = mode(cat(2, modelPredictions{:}), 2);
results.ensemble = computeMetrics(ensemblePred, YTest, 'Ensemble');

bestPred = classify(bestModel, XTest, 'SequenceLength', classifySequenceLength);
results.bestModel = computeMetrics(bestPred, YTest, 'Best Model');
end

function metrics = computeMetrics(predicted, actual, modelName)
TP = sum(predicted == 'S' & actual == 'S');
TN = sum(predicted == 'C' & actual == 'C');
FP = sum(predicted == 'S' & actual == 'C');
FN = sum(predicted == 'C' & actual == 'S');

metrics.accuracy = safeRatio(TP + TN, TP + FP + TN + FN);
metrics.precision = safeRatio(TP, TP + FP);
metrics.sensitivity = safeRatio(TP, TP + FN);
metrics.specificity = safeRatio(TN, TN + FP);
metrics.confusionMatrix = [TN, FP; FN, TP];
metrics.predictions = predicted;

fprintf('Classification (%s) Accuracy: %.2f%%\n', modelName, metrics.accuracy * 100);
fprintf('Classification (%s) Precision: %.2f%%\n', modelName, metrics.precision * 100);
fprintf('Classification (%s) Sensitivity: %.2f%%\n', modelName, metrics.sensitivity * 100);
fprintf('Classification (%s) Specificity: %.2f%%\n', modelName, metrics.specificity * 100);
end

function ratio = safeRatio(numerator, denominator)
if denominator == 0
    ratio = NaN;
else
    ratio = numerator / denominator;
end
end
