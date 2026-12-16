function [X, Y, dataDir] = loadSequenceDataset(baseDataDir, dayFolder, ver, sec, blinks, sequenceLength, useBinaryBlink)
%LOADSEQUENCEDATASET Load one day of pupil-dilation data as balanced sequences.
%   [X, Y, DATADIR] = LOADSEQUENCEDATASET(BASEDATADIR, DAYFOLDER, VER, SEC,
%   BLINKS, SEQUENCELENGTH, USEBINARYBLINK) reads microsleep_set.mat and
%   control_set.mat from BASEDATADIR/DAYFOLDER/pupildil/VER/day_N (N = 1 for
%   "Day1", N = 2 for "Day2") and keeps the last SEQUENCELENGTH samples of
%   every row. Both classes are balanced by drawing the same random number
%   of rows from the microsleep and the control set.
%
%   Inputs:
%     baseDataDir    - root folder of the data, e.g.
%                      '/Users/mira_erhart/Desktop/temp/pupil_raw'
%     dayFolder      - "Day1" (training) or "Day2" (testing)
%     ver            - preprocessing version: "min_preproc", "filtered" or "rnd"
%     sec            - seconds that define the microsleep: 1, 3, 5 or 10
%     blinks         - field name of the data set, e.g. "blink"
%     sequenceLength - samples per sequence (optional, default 300)
%     useBinaryBlink - true converts each sequence into a binary blink
%                      vector ts <= mean(ts) - std(ts) (optional, default false)
%   Outputs:
%     X       - cell array (numSamples-by-1) of 1-by-sequenceLength double
%               sequences, control sequences first, then microsleep sequences
%     Y       - categorical array (numSamples-by-1) in the same order as X,
%               'C' = control, 'S' = microsleep
%     dataDir - folder the data were loaded from

if nargin < 6 || isempty(sequenceLength)
    sequenceLength = 300;
end
if nargin < 7 || isempty(useBinaryBlink)
    useBinaryBlink = false;
end

dayNumber = regexprep(char(string(dayFolder)), '(?i)^day_?', '');
if isempty(regexp(dayNumber, '^\d+$', 'once'))
    error('loadSequenceDataset:InvalidDay', ...
        'dayFolder must be "Day1", "Day2", ... (got "%s").', string(dayFolder));
end
dataDir = fullfile(baseDataDir, "Day" + dayNumber, "pupildil", ver, "day_" + dayNumber);

msFile = fullfile(dataDir, "microsleep_set.mat");
cntFile = fullfile(dataDir, "control_set.mat");
if ~isfile(msFile) || ~isfile(cntFile)
    error('loadSequenceDataset:FileNotFound', ...
        'microsleep_set.mat and control_set.mat were not found in "%s".', dataDir);
end
msData = readDataSet(msFile, 'ms', sec, blinks);
cntData = readDataSet(cntFile, 'cnt', sec, blinks);

numSamples = min(size(msData, 1), size(cntData, 1));
if numSamples < 1
    error('loadSequenceDataset:EmptyData', ...
        'At least one of the data sets in "%s" is empty.', dataDir);
end
if size(msData, 2) < sequenceLength || size(cntData, 2) < sequenceLength
    error('loadSequenceDataset:SequenceTooShort', ...
        'The data sets need at least %d columns, found %d (microsleep) and %d (control).', ...
        sequenceLength, size(msData, 2), size(cntData, 2));
end

msRows = randperm(size(msData, 1), numSamples);
cntRows = randperm(size(cntData, 1), numSamples);

X = cell(2 * numSamples, 1);
for sampleIdx = 1:numSamples
    msSeq = msData(msRows(sampleIdx), end - sequenceLength + 1:end);
    cntSeq = cntData(cntRows(sampleIdx), end - sequenceLength + 1:end);
    X{sampleIdx} = toSequence(cntSeq, useBinaryBlink);
    X{numSamples + sampleIdx} = toSequence(msSeq, useBinaryBlink);
end

labels = [repmat({'C'}, numSamples, 1); repmat({'S'}, numSamples, 1)];
Y = categorical(labels);
end

function data = readDataSet(fileName, structName, sec, blinks)
loaded = load(fileName);
if ~isfield(loaded, structName)
    error('loadSequenceDataset:MissingVariable', ...
        'File "%s" does not contain a variable named "%s".', fileName, structName);
end
data = loaded.(structName).("s" + string(sec)).(blinks);
if istable(data)
    data = table2array(data);
end
if ~isnumeric(data) && ~islogical(data)
    error('loadSequenceDataset:InvalidData', ...
        'Variable "%s" in "%s" must be a table or a numeric matrix.', structName, fileName);
end
data = double(data);
end

function seq = toSequence(ts, useBinaryBlink)
if useBinaryBlink
    ts = ts <= mean(ts) - std(ts);
end
seq = double(ts);
end
