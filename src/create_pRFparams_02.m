function create_pRFparams_02(action)
%% CB 18.10.2018 makes params.mat file for the pRF analysis
% CB 07.12.2021 general edit on
% CB 21.04.2026 add stacking runs option (action = 2)
%
% action == 1 prepares 1 averaged images.mat and params.mat files for each run
% action == 2 prepares params/stimulus.seq for average runs

%% set the paths
subject = 'DaZo';
group = 'SC';
data = '/Volumes/extreme/Cerens_files/fMRI/Spatiotopy_pRF/';
mainpath = fullfile(data, group, subject);

%% configuration
do.average = 0;
averageType = 'stacked';
do.stack = 1;
runNb = 8;
tr = 2.5;
frameperiod = tr;
seqTiming = 0:2.5:398;
labelForResponse = 0;
visualise = 0;

%% dispatch to action handler
switch action
  case 1
    processAction1(mainpath, subject, runNb, seqTiming, tr, frameperiod, labelForResponse);
  case 2
    processAction2(mainpath, subject, runNb, do, averageType, seqTiming, tr, frameperiod, visualise);
end

end

function processAction1(mainpath, subject, runNb, seqTiming, tr, frameperiod, labelForResponse)
%% Create individual params/stimulus.seq files from logfiles
% For each run: load stimulus images and logfile, replace zeros with blank label (9),
% optionally apply 1-back response task labeling, and save params.mat with timing

for iRun = 1:runNb
  % Load stimulus images for this run
  matFileName = 'images_pRF';
  load(fullfile(mainpath, 'Stimuli', matFileName), 'images');
  original_stimulus.images = images;
  
  % Load stimulus order from logfile
  matFileName = [subject, '_logfile', num2str(iRun)];
  load(fullfile(mainpath, 'logfiles', matFileName), 'stimOrder');
  
  % Replace zeros (gaps) with label 9 (blank/zero image)
  frames = stimOrder;
  frames(frames == 0) = 9;
  
  % Apply 1-back response task labeling if enabled:
  % labels matching responses (same stim 2 frames apart) as blank
  if labelForResponse
    frames = applyResponseLabeling(stimOrder, frames);
  end
  
  % prepare stimulus and params structures
  original_stimulus.seqtiming = seqTiming;
  original_stimulus.seq = frames;
  
  params.tr = tr;
  params.frameperiod = frameperiod;
  
  load(fullfile(mainpath, 'Stimuli', 'cmap'), 'cmap');
  stimulus.cmap = cmap;
  stimulus.seq = frames;
  stimulus.seqtiming = seqTiming;
  
  % save with appropriate filename
  saveName = getSaveNameAction1(subject, iRun, labelForResponse);
  save(fullfile(mainpath, 'Stimuli', saveName), 'original_stimulus', 'params', 'stimulus');
  
  % visualisation
  figure;
  plot(stimulus.seq);
end

end

function frames = applyResponseLabeling(stimOrder, frames)
%% label button presses to frame 9 (zero image)

for iStim = 3:160
  if stimOrder(iStim) == stimOrder(iStim - 2) && stimOrder(iStim) ~= 9
    frames(iStim) = 9;
  end
end

end

function saveName = getSaveNameAction1(subject, iRun, labelForResponse)
%% generate save filename with optional response suffix

if labelForResponse
  saveName = ['params_tr_run', num2str(iRun), '_response.mat'];
else
  saveName = ['params_tr_run', num2str(iRun), '.mat'];
end

end

function processAction2(mainpath, subject, runNb, do, averageType, seqTiming, tr, frameperiod, visualise)
%% Create averaged/stacked images from individual run params
% Loads stimulus orders from each run's params file, then either:
% - averages images across selected runs (Even/Odd/All), or
% - stacks all runs into a 4D array (runNb x volumeNb dims)

volumeNb = 160;

