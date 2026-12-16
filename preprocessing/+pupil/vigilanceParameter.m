function [AffVol Vigilance]=vigilanceParameter(datapath, savepathFig, NrScans, Tot_Scan, TR, savepupil) 

filelist=dir([datapath, filesep, '*.asc']);
% NrFiles=length(filelist);
NrDummy= Tot_Scan - NrScans; 

for ii=1:size(filelist,1)
    Name=string(extractBefore(filelist(ii).name,12)); Name = Name{1,1}(5:11);
    eyetrackfile = [datapath, filesep, filelist(ii).name];
    load('subject')
    pupilData.(Name) = pupil.importData(subject, 'con', eyetrackfile, NrScans, NrDummy, TR);
    if sum(~any(pupilData.(Name).values.Size,2)) > round(size(pupilData.(Name).values.Size,1)/2)
        pupilData = rmfield(pupilData,Name);
    end
end

% back_up=pupilData;
% save(sprintf('%s',savepathBa),'back_up','-append');

%% conversion from milliseconds to seconds
%exclude eye blinks <1000ms (usual eye blinks between 300-400ms)

fieldname=fieldnames(pupilData);
CleanBlinks=struct();

for ii=1:size(fieldname,1)
    ToDelete=pupilData.(fieldname{ii}).events.blink.Duration > 1000;  
    CleanBlinks.(fieldname{ii}).D1s=pupilData.(fieldname{ii}).events.blink(ToDelete,:);
end

%% Pupil Size
%calculate pupil change for time bins of 25 consecuitive values (abs(mean))
%results in one value for 100ms

n = 25; % average over 25 values --> data reduction

for ii=1:size(fieldname,1)
    a = reshape(cumsum(ones(n,ceil(length(pupilData.(fieldname{ii}).values.Size)/n)),2),[],1); 
    Size=length(pupilData.(fieldname{ii}).values.Size);
    a(Size+1:end,:)=[];
    pupilChange.(fieldname{ii}).MeanPuSi=arrayfun(@(i) mean(pupilData.(fieldname{ii}).values.Size(i:i+n-1)),1:n:length(a)-n+1)';
    pupilChange.(fieldname{ii}).Change(:,1)=abs(diff(pupilChange.(fieldname{ii}).MeanPuSi));
    pupilChange.(fieldname{ii}).MeanChange = mean(pupilChange.(fieldname{ii}).Change); 
end
%% Extract affected volumes and single subject vigilance parameters

for ii=1:size(fieldname,1)
    if ~isempty(CleanBlinks.(fieldname{ii}).D1s);
        AffVol.(fieldname{ii})(:,1)=cellstr(num2str(CleanBlinks.(fieldname{ii}).D1s.Duration));
        for jj=1:height(CleanBlinks.(fieldname{ii}).D1s)
            if floor(CleanBlinks.(fieldname{ii}).D1s.End(jj)/2500) > floor(CleanBlinks.(fieldname{ii}).D1s.Start(jj)/2500); % the volums start at 0
                AffVol.(fieldname{ii})(jj,2)={mat2cell([floor(CleanBlinks.(fieldname{ii}).D1s.Start(jj)/2500) ceil(CleanBlinks.(fieldname{ii}).D1s.End(jj)/2500)],1)};
            else
                AffVol.(fieldname{ii})(jj,2)={floor(CleanBlinks.(fieldname{ii}).D1s.Start(jj)/2500)};
            end
        end
        AffVol.(fieldname{ii})=cell2table(AffVol.(fieldname{ii}));
        AffVol.(fieldname{ii}).Properties.VariableNames={'Duration' 'AffectedVolumes'};
    end
end

