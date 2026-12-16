%% Identify Sleepers

function [SleepStatus PrepData]=identifySleepStatus(CleanBlinks, NrScans, NrDummy, NrBins, TR, threshold);
PrepData=pupil.Preprocessing(CleanBlinks, NrScans, NrDummy, NrBins, TR);

if any(PrepData>=threshold);
   SleepStatus=categorical(cellstr('pupilAsleep')); 
else
   SleepStatus=categorical(cellstr('pupilAwake')); 
end
end