% Load images and collect stimulus order from all runs
load(fullfile(mainpath, 'Stimuli', 'images_pRF.mat'), 'images');
stimOrder = loadStimulusOrderAllRuns(mainpath, runNb);

% Process images based on mode
if do.average
  % Average across selected runs (Even/Odd/All)
  imagesNew = processAverageImages(images, stimOrder, volumeNb, averageType, runNb);
  saveType = ['average', averageType];
elseif do.stack
  % Stack all runs into 4D array: images(x, y, volume, run)
  imagesNew = processStackedImages(images, stimOrder, volumeNb, runNb);
  saveType = 'stacked';
end

% Visualize if requested
if visualise
  visualizeImages(imagesNew, volumeNb, do);
end

% Save processed images and params
saveProcessedImages(mainpath, imagesNew, stimOrder, saveType, seqTiming, tr, frameperiod, do, volumeNb);

end

function stimOrder = loadStimulusOrderAllRuns(mainpath, runNb)
%% load stimulus order from all individual run params

for iRun = 1:runNb
  matFileName = ['params_tr_run', num2str(iRun)];
  temp = load(fullfile(mainpath, 'Stimuli', matFileName), 'stimulus');
  stimOrder(:, iRun) = temp.stimulus.seq;
end

end

function imagesNew = processAverageImages(images, stimOrder, volumeNb, averageType, runNb)
%% average images across selected runs

averageOrder = getAveragingOrder(averageType, runNb);
imagesNew = zeros([size(images, 1), size(images, 2), volumeNb]);

for iRun = averageOrder
  for iVol = 1:volumeNb
    imagesNew(:, :, iVol) = imagesNew(:, :, iVol) + images(:, :, stimOrder(iVol, iRun));
  end
end

imagesNew = imagesNew / max(imagesNew(:));

end

function averageOrder = getAveragingOrder(averageType, runNb)
%% get run indices for averaging

switch averageType
  case 'Even'
    averageOrder = 2:2:7;
  case 'Odd'
    averageOrder = 1:2:7;
  case 'All'
    averageOrder = 1:runNb;
  otherwise
    averageOrder = 1:runNb;
end

end

function imagesNew = processStackedImages(images, stimOrder, volumeNb, runNb)
%% stack images from all runs into 4D array

imagesNew = zeros([size(images, 1), size(images, 2), volumeNb, runNb]);

for iRun = 1:runNb
  for iVol = 1:volumeNb
    imagesNew(:, :, iVol, iRun) = images(:, :, stimOrder(iVol, iRun));
  end
end

end

function visualizeImages(imagesNew, volumeNb, do)
%% display images sequentially

figure;

if do.stack
  [nx, ny, nz, nr] = size(imagesNew);
  for iRun = 1:nr
    for iVol = 1:volumeNb
      imagesc(imagesNew(:, :, iVol, iRun), [0 1]);
      drawnow;
      WaitSecs(0.1);
    end
  end
else
  for iVol = 1:volumeNb
    imagesc(imagesNew(:, :, iVol), [0 1]);
    drawnow;
    WaitSecs(0.1);
  end
end

end

function saveProcessedImages(mainpath, imagesNew, stimOrder, saveType, seqTiming, tr, frameperiod, do, volumeNb)
%% save processed images and params

images = imagesNew;
save(fullfile(mainpath, 'Stimuli', ['images_pRF_', saveType]), 'images');

original_stimulus.images = images;
original_stimulus.seqtiming = seqTiming;

params.tr = tr;
params.frameperiod = frameperiod;

load(fullfile(mainpath, 'Stimuli', 'cmap'), 'cmap');
stimulus.cmap = cmap;

if do.stack
  stimulus.seq = stimOrder;
else
  stimulus.seq = (1:volumeNb)';
end

stimulus.seqtiming = seqTiming;

save(fullfile(mainpath, 'Stimuli', ['params_pRF_', saveType]), ...
     'stimulus', 'params', 'original_stimulus');

end
