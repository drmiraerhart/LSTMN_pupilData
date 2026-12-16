function pdata = importData(subject, dataType, eyetrackfile, NrScans, NrDummy, TR)
% FIX: split "time message" on the FIRST space only. strfind(str,' ')
% returns every space, so a message containing more than one space made
% str(1:strfind(...)-1) fail with "Colon operands must be real scalars".

            rawData = pupil.readRawData(subject, dataType, eyetrackfile);
            pdata = struct();
            keyLen=cellfun(@length, rawData(:,1));

            pdata.startTime=str2double(rawData(1,2));
            % VALUES
            rawValues=rawData(keyLen==6 | keyLen==7 | keyLen==8,1:4);
            rawValues=rawValues(3:end,:); % Skip first row because it is "SAMPLES"
            
            newzero=str2num(cell2mat(rawValues(1,1)));
            temp=cellfun(@str2num,rawValues(:,1))-newzero;
            rawValues(:,1)=cellstr(num2str(temp)); 
            
            pdata.values=array2table(str2double(rawValues));
            pdata.values.Properties.VariableNames = {'Time';'GazeX';'GazeY';'Size'};

            % MESSAGES
            rawMessages=rawData(keyLen==3,:);
            rawMessages=rawMessages(strcmp(rawMessages(:,1),'MSG')==1,:);

            msgTime=cellfun(@(str) str2double(str(1:find(str==' ',1,'first')-1)), rawMessages(:,2));
            msgValue=categorical(cellfun(@(str) str((find(str==' ',1,'first')+1):end), rawMessages(:,2), 'UniformOutput', false));

            pdata.messages=table(msgTime, msgValue);
            pdata.messages.Properties.VariableNames = {'Time';'Message'};

            % EVENTS
            rawEvents=rawData(keyLen==15 | keyLen==16 | keyLen==17, :);
        
            temp2=find(~cellfun(@isempty, rawEvents(:,2)),1);
            temp3=find(~cellfun(@isempty, rawEvents(:,2)));
            
            for ii=1:length(temp3)
                rescaledEnd=str2num(cell2mat(rawEvents(temp3(ii),2)))-newzero;
                rawEvents(temp3(ii),2)=cellstr(num2str(rescaledEnd));
                pat=strfind(rawEvents(temp3(ii),1),' ');
                rest=extractBefore(rawEvents(temp3(ii),1),pat{1}(1,end));
                startvalue=extractAfter(rawEvents(temp3(ii),1),pat{1}(1,end));
                rescaledStart=str2num(cell2mat(startvalue))-newzero;
                rawEvents(temp3(ii),1)=append(rest,' ',cellstr(num2str(rescaledStart)));
            end
            
            pdata.events.blink=pupil.PupilAnalyzer.extractEvent(rawEvents, 'EBLINK', 2:3, {'End';'Duration'});
            pdata.events.blink.Duration=pdata.events.blink.Duration(:)-4;

            Cutoff=(NrScans+NrDummy)*TR;
            ToRemove=pdata.events.blink.Start>Cutoff;
            pdata.events.blink(ToRemove,:)=[];
        end
