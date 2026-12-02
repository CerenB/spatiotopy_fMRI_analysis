function create_pRFlogfiles_01(action)
%% CB edited on 16.10.2018
% Creates logfiles for pRF mrVista analysis
% action == 1 makes stimTR from logfiles
% action == 2 makes stimuli space across time

%% set parameters
subject = 'DaZo';
group = 'SC';
data = '/Volumes/extreme/Cerens_files/fMRI/Spatiotopy_pRF/';
mainpath = fullfile(data, group, subject);

gap = 12.5;
TR = 2.5;
runNb = 8;
stimuliType = 2;

%% dispatch action
switch action
  case 1
    processAction1Logfiles(mainpath, subject, runNb, gap, TR);
  case 2
    processAction2Stimuli(mainpath, subject, stimuliType, runNb);
end

end

function processAction1Logfiles(mainpath, subject, runNb, gap, TR)
%% create stimulus order from logfiles

for iRun = 1:runNb
  logfileName = [subject, '_fMRI_pRF_', num2str(iRun)];
  load(fullfile(mainpath, 'logfiles/fMRI/', logfileName), 'rndNum_p');
  
  stimOrder = createStimOrder(rndNum_p, gap, TR);
  
  newMatFile = [subject, '_logfile', num2str(iRun)];
  save(fullfile(mainpath, 'logfiles', newMatFile), 'rndNum_p', 'stimOrder');
end

end

function stimOrder = createStimOrder(rndNum_p, gap, TR)
%% assemble stimulus order with gaps

zeroArray = zeros(round(gap / TR), 1);
stimulusArray = reshape(repmat(rndNum_p, [2, 1]), 1, length(rndNum_p) * 2);
stimulusArrayWithZeros = stimulusArray';

tempArray = [stimulusArrayWithZeros(1:48); zeroArray];
tempArray = [tempArray; stimulusArrayWithZeros(49:96); zeroArray];
stimOrder = [tempArray; stimulusArrayWithZeros(97:end); zeroArray; 0];

end

function processAction2Stimuli(mainpath, subject, stimuliType, runNb)
%% create stimulus images

if stimuliType == 1
  processCircularStimuli(mainpath, subject, runNb);
elseif stimuliType == 2
  processGridStimuli(mainpath, subject);
end

end

function processCircularStimuli(mainpath, subject, runNb)
%% create circular stimulus images for each run

radius = 10;
gridDimension = 101;
myGrid = linspace(-70, 70, gridDimension);
[x, y] = meshgrid(myGrid, -myGrid);

center_90deg = 60;
center_45deg = center_90deg / sqrt(2);

for iRun = 1:runNb
  matFile = [subject, '_logfile', num2str(iRun)];
  load(fullfile(mainpath, 'logfiles', matFile), 'stimOrder');
  
  frameNb = length(stimOrder);
  stimImg = zeros(gridDimension * gridDimension, frameNb);
  
  for iFrame = 1:frameNb
    C = getCircleForStimulus(stimOrder(iFrame), x, y, radius, center_90deg, center_45deg);
    if stimOrder(iFrame) ~= 9
      stimImg(C, iFrame) = 1;
    end
  end
  
  images = reshape(stimImg, gridDimension, gridDimension, frameNb);
  
  newMatFile = ['images_pRF_run', num2str(iRun), '_r', num2str(radius)];
  save(fullfile(mainpath, 'Stimuli', newMatFile), 'images');
end

end

function getCircleForStimulus(stimId, x, y, radius, center_90, center_45)
%% Get circle mask for each of 8 stimulus positions
% Creates a boolean mask for circular region containing stimulus at given angle:
% 1=UP(90°), 2=RU(45°), 3=RIGHT(0°), 4=RD(315°), 5=DOWN(270°), 6=LD(225°), 7=LEFT(180°), 8=LU(135°)

switch stimId
  case 1  % UP
    C = sqrt((x).^2 + (y - center_90).^2) <= radius;
  case 2  % RU
    C = sqrt((x - center_45).^2 + (y - center_45).^2) <= radius;
  case 3  % RIGHT
    C = sqrt((x - center_90).^2 + (y).^2) <= radius;
  case 4  % RD
    C = sqrt((x - center_45).^2 + (y + center_45).^2) <= radius;
  case 5  % DOWN
    C = sqrt((x).^2 + (y + center_90).^2) <= radius;
  case 6  % LD
    C = sqrt((x + center_45).^2 + (y + center_45).^2) <= radius;
  case 7  % LEFT
    C = sqrt((x + center_90).^2 + (y).^2) <= radius;
  case 8  % LU
    C = sqrt((x + center_45).^2 + (y - center_45).^2) <= radius;
  otherwise
    C = false(size(x));
end

end

function processGridStimuli(mainpath, subject)
%% create grid-based stimulus images

iRun = 1;
matFile = [subject, '_logfile', num2str(iRun)];
load(fullfile(mainpath, 'logfiles', matFile), 'stimOrder');

frameNb = length(unique(stimOrder));
gridDimension = 5;

stimImg = zeros(gridDimension, gridDimension, frameNb);

for iFrame = 1:frameNb
  stimImg = setGridStimulus(stimImg, iFrame, gridDimension);
end

images = stimImg;
save(fullfile(mainpath, 'Stimuli', 'images_pRF'), 'images');

end

function stimImg = setGridStimulus(stimImg, frameIdx, gridDim)
%% set grid position for stimulus frame

gridPos = [1, 3; 2, 4; 3, 5; 4, 4; 5, 3; 4, 2; 3, 1; 2, 2];

if frameIdx <= size(gridPos, 1)
  row = gridPos(frameIdx, 1);
  col = gridPos(frameIdx, 2);
  stimImg(row, col, frameIdx) = 1;
end

end