Vigilance=struct();
for ii=1:size(fieldname,1)
    Vigilance.(fieldname{ii}).Perc_Close=(sum(CleanBlinks.(fieldname{ii}).D1s.Duration)/(Tot_Scan*2.5*1000))*100;
    Vigilance.(fieldname{ii}).Nr_Close=height(CleanBlinks.(fieldname{ii}).D1s);
    Vigilance.(fieldname{ii}).AVG_Blink_Dur=sum(CleanBlinks.(fieldname{ii}).D1s.Duration)/height(CleanBlinks.(fieldname{ii}).D1s);
    
    Vigilance.(fieldname{ii}).MeanPupChange=sum(pupilChange.(fieldname{ii}).Change)/length(pupilChange.(fieldname{ii}).Change);
    Vigilance.(fieldname{ii}).MeanPupSize=sum(pupilChange.(fieldname{ii}).MeanPuSi)/length(pupilChange.(fieldname{ii}).MeanPuSi);
end
%% Visualization of pupil changes and blinks

Fs=10;
Th=fieldnames(CleanBlinks.(fieldname{1}));

for ii=1:size(fieldname,1)
    figure;
    StSt(:,[1 2])= [CleanBlinks.(fieldname{ii}).D1s.Start./2500 CleanBlinks.(fieldname{ii}).D1s.End./2500];
    rowDist=[repmat(1,size(StSt,1),1)];
    plotdata={};
    plotdata(:,2)=mat2cell(StSt,rowDist);
    
    pupil_dil = pupilData.(fieldname{ii}).values.Size;
%     rep = floor(size(pupil_dil,1)/163);
%     for i = 1:163
%         resapled_pupil_dil(i) = mean(pupil_dil((i-1)*rep+1:i*rep));
%     end

    %Plot data
    temp=reshape([plotdata{:,2}],2,[])';
    [temp,idx]=sortrows(temp);
    n_idx=numel(idx);
    % Create data for PATCH object
    x=[temp temp(:,[2 1])]';
    nrx=size(x,2);
    yh={[0.5; 0.5; 1; 1]};
    color={[92 87 120]/255, [63 60 82]/255, [45 43 59]/255, [28 26 36]/255};
    y=[repmat(yh{1},1,nrx)];
    subplot(2,1,1)
    patch(x,y,color{1},'EdgeColor','none','FaceAlpha',0.7)
    hold on
    clear StSt
    clear plotdata

    set(gca,'yticklabel',[]);
    ylim([0 1.5])
    xlim([0 163]);
    xlabel('Time in Volume (TR=2.5s)');  
    title(sprintf('%s%s','Eye blinks & pupil size: ',fieldname{ii}));
    xline(NrScans,'--','End of scan','Color',[73 69 84]/255,'LineWidth',1.5,'LabelVerticalAlignment','middle');
    
    subplot(2,1,2)
    plot(pupil_dil)
    ylabel('Pupil size (a.u.)')
    xlabel('Time in Volume (TR=2.5s)'); 
    xlim([0 163*floor(size(pupil_dil,1)/163)]);
    
    set(gcf, 'Position', get(0, 'Screensize'));
    
    saveas(gcf,sprintf('%s%s%s',savepathFig,fieldname{ii},'.jpg'));
    pupil_dil = pupilData.(fieldname{ii});
    pupil_change = pupilChange.(fieldname{ii});
    save(sprintf('%s%s%s',savepupil,'PupilDil_', fieldname{ii}),'pupil_dil');
    save(sprintf('%s%s%s',savepupil,'PupilChange_', fieldname{ii}),'pupil_change');
    close all
end

%% Blink binary vector

dir_out = 'E:\MPIfP\Blink ML analysis\RS processing\output\Affected Volums & Vigilance 2\'; % 'C:\Users\irais_garces\Desktop\Pupil Analysis\New analysis Pupil\Mira Code\output\Affected Volums & Vigilance\';

[data_blink, volume_blink] = binary_blink(pupilChange, AffVol);
save(sprintf('%s%s',dir_out,'data_blink'),'data_blink');
save(sprintf('%s%s',dir_out,'volume_blink'),'volume_blink');

end