function locate_RF
%% Calculate RF locations and preferred stimuli across voxels
% Loads pRF model, calculates RF overlap with 8 stimulus positions,
% and determines stimulus preference per voxel

%% Load data
path = '/Users/cerenbattal/Cerens_files/fMRI/Processed/Spatio_pRF/EB/ChSc/Gray/Averages';
cd(path);
m = load('ONEGAUSSIAN_wholebrain-fFit-fFit-fFit.mat');

% Extract RF parameters
x0 = m.model{1}.x0;
y0 = m.model{1}.y0;
sigmaMajor = m.model{1}.sigma.major;
sigmaMinor = sigmaMajor;
theta = 0;
X = m.params.analysis.X;
Y = m.params.analysis.Y;

%% Calculate RFs for all voxels
RF = calculateAllRFs(X, Y, sigmaMajor, sigmaMinor, theta, x0, y0);

%% Map stimulus angles
theta_deg = rad2deg(cart2pol(X, Y));
theta_positive = convertTheta(theta_deg);
stim = mapThetaToStimulus(theta_positive);

%% Calculate normalized RF for each stimulus per voxel
stim_RF = calculateStimulusRF(RF, stim);
stim_RF_per = stim_RF * 100;

%% Determine stimulus preference
thres = 0.125;
[pref_stim, NaN_vx, pref8, pref4] = determineStimulusPreference(stim_RF, thres);

%% Save results
save('preference.mat', 'pref_stim', 'stim_RF', 'theta_positive', 'thres', 'NaN_vx', 'pref8', 'pref4');

toc;
[Results, extra] = calculate_sigma_mini(RF, path);

end

function RF = calculateAllRFs(X, Y, sigmaMajor, sigmaMinor, theta, x0, y0)
%% Calculate RFs for every voxel

tic;
RF = zeros(length(X), length(x0));
for i = 1:length(x0)
  RF(:, i) = rfGaussian2d(X, Y, sigmaMajor(i), sigmaMinor(i), theta, x0(i), y0(i));
end

end

function theta_positive = convertTheta(theta_deg)
%% Convert theta from [-180, 180] to [0, 360]

theta_positive = theta_deg;
theta_positive(theta_deg < 0) = 360 + theta_deg(theta_deg < 0);

end

function stim = mapThetaToStimulus(theta_positive)
%% Map angle to 8 stimulus positions (22.5 degree bins)

limdeg = 22.5;
stim = zeros(size(theta_positive));

ranges = [
  limdeg, 45 + limdeg, 2;
  45 + limdeg, 90 + limdeg, 1;
  90 + limdeg, 135 + limdeg, 8;
  135 + limdeg, 180 + limdeg, 7;
  180 + limdeg, 225 + limdeg, 6;
  225 + limdeg, 270 + limdeg, 5;
  270 + limdeg, 315 + limdeg, 4;
];

for i = 1:size(ranges, 1)
  mask = theta_positive >= ranges(i, 1) & theta_positive < ranges(i, 2);
  stim(mask) = ranges(i, 3);
end

mask = (theta_positive >= 315 + limdeg) | (theta_positive < limdeg);
stim(mask) = 3;

end

function stim_RF = calculateStimulusRF(RF, stim)
%% Calculate normalized RF for each stimulus per voxel
% For each voxel and each of 8 stimulus positions:
% 1. Find which grid points have that stimulus angle
% 2. Sum RF heights for those points
% 3. Normalize by total RF height across all points
% Result: stim_RF(istim, ivox) = proportion of RF overlapping stimulus istim

nVoxels = size(RF, 2);
stim_RF = zeros(8, nVoxels);

for ivox = 1:nVoxels
  temp = RF(:, ivox);
  
  for istim = 1:8
    idx = stim == istim;
    stim_RF(istim, ivox) = sum(temp(idx)) / sum(temp);
  end
end

end

function [pref_stim, NaN_vx, pref8, pref4] = determineStimulusPreference(stim_RF, thres)
%% Determine preferred stimulus for each voxel
% For each voxel:
% - If NaN: mark as NaN (bad voxel)
% - If multiple max values: mark as 9 (non-selective, responsive to all)
% - If >3 stimuli above threshold: mark as 0 (too broadly tuned)
% - Otherwise: record number of above-threshold stimuli and preferred one
%
% Returns:
%   pref_stim(1,:) = number of stimuli above threshold for each voxel
%   pref_stim(2,:) = preferred stimulus ID (0=too broad, 9=non-selective)

nVoxels = size(stim_RF, 2);
pref_stim = zeros(2, nVoxels);
NaN_vx = [];
pref8 = [];
pref4 = [];

count = 1;
count2 = 1;
count3 = 1;

for ivox = 1:nVoxels
  temp = stim_RF(:, ivox);
  
  if isnan(temp(1))
    % Voxel has NaN RF values (bad data)
    pref_stim(1, ivox) = 0;
    pref_stim(2, ivox) = 0;
    NaN_vx(count) = ivox;
    count = count + 1;
    
  else
    % Count stimuli above threshold
    ind = find(temp > thres);
    [~, max_id] = max(temp);
    
    if length(max_id) > 1
      % Multiple stimuli with same max response (non-selective)
      pref_stim(1, ivox) = length(ind);
      pref_stim(2, ivox) = 9;
      pref8(count2) = ivox;
      count2 = count2 + 1;
    else
      % Single maximum response
      pref_stim(1, ivox) = length(ind);
      pref_stim(2, ivox) = max_id;
    end
    
    % Mark as too broadly tuned if >3 stimuli above threshold
    if pref_stim(1, ivox) > 3
      pref_stim(2, ivox) = 0;
      pref4(count3) = ivox;
      count3 = count3 + 1;
    end
  end
end

end
