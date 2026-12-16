function results = LSTMN_rnd_test(ver, varargin)
%LSTMN_RND_TEST Test the saved LSTMN for one preprocessing pipeline on Day 2.
%   RESULTS = LSTMN_RND_TEST(VER) selects the matching data and model
%   folders for VER, which must be "min_preproc", "filtered" or "rnd".
%
%   Examples:
%     results = LSTMN_rnd_test("min_preproc");
%     results = LSTMN_rnd_test("filtered", "Sec", 5, "Blinks", "int");
%     results = LSTMN_rnd_test("rnd", "UseBinaryBlink", true, ...
%                              "RandomSeed", 1);
%
%   Name-value options:
%     BaseDataDir            Root containing Day1/ and Day2/ (default:
%                            <repo root>/pupil_raw)
%     ModelRoot              Root containing TrainedModels/<ver>/... (default:
%                            <repo root>/training/TrainedModels)
%     Sec                    Microsleep threshold: 1, 3, 5 or 10 (default 3)
%     Blinks                 Dataset field "blink" or "int" (default "blink")
%     UseBinaryBlink         Binarize sequences and load *_binary.mat models
%                            (default false)
%     SequenceLength         Samples per input sequence (default 300)
%     ClassifySequenceLength SequenceLength option passed to classify (1000)
%     RandomSeed             Optional nonnegative integer for repeatable
%                            balancing/shuffling (default [], use current RNG)
%

if nargin < 1 || isempty(ver)
    ver = "min_preproc";
end
ver = string(ver);
validVersions = ["min_preproc", "filtered", "rnd"];
if ~isscalar(ver) || ~any(ver == validVersions)
    error('LSTMN_rnd_test:InvalidVersion', ...
        'ver must be "min_preproc", "filtered" or "rnd".');
end

switch char(ver)
    case 'min_preproc'
        pipelineDescription = 'minimally preprocessed';
    case 'filtered'
        pipelineDescription = 'low-pass filtered';
    case 'rnd'
        pipelineDescription = 'random-signal control';
end

% Parse options.
p = inputParser;
p.FunctionName = mfilename;
isTextScalar = @(x) ischar(x) || (isstring(x) && isscalar(x));
isPositiveInteger = @(x) isnumeric(x) && isscalar(x) && isfinite(x) && ...
    x >= 1 && x == floor(x);
p.addParameter('BaseDataDir', "", isTextScalar);
p.addParameter('ModelRoot', "", isTextScalar);
p.addParameter('Sec', 3, @(x) isnumeric(x) && isscalar(x) && any(x == [1 3 5 10]));
p.addParameter('Blinks', "blink", isTextScalar);
p.addParameter('UseBinaryBlink', false, @(x) islogical(x) && isscalar(x));
p.addParameter('SequenceLength', 300, isPositiveInteger);
p.addParameter('ClassifySequenceLength', 1000, isPositiveInteger);
p.addParameter('RandomSeed', [], @(x) isempty(x) || ...
    (isnumeric(x) && isscalar(x) && isfinite(x) && x >= 0 && x == floor(x)));
p.parse(varargin{:});
opts = p.Results;

blinks = string(opts.Blinks);
if ~isscalar(blinks) || ~any(blinks == ["blink", "int"])
    error('LSTMN_rnd_test:InvalidBlinks', ...
        'Blinks must be "blink" or "int".');
end

% Resolve defaults relative to this file, not the caller's current directory.
thisFile = mfilename('fullpath');
if isempty(thisFile)
    repoRoot = pwd;
else
    repoRoot = fileparts(fileparts(thisFile));
end
if strlength(string(opts.BaseDataDir)) == 0
    baseDataDir = fullfile(repoRoot, 'pupil_raw');
else
    baseDataDir = char(string(opts.BaseDataDir));
end
if strlength(string(opts.ModelRoot)) == 0
    modelRoot = fullfile(repoRoot, 'training', 'TrainedModels');
else
    modelRoot = char(string(opts.ModelRoot));
end

% The version is used for BOTH data and model lookup. This avoids silently
% evaluating a model from one preprocessing pipeline on another pipeline's data.
dataDir = fullfile(baseDataDir, 'Day2', 'pupildil', char(ver), 'day_2');
modelDir = fullfile(modelRoot, char(ver), ...
    sprintf('s%d_%s', opts.Sec, char(blinks)));

controlFile = fullfile(dataDir, 'control_set.mat');
microsleepFile = fullfile(dataDir, 'microsleep_set.mat');
if ~isfile(controlFile) || ~isfile(microsleepFile)
    missing = {};
    if ~isfile(controlFile), missing{end + 1} = controlFile; end 
    if ~isfile(microsleepFile), missing{end + 1} = microsleepFile; end 
    error('LSTMN_rnd_test:MissingData', ...
        ['Missing Day-2 dataset file(s):\n  %s\n' ...
         'Run preprocessing/preproc_main.m for day = 2 and ver = "%s" first.'], ...
        strjoin(missing, sprintf('\n  ')), char(ver));
