% Preprocessing of raw pupil data and segmentation into microsleep and
% non-microsleep periods at different thresholds


clear all; clc; warning off

% -------------------- user input required----------
% define the pupil data and the preprocessing pipeline

day = 2; % define train (1) or test (2) set to preprocess
ver = "min_preproc"; % "min_preproc", "filtered" or "rnd" 

ver = string(ver);
if ~ismember(ver, ["min_preproc", "filtered", "rnd"])
    error('Unknown ver "%s": use "min_preproc", "filtered" or "rnd".', ver);
end

% -------------------- set paths -------------------

thisFile = mfilename('fullpath');
if isempty(thisFile)
    thisFile = fullfile(pwd, 'preproc_main');   
end
scriptDir = fileparts(thisFile);                

if exist(fullfile(scriptDir, '+pupil'), 'dir')
    basedir = scriptDir;                        
elseif exist(fullfile(fileparts(scriptDir), '+pupil'), 'dir')
    basedir = fileparts(scriptDir);             
else
    error(['Could not find a +pupil folder next to %s or in its parent. ' ...
           'Add the folder that CONTAINS +pupil to the MATLAB path, e.g. ' ...
           'addpath(''/path/to/lstmn_ms-main/preprocessing'').'], scriptDir);
end

addpath(basedir);
datapath = "/Users/mira_erhart/Desktop/temp/pupil_raw/Day" +string(day);
outdir = fullfile(datapath, "pupildil/"+ver+"/day_"+string(day));

%----------------------- experimental settings--------

NrScans  = 155;
Tot_Scan = 162; 
TR       = 2500; % ms
fs       = 250;  % Hz
n        = 25;   % average over 0.1 s (downsampling factor: 250 Hz -> 10 Hz)
fs_ds    = fs/n; % sampling rate after downsampling (10 Hz)
N        = 10;   % Low pass filtering padding
end_msg  = "end_marker";
star_msg = "pulse_start";

%---------------------- load data files ---------------

subfiles = dir(datapath);

ts_int = struct();
ts_blink = struct();

% Distance up to which the pupil time series is averaged for blink interpolation
start_mean = 0.1;
end_mean = 0.1;
mean_ts = max(1, round(0.02*fs_ds)); 

subfiles = dir(fullfile(datapath, '*.asc')); 
if isempty(subfiles)
    error('No .asc files found in %s', datapath);
end

%----------------------run preprocessing----------

