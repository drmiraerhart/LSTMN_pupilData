%% Pupillometry grouping
 % MalusList -> contains excluded subjects, but a quality checks needs to still be runned

function [Category PrepData]=Grouping(eyetrackfile, subject, NrScans, NrDummy, NrBins, TR, fieldname, threshold, varagin);

dataType='con';
PupilData=pupil.importData(subject, dataType, eyetrackfile, NrScans, NrDummy,TR);

%% Find subjects with technical problems
NoSignalCut=(NrScans+NrDummy)*TR;
if PupilData.events.blink.Duration>= NoSignalCut;
   Category=categorical(cellstr('technical issue'));
   PrepData=categorical(cellstr('noPrepData'));
   return
end 

%% Filter out promlematic subjects documented by MTAs
if nargin > 8;
MalusList=varagin;    
temp=strfind(fieldname,'F');
temp2=strfind(fieldname,'_');
subjectID=fieldname(temp:temp2-1); 
run=str2num(fieldname(temp2+1:end));

if run==2|run==3;
   dayNr=2;
elseif run==1;
   dayNr=1;
end

if nnz(contains(MalusList.subject_ID,subjectID))~=0;
    pos=find(ismember(MalusList.subject_ID,subjectID)==1);
    for ii=1:numel(pos)
        if MalusList.day(pos(ii))==dayNr & MalusList.code(pos(ii))==1;
            Category=categorical(cellstr('technical issue'));
            PrepData=categorical(cellstr('noPrepData'));
            return
        elseif MalusList.day(pos(ii))==dayNr & MalusList.code(pos(ii))==2;
            Category=categorical(cellstr('pupilAsleep'));
            PrepData=categorical(cellstr('noPrepData'));
            return
        end
    end
end
end 
%% if no blinks longer than 1s --> awake

ToDelete=PupilData.events.blink.Duration > 1000;  
CleanBlinks=PupilData.events.blink(find(ToDelete==1),:);

if isempty(CleanBlinks);
   Category=categorical(cellstr('pupilAwake'));
   PrepData=categorical(cellstr('noPrepData'));
   return
else
    [SleepStatus PrepData]=pupil.identifySleepStatus(CleanBlinks, NrScans, NrDummy, NrBins, TR, threshold);
     if SleepStatus=='pupilAsleep';
        Category=categorical(cellstr('pupilAsleep'));
    else 
        Category=categorical(cellstr('pupilAwake')); 
    end
end

end
