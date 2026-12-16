function segmentation(ts_blink, ts_int, outdir)
% SEGMENTATION  Build control and microsleep datasets from preprocessed traces.
%
%   segmentation(ts_blink, ts_int, outdir)
%
%   Inputs
%     ts_blink : struct, one field per subject, downsampled pupil trace with
%                blinks preserved (output of preproc_main.m)
%     ts_int   : struct, one field per subject, blink-interpolated trace
%     outdir   : folder where control_set.mat and microsleep_set.mat are saved
%
%   Outputs (written to outdir)
%     control_set.mat      variable cnt
%     microsleep_set.mat   variable ms
%
%   The function can also be called standalone after loading the two .mat
%   files produced by preproc_main.m:
%       S1 = load(fullfile(datapath,'ts_blink.mat'));
%       S2 = load(fullfile(datapath,'ts_int.mat'));
%       segmentation(S1.ts_blink, S2.ts_int, segdir);

    if nargin < 3
        error('segmentation: ts_blink, ts_int and outdir are required.');
    end

    data_samples = 300; % get time series of 30s
    ms_samples = 10; ms_samples_3 = ms_samples*3; % 10 samples = 1s ; 30 samples = 3s -> Microsleep definition
    ms_samples_5 = ms_samples*5; ms_samples_10 = ms_samples*10; % 5 samples = 5s ; 100 samples = 10s -> Microsleep definition
    all_subs = fieldnames(ts_int);

    % true if x contains a run of at least L consecutive 1s (i.e. a full MS)
    hasRun = @(x, L) any(conv(double(x(:)), ones(L,1), 'valid') == L);

    % Datasets (30s before MS)
    cnt_1_int = []; cnt_3_int = []; cnt_1_blink = []; cnt_3_blink = [];
    ms_1_int = []; ms_3_int = []; ms_1_blink = []; ms_3_blink = [];
    cnt_5_int = []; cnt_10_int = []; cnt_5_blink = []; cnt_10_blink = [];
    ms_5_int = []; ms_10_int = []; ms_5_blink = []; ms_10_blink = [];

    for i = 1:size(all_subs,1)
        subname = all_subs{i};
        ts = ts_blink.(subname);
        blinks = ts <= mean(ts)-std(ts);

        % Control dataset
        j = 301;
        ctrl = blinks(j-data_samples:j-1);  
        if (sum(ctrl==0) >= data_samples*0.5)
            % 1s dataset
            if ~hasRun(ctrl, ms_samples)
                cnt_1_int = cat(1,cnt_1_int, ts_int.(subname)(j-data_samples:j-1)');
                cnt_1_blink = cat(1,cnt_1_blink, ts(j-data_samples:j-1)');
            end
            % 3s dataset
            if ~hasRun(ctrl, ms_samples_3)
                cnt_3_int = cat(1,cnt_3_int, ts_int.(subname)(j-data_samples:j-1)');
                cnt_3_blink = cat(1,cnt_3_blink, ts(j-data_samples:j-1)');
            end
            % 5s dataset
            if ~hasRun(ctrl, ms_samples_5)
                cnt_5_int = cat(1,cnt_5_int, ts_int.(subname)(j-data_samples:j-1)');
                cnt_5_blink = cat(1,cnt_5_blink, ts(j-data_samples:j-1)');
            end
            % 10s dataset
            if ~hasRun(ctrl, ms_samples_10)
                cnt_10_int = cat(1,cnt_10_int, ts_int.(subname)(j-data_samples:j-1)');
                cnt_10_blink = cat(1,cnt_10_blink, ts(j-data_samples:j-1)');
            end
        end

        % Microsleep dataset
        j = data_samples+1;
        aux = 0;
        while j <= size(blinks,1)
            % 1s dataset
            if (j+ms_samples-1 <= size(blinks,1)) && (sum(blinks(j:j+ms_samples-1)==1) == ms_samples) && sum(ts(j+1:end) == 0) ~= size(ts(j+1:end),1)
                ms_1_int = cat(1,ms_1_int, ts_int.(subname)(j-data_samples:j-1)');
                ms_1_blink = cat(1,ms_1_blink, ts(j-data_samples:j-1)');
                aux = 1;
            end
            % 3s dataset
            if (j+(ms_samples_3)-1 <= size(blinks,1)) && (sum(blinks(j:j+(ms_samples_3)-1)==1) == ms_samples_3) && sum(ts(j+1:end) == 0) ~= size(ts(j+1:end),1)
                ms_3_int = cat(1,ms_3_int, ts_int.(subname)(j-data_samples:j-1)');
                ms_3_blink = cat(1,ms_3_blink, ts(j-data_samples:j-1)');
                aux = 1;
            end
            % 5s dataset
            if (j+(ms_samples_5)-1 <= size(blinks,1)) && (sum(blinks(j:j+(ms_samples_5)-1)==1) == ms_samples_5) && sum(ts(j+1:end) == 0) ~= size(ts(j+1:end),1)
                ms_5_int = cat(1,ms_5_int, ts_int.(subname)(j-data_samples:j-1)');
                ms_5_blink = cat(1,ms_5_blink, ts(j-data_samples:j-1)');
                aux = 1;
            end
            % 10s dataset
            if (j+(ms_samples_10)-1 <= size(blinks,1)) && (sum(blinks(j:j+(ms_samples_10)-1)==1) == ms_samples_10) && sum(ts(j+1:end) == 0) ~= size(ts(j+1:end),1)
                ms_10_int = cat(1,ms_10_int, ts_int.(subname)(j-data_samples:j-1)');
                ms_10_blink = cat(1,ms_10_blink, ts(j-data_samples:j-1)');
                aux = 1;
            end

            if aux == 0
                j = j + 1;
            else
                j = find(blinks(j:end) == 0,1,'first') + j - 1;
                aux = 0;
            end
        end
    end

    cnt.s1.int = cnt_1_int; cnt.s1.blink = cnt_1_blink;
    cnt.s3.int = cnt_3_int; cnt.s3.blink = cnt_3_blink;
    cnt.s5.int = cnt_5_int; cnt.s5.blink = cnt_5_blink;
    cnt.s10.int = cnt_10_int; cnt.s10.blink = cnt_10_blink;
    ms.s1.int = ms_1_int; ms.s1.blink = ms_1_blink;
    ms.s3.int = ms_3_int; ms.s3.blink = ms_3_blink;
    ms.s5.int = ms_5_int; ms.s5.blink = ms_5_blink;
    ms.s10.int = ms_10_int; ms.s10.blink = ms_10_blink;

    if ~exist(outdir, 'dir')
        mkdir(outdir);
    end
    save(fullfile(outdir,"control_set.mat"), "cnt")
    save(fullfile(outdir,"microsleep_set.mat"), "ms")
end
