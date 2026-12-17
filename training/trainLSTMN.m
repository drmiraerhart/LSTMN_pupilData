function [AllModels, bestModel, cvMetrics] = trainLSTMN(XTrain, YTrain, cfg)
%TRAINLSTMN Train an ensemble of BiLSTM microsleep classifiers with k-fold cross-validation.
%   [ALLMODELS, BESTMODEL, CVMETRICS] = TRAINLSTMN(XTRAIN, YTRAIN, CFG)
%   splits the training data into CFG.kFold folds, trains one bidirectional
%   LSTM network per fold and returns all networks in the cell array
%   ALLMODELS. BESTMODEL is the fold model with the highest accuracy on its
%   held-out validation fold, CVMETRICS is a table with the training and
%   validation accuracy of every fold.
%
%   Inputs:
%     XTrain - cell array (numSamples-by-1) of pupil-dilation sequences
%     YTrain - categorical labels (numSamples-by-1), 'C' = control, 'S' = microsleep
%     cfg    - struct with the training settings (default in brackets):
%                kFold [5], numHiddenUnits [100], maxEpochs [200],
%                miniBatchSize [64], initialLearnRate [1e-4],
%                gradientThreshold [0.1], sequenceLength [300],
%                classifySequenceLength [1000]
%   Outputs:
%     AllModels - cell array (kFold-by-1) of trained networks
%     bestModel - network with the highest validation accuracy
%     cvMetrics - table with columns Fold, TrainAccuracy, ValidationAccuracy

numFolds = getOption(cfg, 'kFold', 5);
numHiddenUnits = getOption(cfg, 'numHiddenUnits', 100);
maxEpochs = getOption(cfg, 'maxEpochs', 200);
miniBatchSize = getOption(cfg, 'miniBatchSize', 64);
initialLearnRate = getOption(cfg, 'initialLearnRate', 0.0001);
gradientThreshold = getOption(cfg, 'gradientThreshold', 0.1);
sequenceLength = getOption(cfg, 'sequenceLength', 300);
classifySequenceLength = getOption(cfg, 'classifySequenceLength', 1000);

numSamples = numel(XTrain);
if numFolds < 2 || numFolds > numSamples
    error('trainLSTMN:InvalidFoldCount', ...
        'kFold must be between 2 and the number of samples (%d).', numSamples);
end

layers = [ ...
    sequenceInputLayer(1)
    bilstmLayer(numHiddenUnits, 'OutputMode', 'last')
    fullyConnectedLayer(2)
    softmaxLayer
    classificationLayer];

options = trainingOptions('adam', ... 
    'MiniBatchSize', miniBatchSize, ...
    'InitialLearnRate', initialLearnRate, ...
    'MaxEpochs', maxEpochs, ...
    'SequenceLength', sequenceLength, ...
    'GradientThreshold', gradientThreshold, ...
    'ExecutionEnvironment', 'auto', ...
    'Plots', 'training-progress', ...
    'Verbose', false);

foldId = crossvalind('Kfold', numSamples, numFolds);
AllModels = cell(numFolds, 1);
trainAccuracy = nan(numFolds, 1);
validationAccuracy = nan(numFolds, 1);
bestAccuracy = -Inf;
bestFold = 0;
bestModel = [];

for fold = 1:numFolds
    validationIdx = (foldId == fold);
    trainingIdx = ~validationIdx;

    XTrainFold = XTrain(trainingIdx);
    YTrainFold = YTrain(trainingIdx);
    XValidationFold = XTrain(validationIdx);
    YValidationFold = YTrain(validationIdx);

    net = trainNetwork(XTrainFold, YTrainFold, layers, options);
    % MATLAB R2023b and later: trainnet is recommended, but the loss
    % function and the label format differ from trainNetwork.
    AllModels{fold} = net;

    trainPred = classify(net, XTrainFold, 'SequenceLength', classifySequenceLength);
    trainAccuracy(fold) = mean(trainPred == YTrainFold) * 100;

    validationPred = classify(net, XValidationFold, 'SequenceLength', classifySequenceLength);
    validationAccuracy(fold) = mean(validationPred == YValidationFold) * 100;

    fprintf('Fold %d/%d - training accuracy: %.2f%%, validation accuracy: %.2f%%\n', ...
        fold, numFolds, trainAccuracy(fold), validationAccuracy(fold));

    if validationAccuracy(fold) > bestAccuracy
        bestAccuracy = validationAccuracy(fold);
        bestFold = fold;
        bestModel = net;
    end
end

fprintf('Best fold: %d (validation accuracy: %.2f%%)\n', bestFold, bestAccuracy);
cvMetrics = table((1:numFolds)', trainAccuracy, validationAccuracy, ...
    'VariableNames', {'Fold', 'TrainAccuracy', 'ValidationAccuracy'});
end

function value = getOption(cfg, fieldName, defaultValue)
if isfield(cfg, fieldName) && ~isempty(cfg.(fieldName))
    value = cfg.(fieldName);
else
    value = defaultValue;
end
end
