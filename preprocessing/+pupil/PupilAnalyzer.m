classdef PupilAnalyzer
    properties(SetAccess = immutable)
        blinkStartMs=60; % max in Lauras Paper
        blinkEndMs=180; % max in Lauras Paper
        
        outlierStartDiff=300;
        outlierMaxPoints=125;
        outlierConfPropability=0.99;
            
        chunkLength=1250;
        chunkOffset=-250;
        baselinePoints=126:250;
        
        smoothingKernel=51 % must be odd
        
        qualityLengthFilterThreshold = 500; % 2s
        gazeFilterThreshold = 125; % 0.5s
        gazeFilterStdFactor = 3.3; % Frame with 3.3 std around median
        
        chunkMessages = {'TRIALID CS100_r'
                        'TRIALID CS100_s'
                        'TRIALID CS50'
                        'TRIALID CS50_r'
                        'TRIALID CS50_s'
                        'TRIALID CSmin'
                        'TRIALID CSmin_r'
                        'TRIALID fix_10'
                        'TRIALID fix_11'
                        'TRIALID fix_12'
                        'TRIALID fix_13'
                        'TRIALID fix_14'
                        'TRIALID fix_4'
                        'TRIAL_RESULT CS100_r'
                        'TRIAL_RESULT CS100_s'
                        'TRIAL_RESULT CS50'
                        'TRIAL_RESULT CS50_r'
                        'TRIAL_RESULT CS50_s'
                        'TRIAL_RESULT CSmin'
                        'TRIAL_RESULT CSmin_r'
                        'TRIAL_RESULT fix_10'
                        'TRIAL_RESULT fix_11'
                        'TRIAL_RESULT fix_12'
                        'TRIAL_RESULT fix_13'
                        'TRIAL_RESULT fix_14'
                        'TRIAL_RESULT fix_4'
                        'ins_rating'
                        'resume_extinction'
                        'ERROR MESSAGES LOST 1'}
    end
    
    methods
        function preprocessedSize = preprocess(obj, proband)
            % remove blinks an outlier
            data=proband.pupil.loadData();
            
            segments=table2array(data.events.blink(:, [1 2]));
            segments(:,1)=segments(:,1)-obj.blinkStartMs;
            segments(:,2)=segments(:,2)+obj.blinkEndMs;

            pSize=timeseries.removeSegmentsByTime(table2array(data.values(:,[1 4])), segments);

            % remove outlier
            outliers=timeseries.findOutliers(pSize(:,2), obj.outlierStartDiff, obj.outlierConfPropability, obj.outlierMaxPoints);
            pSize(:,2)=timeseries.removeSegmentsByIndex(pSize(:,2), outliers);
            
            gaze=table2array(data.values(:,2:3));
            gaze(isnan(pSize(:,2)),:)=NaN;
            
            % calc quality
            quality=timeseries.distToNextNotNan(pSize(:,2));
            
            % interpolate
            pSize(:,2)=timeseries.interpolateNaNs(pSize(:,2));
            
            preprocessedSize=[array2table(pSize) array2table(quality) array2table(gaze)];
            preprocessedSize.Properties.VariableNames = {'Time', 'Size', 'Quality', 'GazeX', 'GazeY'};
            
            pupil.PupilAnalyzer.saveData(proband, preprocessedSize, pupil.PupilData.PREPROCESSED_MAT);
        end
        
        function chunkedTable = chunkByMessages(obj, proband)
            psize=proband.pupil.loadPreprocessedSize();
            data=proband.pupil.loadData();
            
            messages=data.messages(ismember(data.messages.Message, obj.chunkMessages),:);
            sizeIdx=1;
            
            % smooth
            data=smooth(psize.Size, obj.smoothingKernel);
            normedQuality=smooth(psize.Quality, obj.smoothingKernel);
            
            % normalize
            [data, mu, sigma]=zscore(data);
            proband.log(sprintf('Normalizing pupil data with mu=%d and sigma=%d', mu, sigma));
            
            % split into chunks
            chunkedData = struct();
            chunkedData.Size=NaN(height(messages), obj.chunkLength);
            chunkedData.Quality=NaN(height(messages), obj.chunkLength);
            chunkedData.GazeX=NaN(height(messages), obj.chunkLength);
            chunkedData.GazeY=NaN(height(messages), obj.chunkLength);
            for i=1:height(messages)
                while (sizeIdx <= height(psize)) && (psize.Time(sizeIdx) < messages.Time(i))
                    sizeIdx = sizeIdx + 1;
                end

                first=sizeIdx+obj.chunkOffset;
                last=sizeIdx+obj.chunkOffset+obj.chunkLength-1;

                firstCorr=max(0, 1-first);
                lastCorr=min(0, height(psize)-last);

                chunkedData.Size(i, (1+firstCorr):(obj.chunkLength+lastCorr)) = data((first+firstCorr):(last+lastCorr));
                chunkedData.Quality(i, (1+firstCorr):(obj.chunkLength+lastCorr)) = normedQuality((first+firstCorr):(last+lastCorr));
                chunkedData.GazeX(i, (1+firstCorr):(obj.chunkLength+lastCorr)) = psize.GazeX((first+firstCorr):(last+lastCorr));
                chunkedData.GazeY(i, (1+firstCorr):(obj.chunkLength+lastCorr)) = psize.GazeY((first+firstCorr):(last+lastCorr));
                
                chunkedData.Size(i,:) = chunkedData.Size(i,:)-mean(chunkedData.Size(i,obj.baselinePoints));
            end
            
            % convert to table with messages
            messagesTable=messages(:,2:end);
            
            % order of messages
            [~, sortIndex] = sort(messages.Time);
            msgOrder=NaN(length(sortIndex),1);
            msgOrder(sortIndex)=1:length(sortIndex);
            
            % adjust by resume_extinction message
            rexm=messages.Message(sortIndex)=='resume_extinction';
            
            rexNums=msgOrder(rexm);
            
            for rexNum=fliplr(rexNums')
                mFilter=msgOrder>=rexNum;
                msgOrder(mFilter) = msgOrder(mFilter)-1;
            end
            
            orderTable=table(msgOrder, 'VariableNames', {'MsgOrder'});
            
            % add message numeration
            num = NaN(height(messagesTable),1);
            
            for cat=categories(messagesTable.Message)'
                f=messagesTable.Message==cat;
                num(f)=1:sum(f);
            end
            numTable=table(num, 'VariableNames', {'MsgNumber'});
            
            % add trial numeration
            tnum = NaN(height(messagesTable),1);
            
            cFilter=messagesTable.Message=='TRIALID CSmin' | messagesTable.Message=='TRIALID CS100_s';
            tnum(cFilter) = num(cFilter);
            
            c50Filter=messagesTable.Message=='TRIALID CS50' | messagesTable.Message=='TRIALID CS50_s';
            tnum(c50Filter)=1:sum(c50Filter);
            
            trialTable=table(tnum, 'VariableNames', {'Trial'});
            
            % Stimulus column
            stimulusTable = table(Stimulus.messagesToStimuli(messagesTable.Message), 'VariableNames', {'Stimulus'});
            
            % concatenate tables
            dataTable=struct2table(chunkedData);
            dataTable.Properties.VariableNames = {'Size';'Quality';'GazeX';'GazeY'};
            
            chunkedTable=[stimulusTable, messagesTable, orderTable, numTable, trialTable, dataTable];
            
            pupil.PupilAnalyzer.saveData(proband, chunkedTable, pupil.PupilData.CHUNKED_DATA_MAT);
        end 
        function filter = chunksFilter(obj, proband)
            chunks=proband.pupil.loadChunkedData();
            
            % quality
            chunkQuality=rowfun(@(x) sum(x),chunks,'InputVariables','Quality');
            
            qualityFilter=pupil.PupilAnalyzer.qualityAsOneLength(chunkQuality.Var1) > obj.qualityLengthFilterThreshold;
            qualityFTable = table(qualityFilter, 'VariableNames', {'QualityFilter'});
            
            % gaze
            data = proband.pupil.loadData();
            mX=nanmedian(data.values.GazeX);
            mY=nanmedian(data.values.GazeY);
            stdX=nanstd(data.values.GazeX);
            stdY=nanstd(data.values.GazeY);
            
            gazeX=rowfun(@(x) abs(x-mX)>obj.gazeFilterStdFactor*stdX,chunks,'InputVariables','GazeX');
            gazeY=rowfun(@(x) abs(x-mY)>obj.gazeFilterStdFactor*stdY,chunks,'InputVariables','GazeY');
            
            gazeOut = gazeX.Var1 | gazeY.Var1;
            
            gazeFilter = sum(gazeOut,2) > obj.gazeFilterThreshold;
            gazeFTable = table(gazeFilter, 'VariableNames', {'GazeFilter'});
            
            % length of curve
            curveLength=rowfun(@(x) sum(abs(diff(x))),chunks,'InputVariables','Size');
            curveLengthDist=varfun(@(x) [nanmedian(x), nanstd(x)],[curveLength, chunks(:, 'Message')],'InputVariables','Var1',...
                'GroupingVariables',{'Message'});
            
            clFilter = false(height(chunks),1);
            for i=1:height(curveLengthDist)
                msg=curveLengthDist.Message(i);
                m=curveLengthDist.Fun_Var1(i, 1);
                s=curveLengthDist.Fun_Var1(i, 2);
                msgFilter=chunks.Message==msg;
                
                clFilter(msgFilter) = abs(curveLength.Var1(msgFilter)-m)>min(3.3*s,m);
            end
            
            clFTable = table(clFilter, 'VariableNames', {'CurveLength1stLvlFilter'});
            
            % All
            totalFTable= table(qualityFilter|gazeFilter|clFilter, 'VariableNames', {'TotalFilter'});
            filter = [qualityFTable, gazeFTable, clFTable, totalFTable];
            
            pupil.PupilAnalyzer.saveData(proband, filter, pupil.PupilData.CHUNKS_FILTER_MAT);
        end
    end
    
    methods (Access = private, Static)
        function saveData(proband, data, name)
            debugBatchFile = proband.pupil.prepareMatFilename(name);
            save(debugBatchFile, 'data');
            
            proband.log(['Saving ', name, '...']);
        end
    end
    methods (Static)
        function length = qualityAsOneLength(quality)
            % use this for interpretation of qualitz
            % calculates the length of one gap with this quality
            
            length=round(sqrt(8*quality/2+1)-1);
        end
        function event = extractEvent(rawEvents, eventStartStr, cols, colNames)
            filter=strncmp(rawEvents(:,1), eventStartStr,length(eventStartStr));
            values=str2double(rawEvents(filter,cols));
            startTable=table(cellfun(@(str) str2double(str((end-9+find(str(end-9:end)==' ', 1, 'last')):end)), rawEvents(filter,1)));
            startTable.Properties.VariableNames = {'Start'};
            valuesTable=array2table(values);
            valuesTable.Properties.VariableNames = colNames;
            event=[startTable, valuesTable];
        end
    end
    
end

