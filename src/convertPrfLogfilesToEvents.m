function convertPrfLogfilesToEvents(subjects)
  %
  % Convert the Spatiotopy auditory pRF logfiles (<code>_pRF_<n>.txt) into
  % BIDS events.tsv files, saved next to each bold file in raw/sub-*/func.
  %
  % USAGE::
  %
  %   convertPrfLogfilesToEvents()                  % all subjects
  %   convertPrfLogfilesToEvents({'EB01', 'SC08'})  % selected subjects
  %
  % Each events.tsv contains (sorted by onset):
  %   - one row per 5 s sound: trial_type = position (Up, RU, Right, RD, Down,
  %     LD, Left, LU), the constant "far" in PlayedSound is dropped
  %   - one row per block of 24 sounds: trial_type = block_sound,
  %     onset = onset of the first sound, duration = end of the last sound
  %     minus that onset (~120 s); trial-level columns are n/a on these rows
  %   - the other logfile columns, values copied as they are in the logfile
  %     (Trial# renamed trial_number; Onset is the onset column itself)
  %
  % So one file serves two GLMs: per-position events, or block_sound only.
  %
  % The events file takes the name of the existing bold file
  % (sub-EB01_task-pRF_run-1_bold.nii.gz -> sub-EB01_task-pRF_run-1_events.tsv),
  % so it always pairs with its bold run and replaces the placeholder file.
  %
  % Logfile <-> bold run matching was checked against sub-*_scans.tsv
  % acquisition times (gaps between logfile times = gaps between scans).
  % Exceptions are in getLogfile() below.
  %
  % TO CHECK - run/logfile issues found when matching logfiles to bold runs
  % (logfile save times vs acquisition times in sub-*_scans.tsv):
  %   - sub-SC08 (ElLe): first run excluded (participant confused). BOLD and logfiles
  %     were renumbered down by 1 to maintain 1:1 correspondence (see getLogfile()).
  %   - sub-SC17 (MiGa): pRF_1 aborted after 4 trials -> bold run n uses log n+1
  %     (uses pRF_2 through pRF_8).
  %   - sub-SC16 (MiAr): pRF_9 is a test run (aborted) -> uses default 1:1 mapping
  %     (uses pRF_1 through pRF_7 for bold runs 1-7).
  %   - sub-EB19 (StMa): pRF_1 through pRF_7 are valid, pRF_11-13 are test runs
  %     -> uses default 1:1 mapping (pRF_11-13 ignored).
  %   - sub-SC06 (DaZo): uses default 1:1 mapping (pRF_13 is a test, ignored).
  %   - sub-SC24 (VaOc): run-8 has fewer volumes and is discarded; no events file
  %     generated for it. VaOc_pRF_artifact is from another date (2016-03-09).
  %
  % CB 26.11.2026

  %% paths
  rootDir = '/Volumes/extreme/Cerens_files/fMRI/Spatiotopy_pRF';
  logDir = fullfile(rootDir, 'source', 'logfiles', 'Data');
  rawDir = fullfile(rootDir, 'raw');

  trialsPerBlock = 24;

  %% subjects
  map = subjectMap();
  if nargin < 1 || isempty(subjects)
    subjects = map(:, 1)';
  end
  if ischar(subjects)
    subjects = {subjects};
  end

  taskLabels = {};

  for iSub = 1:numel(subjects)

    subLabel = regexprep(subjects{iSub}, '^sub-', '');
    code = map{strcmp(map(:, 1), subLabel), 2};
    funcDir = fullfile(rawDir, ['sub-' subLabel], 'func');

    boldFiles = dir(fullfile(funcDir, ['sub-' subLabel '_*_bold.nii*']));
    if isempty(boldFiles)
      warning('sub-%s: no bold files in %s', subLabel, funcDir);
      continue
    end

    for iBold = 1:numel(boldFiles)

      boldName = boldFiles(iBold).name;
      run = str2double(regexp(boldName, '_run-(\d+)_', 'tokens', 'once'));
      taskLabels{end + 1} = char(regexp(boldName, '_task-([a-zA-Z0-9]+)_', ...
                                         'tokens', 'once')); %#ok<AGROW>

      logFile = getLogfile(logDir, code, subLabel, run);
      if ~exist(logFile, 'file')
        warning('sub-%s run-%i: no logfile (%s), skipped', subLabel, run, logFile);
        continue
      end

      trials = readLogfile(logFile);
      checkBlocks(trials, trialsPerBlock, subLabel, run);

      [header, rows] = buildEvents(trials, trialsPerBlock);

      eventsName = regexprep(boldName, '_bold\.nii(\.gz)?$', '_events.tsv');
      eventsPath = fullfile(funcDir, eventsName);
      writeTsv(eventsPath, header, rows);

      fprintf('sub-%s run-%i: %s -> %s\n', subLabel, run, ...
              strrep(logFile, [logDir filesep], ''), eventsPath);
    end
  end

  % one events.json at the dataset root per task, describing the columns
  taskLabels = unique(taskLabels);
  for iTask = 1:numel(taskLabels)
    writeEventsSidecar(rawDir, taskLabels{iTask});
  end

end

function map = subjectMap()
  % BIDS label <-> logfile code (participants_reconstruct)
  map = { ...
         'EB01', 'AnBa'; 'EB02', 'AnDe'; 'EB03', 'AnPa'; 'EB04', 'ArRa'; ...
         'EB05', 'ChSc'; 'EB07', 'GiCo'; 'EB08', 'JePa'; 'EB09', 'LuAn'; ...
         'EB10', 'MaPe'; 'EB11', 'MiBo'; 'EB12', 'NiFe'; 'EB14', 'PiFo'; ...
         'EB15', 'SaFr'; 'EB16', 'SaKo'; 'EB17', 'SiDa'; 'EB19', 'StMa'; ...
         'SC01', 'AlSa'; 'SC02', 'AnTo'; 'SC03', 'DaBe'; 'SC04', 'DaCe'; ...
         'SC05', 'DaPr'; 'SC06', 'DaZo'; 'SC08', 'ElLe'; 'SC12', 'GiMa'; ...
         'SC13', 'LaGa'; 'SC15', 'LuVi'; 'SC16', 'MiAr'; 'SC17', 'MiGa'; ...
         'SC19', 'PrKn'; 'SC20', 'RoBo'; 'SC22', 'TeVi'; 'SC23', 'ToLa'; ...
         'SC24', 'VaOc'};
end

function logFile = getLogfile(logDir, code, subLabel, run)
  % Default: <code>_pRF/<code>_pRF_<run>.txt
  %
  % Not used on purpose:
  %   DaZo_pRF_13, StMa_pRF_11-13 : header only (restarts, no trials)
  %   MiAr_pRF_9                  : aborted after 13 trials, before run 1
  %   VaOc_pRF_artifact/          : earlier session (2016-03-09), not in raw
  %   sub-SC24 run-8              : no logfile exists -> skipped with a warning

  subDir = fullfile(logDir, [code '_pRF']);

  switch subLabel
    case 'SC08'
      % First run (participant confused) was excluded from analysis.
      % BIDS BOLD files were renamed down by 1 to match the corrected run numbering:
      %   cd raw/sub-SC08/func/
      %   mkdir -p ../ignore_firstrun_confused/
      %   mv sub-SC08_task-pRF_run-1_bold.nii.gz sub-SC08_task-pRF_run-1_bold.json sub-SC08_task-pRF_run-1_events.tsv ../ignore_firstrun_confused/
      %   for i in {2..8}; do 
      %     mv sub-SC08_task-pRF_run-${i}_bold.nii.gz sub-SC08_task-pRF_run-$((i-1))_bold.nii.gz
      %     mv sub-SC08_task-pRF_run-${i}_bold.json sub-SC08_task-pRF_run-$((i-1))_bold.json
      %     mv sub-SC08_task-pRF_run-${i}_events.tsv sub-SC08_task-pRF_run-$((i-1))_events.tsv
      %   done
      % Logfiles also renumbered to match (ElLe_pRF_2 becomes the new run-1, etc).
      % This simplifies the mapping back to the default 1:1 correspondence.
      name = sprintf('%s_pRF_%i.txt', code, run);

    case 'SC17'
      % MiGa_pRF_1 aborted after 4 trials -> bold run n = log n + 1
      name = sprintf('MiGa_pRF_%i.txt', run + 1);

    case 'SC16'
      % MiAr: 7 bold runs, pRF_9 is a test run (aborted) -> skip it
      % bold run n uses log n (pRF_1 through pRF_7 are valid)
      name = sprintf('MiAr_pRF_%i.txt', run);

    case 'SC06'
      % DaZo: 8 bold runs with matching logs 1-8 (pRF_13 is a test run, ignored)
      name = sprintf('DaZo_pRF_%i.txt', run);

    otherwise
      name = sprintf('%s_pRF_%i.txt', code, run);
  end

  logFile = fullfile(subDir, name);
end

function trials = readLogfile(logFile)
  % Columns: Trial# RT User_response(3 values) Correct_response Correctness
  %          PlayedSound StimulusTime Onetrial Onset
  % Values are kept as strings so they are written exactly as logged.

  lines = strsplit(fileread(logFile), {'\r\n', '\n', '\r'});

  trials = struct('trial_number', {}, 'RT', {}, 'User_response', {}, ...
                  'Correct_response', {}, 'Correctness', {}, ...
                  'PlayedSound', {}, 'StimulusTime', {}, 'Onetrial', {}, ...
                  'Onset', {});

  for iLine = 2:numel(lines) % line 1 = header
    line = strtrim(lines{iLine});
    if isempty(regexp(line, '^\d', 'once')) % skip footer / empty lines
      continue
    end
    tok = strsplit(line);
    if numel(tok) ~= 11
      error('Unexpected number of columns (%i) in %s, line %i', ...
            numel(tok), logFile, iLine);
    end
    trials(end + 1) = struct('trial_number', tok{1}, 'RT', tok{2}, ...
                             'User_response', strjoin(tok(3:5), ' '), ...
                             'Correct_response', tok{6}, ...
                             'Correctness', tok{7}, 'PlayedSound', tok{8}, ...
                             'StimulusTime', tok{9}, 'Onetrial', tok{10}, ...
                             'Onset', tok{11}); %#ok<AGROW>
  end
end

function checkBlocks(trials, trialsPerBlock, subLabel, run)
  % warn if the silent gap is not where the 24-trial blocks expect it
  onsets = str2double({trials.Onset});
  if mod(numel(trials), trialsPerBlock) ~= 0
    warning('sub-%s run-%i: %i trials, not a multiple of %i', ...
            subLabel, run, numel(trials), trialsPerBlock);
  end
  for iTrial = trialsPerBlock:trialsPerBlock:numel(trials) - 1
    if onsets(iTrial + 1) - onsets(iTrial) < 10
      warning('sub-%s run-%i: no silent gap after trial %i', ...
              subLabel, run, iTrial);
    end
  end
end

function [header, rows] = buildEvents(trials, trialsPerBlock)

  logCols = {'trial_number', 'RT', 'User_response', 'Correct_response', ...
             'Correctness', 'PlayedSound', 'StimulusTime', 'Onetrial'};
  header = [{'onset', 'duration', 'trial_type', 'block'}, logCols];

  nTrials = numel(trials);
  nBlocks = ceil(nTrials / trialsPerBlock);
  rows = cell(nTrials + nBlocks, numel(header));
  iRow = 0;

  for iBlock = 1:nBlocks
    idx = (iBlock - 1) * trialsPerBlock + 1:min(iBlock * trialsPerBlock, nTrials);

    % block row
    blockOnset = str2double(trials(idx(1)).Onset);
    blockEnd = str2double(trials(idx(end)).Onset) + ...
               str2double(trials(idx(end)).Onetrial);
    iRow = iRow + 1;
    rows(iRow, :) = [{trials(idx(1)).Onset, sprintf('%.3f', blockEnd - blockOnset), ...
                      'block_sound', num2str(iBlock)}, repmat({'n/a'}, 1, numel(logCols))];

    % sound rows
    for iTrial = idx
      t = trials(iTrial);
      iRow = iRow + 1;
      rows{iRow, 1} = t.Onset;
      rows{iRow, 2} = t.Onetrial;
      rows{iRow, 3} = regexprep(t.PlayedSound, 'far$', '');
      rows{iRow, 4} = num2str(iBlock);
      for iCol = 1:numel(logCols)
        rows{iRow, 4 + iCol} = t.(logCols{iCol});
      end
    end
  end
end

function writeTsv(fileName, header, rows)
  fid = fopen(fileName, 'w');
  if fid < 0
    error('Cannot write %s', fileName);
  end
  cleanup = onCleanup(@() fclose(fid));
  fprintf(fid, '%s\n', strjoin(header, '\t'));
  for iRow = 1:size(rows, 1)
    fprintf(fid, '%s\n', strjoin(rows(iRow, :), '\t'));
  end
end

function writeEventsSidecar(rawDir, taskLabel)

  positions = {'Up', 'RU', 'Right', 'RD', 'Down', 'LD', 'Left', 'LU'};
  levels = struct();
  for iPos = 1:numel(positions)
    levels.(positions{iPos}) = sprintf('5 s pink noise from the %s speaker', ...
                                       positions{iPos});
  end
  levels.block_sound = 'Block of 24 consecutive sounds (all positions)';

  s.onset.Description = 'Onset from the start of the run (logfile column Onset)';
  s.onset.Units = 's';
  s.duration.Description = ['Sound duration (logfile column Onetrial); ', ...
                            'for block_sound: end of last sound minus block onset'];
  s.duration.Units = 's';
  s.trial_type.Description = 'Sound position (PlayedSound without "far"), or block';
  s.trial_type.Levels = levels;
  s.block.Description = 'Block number (24 sounds per block)';
  s.trial_number.Description = 'Trial number (logfile column Trial#)';
  s.RT.Description = 'Response time (logfile column RT)';
  s.RT.Units = 's';
  s.User_response.Description = 'Button codes as logged (logfile column User_response)';
  s.Correct_response.Description = 'Logfile column Correct_response';
  s.Correctness.Description = 'Logfile column Correctness';
  s.PlayedSound.Description = 'Sound file played (logfile column PlayedSound)';
  s.StimulusTime.Description = 'Logfile column StimulusTime';
  s.StimulusTime.Units = 's';
  s.Onetrial.Description = 'Measured trial duration (logfile column Onetrial)';
  s.Onetrial.Units = 's';

  try
    txt = jsonencode(s, 'PrettyPrint', true);
  catch % PrettyPrint needs R2021a+
    txt = jsonencode(s);
  end

  fid = fopen(fullfile(rawDir, ['task-' taskLabel '_events.json']), 'w');
  cleanup = onCleanup(@() fclose(fid));
  fprintf(fid, '%s\n', txt);
end
