%==========================================================================
%
% Trade and Climate Policy Interactions:
% The Case of an EU-India FTA and a Carbon Border Adjustment Mechanism
%
% Journal:  International Economics
% Author:   Gero Dasbach
%
% master.m -- Solve the three counterfactual scenarios in sequence
%
%==========================================================================

% Purpose:  Run BAU_CBAM.m, BAU_FTA.m and CBAM_FTA.m
% Inputs:   input/matlab_inputs/ (from R scripts 10 to 30)
% Outputs:  nine csv files in matlab/, three for each scenario
% Requires: Optimization Toolbox; call as run('matlab/master.m') from the project folder

% Move to matlab/ whatever the working directory
this_file       = mfilename('fullpath');
[matlab_dir, ~] = fileparts(this_file);
cd(matlab_dir);

fprintf('\n');
fprintf('================================================================\n');
fprintf('Trade and Climate Policy Interactions - MATLAB solver\n');
fprintf('================================================================\n');
fprintf('\n');

% Solve the BAU-CBAM scenario
run('BAU_CBAM.m');

% Solve the BAU-FTA scenario
run('BAU_FTA.m');

% Solve the CBAM-FTA scenario
run('CBAM_FTA.m');

%% ----- Done -----------------------------------------------------------------

fprintf('\n');
fprintf('================================================================\n');
fprintf('MATLAB solver complete.\n');
fprintf('\n');
fprintf('NEXT STEP. Switch to R and run code/00_master_results.R.\n');
fprintf('================================================================\n');