for j = 1:size(subfiles,1)
    aux_data = true;
    pupil_info = struct();
    pupil_ts_raw_strc = struct();
    pupil_ts = [];
    subname = subfiles(j).name(5:11);
    subpath = fullfile(datapath,"sub-"+subname+"_task-rest_run-"+string(day)+"_bold.asc");
    
    pupil_ts_raw_strc = pupil.raw_pupil_extraction(subpath, subname, NrScans, Tot_Scan, TR);
    pupil_ts = pupil_ts_raw_strc.values.Size;
    
    % raw pupill size timeseries
    pupil_info.ts_blink = pupil_ts;
    
    if size(pupil_info.ts_blink(pupil_info.ts_blink==0),1)/size(pupil_info.ts_blink,1) < 0.5

        % Resample (ts_blink_int)
        Size=length(pupil_info.ts_blink);
        a = reshape(cumsum(ones(n,ceil(Size/n)),2),[],1); 
        a(Size+1:end,:)=[];
        pupil_info.ts_blink_downsamp = arrayfun(@(k) mean(pupil_info.ts_blink(k:k+n-1)),1:n:length(a)-n+1)';

        % Interpolate Blinks
        pupil_info.ts_blink_int = pupil_info.ts_blink_downsamp;
        i = 1;
        while i < size(pupil_info.ts_blink_int,1)
            if pupil_info.ts_blink_int(i) == 0
                end_blink = find(pupil_info.ts_blink_int(i:end), 1, 'first') + i - 1;
                if isempty(end_blink) % in case this is the last blink and last till the end of the signal
                    end_blink = size(pupil_info.ts_blink_int,1);
                end
    
                if size(pupil_info.ts_blink_int,1)-end_blink < fs_ds*end_mean
                    ts_aux = pupil_info.ts_blink_int(i-fs_ds*start_mean:i);
                elseif i <= fs_ds*start_mean
                    ts_aux = pupil_info.ts_blink_int(end_blink:end_blink+fs_ds*end_mean);
                else
                    ts_aux = [pupil_info.ts_blink_int(i-fs_ds*start_mean:i);pupil_info.ts_blink_int(end_blink:end_blink+fs_ds*end_mean)];
                end
                
                ts_aux(ts_aux==0) = NaN;
                mean_val = mean(ts_aux,"all","omitnan");

                if i-mean_ts > 0
                    pupil_info.ts_blink_int(i-mean_ts:end_blink+mean_ts) = mean_val;
                else
                    pupil_info.ts_blink_int(1:end_blink+mean_ts) = mean_val;
                end
                i = end_blink + 1;
            else
                i = i + 1;
            end
        end

        % Check for nan samples
        nan_samp = find(isnan(pupil_info.ts_blink_downsamp));
        if ~isempty(nan_samp)
            pupil_info.ts_blink_downsamp(nan_samp) = 0;
        end
        
        nan_samp = find(isnan(pupil_info.ts_blink_int));
        if ~isempty(nan_samp)
            pupil_info.ts_blink_int(nan_samp) = 0;
        end

        % Blink mask
        ts = pupil_info.ts_blink_downsamp;
        blinks = ts <= mean(ts)-std(ts);

        switch ver
            case "min_preproc"
                % Define structures (if no filtering is happening)
                ts_blink.(subname) = pupil_info.ts_blink_downsamp;
                ts_int.(subname) = pupil_info.ts_blink_int;

            case "filtered"
                % low pass filter at 0.1 cut off frequency after downsampling
                sig = pupil_info.ts_blink_downsamp;
                sig_pad = [flipud(sig(1:N)); sig; flipud(sig(end-N+1:end))]; % padding signal to avoid sharp edges
                sig_pad(isnan(sig_pad)) = 0;
                sig_pad_filt = lowpass(sig_pad,0.1,fs_ds);
                ts_blink.(subname) = sig_pad_filt(N+1:end-N);
                ts_blink.(subname)(blinks) = 0;

                sig = pupil_info.ts_blink_int;
                sig_pad = [flipud(sig(1:N)); sig; flipud(sig(end-N+1:end))]; % padding signal to avoid sharp edges
                sig_pad(isnan(sig_pad)) = 0;
                sig_pad_filt = lowpass(sig_pad,0.1,fs_ds);
                ts_int.(subname) = sig_pad_filt(N+1:end-N);

            case "rnd"
                % For random pupil validation
                blink_id = find(blinks);
                pupil_rnd = pupil_info.ts_blink_downsamp;
                mu = randi(ceil(mean(pupil_rnd*2)));
                sigma = randi(ceil(std(pupil_rnd*2)));
                pupil_rnd = random('Normal', mu, sigma,size(pupil_info.ts_blink_downsamp)); 
                pupil_rnd(blink_id) = pupil_info.ts_blink_downsamp(blink_id);

                % Without filtering
                ts_blink.(subname) = pupil_rnd; % pupil_info.ts_blink_downsamp or pupil_rnd depending on how are we processing the data
                ts_int.(subname) = pupil_info.ts_blink_int;
        end
    else
        disp("Subject "+subname+" has more than half of the signal = 0")
    end
end

% ------------------- save to disk ------------------

if ~exist(outdir, 'dir')
    mkdir(outdir);
end
save(fullfile(outdir,"ts_int.mat"), "ts_int")
save(fullfile(outdir,"ts_blink.mat"), "ts_blink")


% --- segment the data into control and microsleep sets 

if ~isempty(fieldnames(ts_blink)) && ~isempty(fieldnames(ts_int))
    segmentation(ts_blink, ts_int, outdir);
else
    warning('No subjects were preprocessed; skipping segmentation.');
end