end

if opts.UseBinaryBlink
    ensembleName = 'EnsembleModel_binary.mat';
    bestName = 'BestModel_binary.mat';
else
    ensembleName = 'EnsembleModel.mat';
    bestName = 'BestModel.mat';
end
ensembleFile = fullfile(modelDir, ensembleName);
bestFile = fullfile(modelDir, bestName);
if ~isfile(ensembleFile) || ~isfile(bestFile)
    missing = {};
    if ~isfile(ensembleFile), missing{end + 1} = ensembleFile; end 
    if ~isfile(bestFile), missing{end + 1} = bestFile; end 
    error('LSTMN_rnd_test:MissingModels', ...
        ['Missing trained model file(s):\n  %s\n' ...
         'Train the matching pipeline with run_lstm_microsleep.m and check ' ...
         'UseBinaryBlink.'], ...
        strjoin(missing, sprintf('\n  ')));
end


if exist('loadSequenceDataset', 'file') ~= 2 || exist('testLSTMN', 'file') ~= 2
    error('LSTMN_rnd_test:MissingHelpers', ...
        ['Keep LSTMN_rnd_test.m, loadSequenceDataset.m and testLSTMN.m in ' ...
         'the same folder and add that training folder to the MATLAB path.']);
end

if ver == "rnd" && blinks == "int"
    warning('LSTMN_rnd_test:RandomPipelineUsesBlinkField', ...
        ['The rnd preprocessing version randomizes the "blink" trace; the ' ...
         '"int" trace remains interpolated pupil data. Use Blinks="blink" ' ...
         'to test the randomized control signal.']);
end


if ~isempty(opts.RandomSeed)
    previousRng = rng;
    rng(opts.RandomSeed, 'twister');
    rngCleanup = onCleanup(@() rng(previousRng)); 
end

% Load the exact model files chosen by the options.
ensembleContents = load(ensembleFile, 'AllModels');
bestContents = load(bestFile, 'bestModel');
if ~isfield(ensembleContents, 'AllModels') || isempty(ensembleContents.AllModels)
    error('LSTMN_rnd_test:InvalidEnsembleFile', ...
        'File "%s" must contain a nonempty variable named AllModels.', ensembleFile);
end
if ~isfield(bestContents, 'bestModel') || isempty(bestContents.bestModel)
    error('LSTMN_rnd_test:InvalidBestModelFile', ...
        'File "%s" must contain a nonempty variable named bestModel.', bestFile);
end
AllModels = ensembleContents.AllModels;
bestModel = bestContents.bestModel;
if ~iscell(AllModels)
    error('LSTMN_rnd_test:InvalidEnsemble', ...
        'AllModels in "%s" must be a cell array of trained networks.', ensembleFile);
end

fprintf('\nPipeline: %s (ver = "%s")\n', pipelineDescription, char(ver));
fprintf('Models:   %s\n', modelDir);

% Use the same data loader and binary/continuous conversion as the training
% script. It balances control/microsleep samples and selects the last N points.
[XTest, YTest, loadedDataDir] = loadSequenceDataset( ...
    baseDataDir, "Day2", ver, opts.Sec, blinks, ...
    opts.SequenceLength, opts.UseBinaryBlink);

% Shuffle both inputs and labels together
order = randperm(numel(YTest));
XTest = XTest(order);
YTest = YTest(order);

% testLSTMN evaluates the fold ensemble (majority vote) and best single model.
results = testLSTMN(AllModels, bestModel, XTest, YTest, ...
    opts.ClassifySequenceLength);

% Include the configuration and paths so the returned result is self-describing.
results.config = struct( ...
    'ver', ver, ...
    'pipelineDescription', pipelineDescription, ...
    'sec', opts.Sec, ...
    'blinks', blinks, ...
    'useBinaryBlink', opts.UseBinaryBlink, ...
    'sequenceLength', opts.SequenceLength, ...
    'classifySequenceLength', opts.ClassifySequenceLength, ...
    'randomSeed', opts.RandomSeed);
results.dataDir = string(loadedDataDir);
results.modelDir = string(modelDir);
results.modelFiles = struct('ensemble', string(ensembleFile), ...
    'bestModel', string(bestFile));
results.numModels = numel(AllModels);
results.numTestSamples = numel(YTest);
results.samplesPerClass = sum(YTest == 'C');
results.actualLabels = YTest;

fprintf('Test data: %s\n', loadedDataDir);
fprintf('Balanced test set: %d control + %d microsleep sequences\n\n', ...
    results.samplesPerClass, results.samplesPerClass);
end
