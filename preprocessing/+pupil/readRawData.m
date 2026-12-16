function rawData = readRawData(subject, dataType, eyetrackfile)
            %% Initialize variables.
            delimiter = '\t';
            startRow = 21;
            endRow = inf;

            %% Format string for each line of text:
            %   column1: text (%s)
            %	column2: text (%s)
            %   column3: text (%s)
            %	column4: text (%s)
            %   column5: text (%s)
            %	column6: text (%s)
            %   column7: text (%s)
            %	column8: text (%s)
            %   column9: text (%s)
            %	column10: text (%s)
            % For more information, see the TEXTSCAN documentation.
            formatSpec = '%s%s%s%s%s%s%s%s%s%s%[^\n\r]';

            %% Open the text file.
            fileID = fopen(eyetrackfile,'r');

            %% Read columns of data according to format string.
            % This call is based on the structure of the file used to generate this
            % code. If an error occurs for a different file, try regenerating the code
            % from the Import Tool.
            textscan(fileID, '%[^\n\r]', startRow(1)-1, 'ReturnOnError', false);
            dataArray = textscan(fileID, formatSpec, endRow(1)-startRow(1)+1, 'Delimiter', delimiter, 'EmptyValue' ,NaN,'ReturnOnError', false);
            
            for block=2:length(startRow)
                frewind(fileID);
                textscan(fileID, '%[^\n\r]', startRow(block)-1, 'ReturnOnError', false);
                dataArrayBlock = textscan(fileID, formatSpec, endRow(block)-startRow(block)+1, 'Delimiter', delimiter, 'EmptyValue' ,NaN,'ReturnOnError', false);
                for col=1:length(dataArray)
                    dataArray{col} = [dataArray{col};dataArrayBlock{col}];
                end
            end

            %% Close the text file.
            fclose(fileID);
            
            rawData = [dataArray{:,:}];
        end