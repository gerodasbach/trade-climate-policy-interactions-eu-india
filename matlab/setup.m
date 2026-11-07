%==========================================================================
%
% Trade and Climate Policy Interactions:
% The Case of an EU-India FTA and a Carbon Border Adjustment Mechanism
%
% Journal:  International Economics
% Author:   Gero Dasbach
%
% setup.m -- paths for the MATLAB scripts, the counterpart of code/00_setup.R
%
% Purpose:  Set the project paths, add helpers/ to the path and move to matlab/;
%           each scenario script runs it after clear all
% Inputs:   input/matlab_inputs/ (six files from R scripts 10 to 30)
% Outputs:  none
%
%==========================================================================

% ---- 1. Move to the folder of this file ------------------------------------
thisFilePath = mfilename('fullpath');
[thisDir, ~, ~] = fileparts(thisFilePath);
cd(thisDir);

% ---- 2. Find the project folder --------------------------------------------
ROOT = fileparts(thisDir);

% ---- 3. Set the paths ------------------------------------------------------
DIR_MATLAB_INPUTS = fullfile(ROOT, 'input', 'matlab_inputs');

% ---- 4. Add helpers/ to the path -------------------------------------------
addpath(fullfile(thisDir, 'helpers'));

% ---- 5. Check that the required inputs are present ------------------------
required_inputs = { ...
    fullfile(DIR_MATLAB_INPUTS, 'gross_trade_MATLAB.csv'); ...
    fullfile(DIR_MATLAB_INPUTS, 'tariffs_bau.csv'); ...
    fullfile(DIR_MATLAB_INPUTS, 'tariffs_fta.csv'); ...
    fullfile(DIR_MATLAB_INPUTS, 'tariffs_cbam.csv'); ...
    fullfile(DIR_MATLAB_INPUTS, 'tariffs_cbam_fta.csv'); ...
    fullfile(DIR_MATLAB_INPUTS, 'cp2015_theta_l.xlsx')};
for k = 1:length(required_inputs)
    if exist(required_inputs{k}, 'file') ~= 2
        error(['setup.m: required input not found:\n  %s\n', ...
               'Run the R scripts 10 to 30 first.'], ...
              required_inputs{k});
    end
end
