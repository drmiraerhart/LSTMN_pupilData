%% install_toolboxes.m
% -------------------------------------------------------------------------
% Checks for (and optionally installs) the MATLAB toolboxes required by the
% LSTMN microsleep-prediction repository.
%
% Required toolboxes and where they are used:
%   - Deep Learning Toolbox                  -> trainNetwork, bilstmLayer,
%                                               sequenceInputLayer, classify,
%                                               trainingOptions (LSTMN_*.m)
%   - Signal Processing Toolbox              -> lowpass (preproc_main.m)
%   - Statistics and Machine Learning Toolbox-> zscore (PupilAnalyzer.m)
%   - Bioinformatics Toolbox                 -> crossvalind (LSTMN_training.m)
%
% Notes
%   - MathWorks toolboxes are normally installed through the Add-On Explorer
%     or the MATLAB Package Manager (mpm); they are not usually shipped as
%     .mltbx files. Option C below is mainly for offline/third-party add-ons.

%% ------------------------------- CONFIG ---------------------------------
TRY_INSTALL   = false;                                  % true = try local .mltbx installs
INSTALLER_DIR = fullfile(pwd, 'toolbox_installers');    % folder containing *.mltbx
OPEN_EXPLORER = false;                                  % true = try to open Add-On Explorer
RECHECK_AFTER_INSTALL = true;                           % re-run detection after installs

%% --------------------------- Required toolboxes -------------------------

required = struct( ...
    'Name', { ...
        'Deep Learning Toolbox', ...
        'Signal Processing Toolbox', ...
        'Statistics and Machine Learning Toolbox', ...
        'Bioinformatics Toolbox'}, ...
    'MpmProduct', { ...
        'Deep_Learning_Toolbox', ...
        'Signal_Processing_Toolbox', ...
        'Statistics_and_Machine_Learning_Toolbox', ...
        'Bioinformatics_Toolbox'}, ...
    'ProbeFunction', { ...
        'trainNetwork', ...
        'lowpass', ...
        'zscore', ...
        'smooth', ...
        'crossvalind'}, ...
    'Reason', { ...
        'LSTM training/classification (trainNetwork, bilstmLayer, classify)', ...
        'lowpass filtering in preproc_main.m', ...
        'zscore in PupilAnalyzer.m', ...
        'smooth in ms_prediction_probability.m', ...
        'crossvalind for 5-fold CV in LSTMN_training.m'});

%% ------------------------ Detect installed toolboxes --------------------
installedNames = {};
try
    v = ver;
    installedNames = {v.Name};
catch
    
end

try
    tb = matlab.addons.toolbox.installedToolboxes;
    if ~isempty(tb)
        installedNames = unique([installedNames, {tb.Name}]);
    end
catch
   
end

%% ------------------------------ Report ----------------------------------
fprintf('\n================= Toolbox check =================\n');
fprintf('%-42s %-10s %-14s\n', 'Toolbox', 'Installed', 'Probe function');
fprintf('%s\n', repmat('-', 1, 70));

missing = {};
for k = 1:numel(required)
    r = required(k);
    isInstalled = any(strcmpi(installedNames, r.Name));
    hasFunc     = exist(r.ProbeFunction, 'file') ~= 0;   %#ok<EXIST>
    if isInstalled || hasFunc
        status = 'yes';
    else
        status = 'NO';
        missing{end+1} = r.Name; 
    end
    fprintf('%-42s %-10s %-14s\n', r.Name, status, r.ProbeFunction);
end
fprintf('%s\n', repmat('-', 1, 70));

if isempty(missing)
    fprintf('All required toolboxes are available. Nothing to do.\n\n');
    return;
end

fprintf('\nMissing toolboxes (%d):\n', numel(missing));
for k = 1:numel(missing)
    idx = find(strcmp({required.Name}, missing{k}), 1);
    fprintf('  - %-42s (%s)\n', missing{k}, required(idx).Reason);
end

%% ------------------- Optional: install from local .mltbx ----------------
if TRY_INSTALL
    fprintf('\nAttempting installation from "%s" ...\n', INSTALLER_DIR);
    if ~exist(INSTALLER_DIR, 'dir')
        fprintf('  [skip] installer folder does not exist.\n');
    else
        files = dir(fullfile(INSTALLER_DIR, '*.mltbx'));
        for k = 1:numel(missing)
            name = missing{k};
            key  = lower(regexprep(name, '[ _-]', ''));   
            target = '';
            for f = 1:numel(files)
                fkey = lower(regexprep(files(f).name, '[ _-]', ''));
                if contains(fkey, key)
                    target = fullfile(INSTALLER_DIR, files(f).name);
                    break;
                end
            end
            if isempty(target)
                fprintf('  [skip] no .mltbx found for %s\n', name);
                continue;
            end
            try
                fprintf('  Installing %s from %s ...\n', name, target);
                matlab.addons.toolbox.installToolbox(target);
                fprintf('  [ok] %s installed.\n', name);
            catch ME
                fprintf('  [fail] %s: %s\n', name, ME.message);
            end
        end
    end
end

%% --------------------- Guidance for manual installation -----------------
fprintf('\nHow to install the missing toolboxes:\n');
fprintf('  Option A (GUI): Home tab -> Add-Ons -> Get Add-Ons, search the name, Install.\n');
fprintf('  Option B (MATLAB Package Manager, mpm):\n');
for k = 1:numel(missing)
    idx = find(strcmp({required.Name}, missing{k}), 1);
    fprintf('      mpm install --product=%s\n', required(idx).MpmProduct);
end
fprintf('  Option C (offline .mltbx):\n');
fprintf('      matlab.addons.toolbox.installToolbox(''<path-to-file>.mltbx'')\n');
fprintf('  Tip: run `mpm list --products` to confirm product ids for your release.\n');

if OPEN_EXPLORER
    try
        matlab.internal.addons.launchers.showExplorer();
    catch
        fprintf('  (Could not open Add-On Explorer automatically; use the Home tab.)\n');
    end
end

%% ---------------------- Optional: re-check after install ----------------
if TRY_INSTALL && RECHECK_AFTER_INSTALL
    fprintf('\nRe-checking after installation ...\n');
    installedNames = {};
    try
        v = ver;
        installedNames = {v.Name};
    catch
    end
    try
        tb = matlab.addons.toolbox.installedToolboxes;
        if ~isempty(tb)
            installedNames = unique([installedNames, {tb.Name}]);
        end
    catch
    end
    stillMissing = {};
    for k = 1:numel(required)
        r = required(k);
        if ~(any(strcmpi(installedNames, r.Name)) || exist(r.ProbeFunction, 'file') ~= 0) 
            stillMissing{end+1} = r.Name;
        end
    end
    if isempty(stillMissing)
        fprintf('All required toolboxes are now available.\n\n');
    else
        fprintf('Still missing: %s\n\n', strjoin(stillMissing, ', '));
    end
end

fprintf('Done.\n\n');
