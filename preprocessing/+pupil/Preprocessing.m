%% Pupil Preprocessing
%calculate % eye closures % per bin for subjects cosidered as sleepers
%the dummy scans are included in BinNr.1

function [PrepData]= Preprocessing(CleanBlinks, NrScans, NrDummy, NrBins, TR)

%% Bin the affected Volumes per subject

ScanArray=[1:NrScans*2500];
BinPVol=discretize(ScanArray,NrBins)';
BinAll([1:NrDummy*2500],1)=1;
BinAll([NrDummy*2500+1:NrScans*2500+NrDummy*2500],1)=BinPVol;

for ii=1:height(CleanBlinks)
    if  CleanBlinks.Start(ii)~=0;
        CleanBlinks.BinNr(ii)=BinAll(CleanBlinks.Start(ii),1);
    end
end

%% Calculate % eyes closed per bin

PrepData=NaN(NrBins,1);
for ii=1:NrBins
    totalBin=nnz(BinAll==ii);
    temp=CleanBlinks.BinNr==ii;
    if isnan(PrepData(ii,1));
        PrepData(ii,1)=(sum(CleanBlinks.Duration(temp)))/totalBin;
    else
        PrepData(ii,1)=PrepData(ii,1)+(sum(CleanBlinks.Duration(temp)))/totalBin;
    end
    if PrepData(ii,1)>1 & ii<8;
        hold=PrepData(ii,1)-1;
        PrepData(ii,1)=PrepData(ii,1)-hold;
        PrepData(ii+1,1)=hold;
    elseif PrepData(ii,1)>1 & ii==8;
        PrepData(ii,1)=1;
    end
end
end