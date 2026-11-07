%==========================================================================
%
% Trade and Climate Policy Interactions:
% The Case of an EU-India FTA and a Carbon Border Adjustment Mechanism
%
% Journal:  International Economics
% Author:   Gero Dasbach
%
% CBAM_FTA.m -- CBAM x FTA counterfactual: solve the combined scenario
%
%==========================================================================

%==========================================================================
% Data preparation: read the ICIO cube, build Yi3D, Xijs3D, Lijs3D, Dj3D and betas
%==========================================================================

clear all;
run(fullfile(fileparts(mfilename('fullpath')), 'setup.m'));
N=28;   S=22;
% number of regions and sectors

%======================= Read the data from csv-file ======================

% 28*22 = 616 sector-country rows, plus 28 final demand columns = 644

DATA=readtable(fullfile(DIR_MATLAB_INPUTS, 'gross_trade_MATLAB.csv'),'Range','B2:XU617'); 

DATA = table2array(DATA);

Zinit=DATA(1:616,1:616);	
% intermediate input flows, 616 by 616, being 28 countries by 22 sectors

X=DATA(1:616,1:644);	
% Intermediate flows plus final demand, 616 by 644, the last 28 columns hold final demand

Rinit=sum(X,2); 
% Gross output by country and sector, each row summed over destinations and uses

%====================== Make the required corrections =====================

% Treat negative inventory changes INV through X = inv(I-A)*(F+INV)

% Convert the inventory reduction into output of the previous period

% Keep F as in the data, set INV = 0 and recompute X and the flow matrix

FIN=X(1:616, 617:644);  
% Final demand and inventories, final goods only

F=FIN.*(FIN>0); 
% Split final demand into its negative and positive parts, negative entries set to zero

Fsum=sum(F,2); 
% initial final demand (remains the same)

A=Zinit/diag(Rinit+.000001.*(Rinit<=0.000001));    
% Direct input coefficients, with 1e-6 added to zero sectors to avoid NaN

R=(eye(N*S)-A)\(Fsum);  
% compute a new vector of total output under zero decline in inventories

Z=A*diag(R);            
% compute a new matrix of intermediate goods flows   

X=[Z,F];

%======================= Compute the required data ========================

ls=ones(S,1);	l1=ones(1,1);   
% summer vectors

AUX1=kron(eye(N),ls);	
% aux matrix for summation over "k": ijsk -> ijs

AUX2=kron(eye(N),l1);
% aux2 matrix for final demand

AUX=[AUX1;AUX2];
% insert aux2 matrix below aux1 matrix

% Sector-Level Export Flows

% X_ijs = sum_k X_ijks + X_ijkF, intermediate purchases plus final demand

Xijs3D=permute(reshape(X*AUX,S,N,N),[2 3 1]); 
% Xijs, flow of good s from exporter i to importer j, one gravity equation per entry

% Sector-Level Expenditure

% E_j,s = \sum_i X_ij,s

Xjs3D=repmat(sum(Xijs3D,1),[N 1 1]);    
% Xjs, total expenditure of country j on good s, summed over i

% Competitive equilibrium under balanced trade, Y_i = sum_j X_ij = E_i, per exporter and sector

% Aggregate Expenditure 

% E_j = \sum_i,s X_ij,s

Xj3D=repmat(sum(Xjs3D,3),[1 1 S]);  
% Xj, total expenditure of country j, summed over s

% Expenditure Shares

% lambda_ij,s = X_ij,s / \sum_i X_ij,s

Lijs3D=Xijs3D./Xjs3D;	
% lambda cube, elem(i,j,s) is the expenditure share

% Aggregate Revenue, aka Gross Output

Ris3D=permute(repmat(reshape(sum(X,2),S,N),[1 1 N]),[2 3 1]);	
% "cube" w/ elem(i,j,s)=R_is

% Sector-Level Revenue / Income Levels

% R_j,s = \sum_l X_jl,s 

Rjs3D=permute(Ris3D,[2 1 3]);   
% R_js cube, sector-level revenue

Ri3D=repmat(sum(Ris3D,3),[1 1 S]);	
% R_i cube, total output summed over s

Rj3D=permute(Ri3D,[2 1 3]);

% Trade Balances

% Trade imbalances affect the gains from trade through expenditure

Djs3D=Xjs3D-Rjs3D;  
% trade deficit of country j in good s (D>0 means deficit)

Dj3D=repmat(sum(Djs3D,3),[1 1 S]);	
% "cube" w/ elem(i,j,s)=D_j

% Sectoral Trade Elasticity

epsilon=readtable(fullfile(DIR_MATLAB_INPUTS, 'cp2015_theta_l.xlsx'), 'Range', 'B2:B23');

epsilon = table2array(epsilon);



epsilon_s3D=reshape(kron(epsilon',ones(N)),[N,N,S]);

betajs3D=Xjs3D./Xj3D;   
% shares of total expenditures 

Yi3D=Ri3D;  Yj3D=Rj3D;

sigma_s3D=1+epsilon_s3D;
% Trade elasticity epsilon = sigma - 1, sigma the elasticity of substitution across countries

% Save the prepared data
save workspace1_data.mat N S Xijs3D Lijs3D...
    Yi3D Yj3D Dj3D betajs3D sigma_s3D;


%==========================================================================
% Balanced Trade: solve the DEK exercise for the zero trade deficit (D=0)
%==========================================================================

%============================ READ THE DATA ===============================
load workspace1_data.mat;

%============================== SET SHOCKS ================================
tauijs_h3D=ones(N,N,S);

tijs3D = readtable(fullfile(DIR_MATLAB_INPUTS, 'tariffs_bau.csv'), 'Range','B2:XU617'); 

tijs3D = table2array(tijs3D);


tijs3D = reshape(tijs3D, [N, N, S]);

tijs_p3D = readtable(fullfile(DIR_MATLAB_INPUTS, 'tariffs_bau.csv'), 'Range','B2:XU617'); 

tijs_p3D = table2array(tijs_p3D);

tijs_p3D = reshape(tijs_p3D, [N, N, S]);


Dj_h3D=zeros(N,N,S);    % trade deficits are reduced to zero 
% (D'/D = 0 <=> D' = 0)


%============================= SET PARAMETERS =============================
X0=ones(N,1);
mu=1;

%============================= SOLVE THE MODEL ============================
syst=@(X) DEK_TRF_SYSTEM_N1(X, N ,S, mu, Yi3D, Dj3D, Dj_h3D, betajs3D,...
    sigma_s3D, tijs3D, tijs_p3D, tauijs_h3D, Lijs3D);
options = optimset('Display','iter','Algorithm','trust-region-dogleg',...
    'MaxFunEvals',50000000,'MaxIter',100000,'TolFun',1e-10,'TolX',1e-10, ...
    'DiffMaxChange', 1e-10);
[x_fsolve,fval_fsolve]=fsolve(syst, X0, options);
fprintf('[%s] max residual after fsolve: %.2e\n', mfilename, max(abs(fval_fsolve)));


% Save the solution w^i as a "cube"
wi_h=x_fsolve((end-N+1):end,1);
wi_h3D=repmat(wi_h,[1 N S]);

%=========================== SAVE THE SOLUTION ============================
save workspace2_zero_deficit_wages.mat N S mu sigma_s3D wi_h3D Lijs3D


%==========================================================================
% Balanced trade: regenerate the data from the zero-deficit solution, D = 0
%==========================================================================
clear all;
run(fullfile(fileparts(mfilename('fullpath')), 'setup.m'));

% All variables in the loaded data are "cubes" NxNxS: (i,j,s)
load workspace1_data.mat;
load workspace2_zero_deficit_wages.mat

wj_h3D=permute(wi_h3D,[2 1 3]);
tauijs_h3D=ones(N,N,S);   % "cube" of tau_ijs_hat's

tijs3D = readtable(fullfile(DIR_MATLAB_INPUTS, 'tariffs_bau.csv'), 'Range','B2:XU617'); 

tijs3D = table2array(tijs3D);

tijs3D = reshape(tijs3D, [N, N, S]);

tijs_p3D = readtable(fullfile(DIR_MATLAB_INPUTS, 'tariffs_bau.csv'), 'Range','B2:XU617'); 

tijs_p3D = table2array(tijs_p3D);

tijs_p3D = reshape(tijs_p3D, [N, N, S]);

Dj_h3D=zeros(N,N,S);
phiijs3D=tauijs_h3D.*(1+tijs_p3D)./(1+tijs3D);  % ratio of shipping costs 
% (trans+tariffs): t'/t

% 1. Compute lambda_hat_ijs after setting D=0
Lijs_h3D_numerator = ((phiijs3D.*wi_h3D).^(1-sigma_s3D));
Lijs_h3D_denominator =  repmat(sum(Lijs3D.*Lijs_h3D_numerator,1),[N 1 1]);
Lijs_h3D = Lijs_h3D_numerator./Lijs_h3D_denominator;

% 2. Compute "new" lambda_ijs (for D=0)
Lijs_new3D=Lijs3D.*Lijs_h3D;

% 3. Compute "new" Y_i (for D=0)
Yi_new3D=Yi3D.*wi_h3D;  % making use of Y^i=w^i

% 4. Compute Pi and Pi'
pi_i_p = betajs3D.*tijs_p3D./(1+tijs_p3D) .* Lijs_new3D;
pi_i_p3D = repmat(sum(sum(pi_i_p,3),1),[N 1 S]);

pi_i = betajs3D.*tijs3D./(1+tijs3D) .* Lijs3D;
pi_i3D = repmat(sum(sum(pi_i,3),1),[N 1 S]);


% 5. Compute Ejs, Ejs*E^js, and E^js
Ejs3D=betajs3D.*(Yj3D+Dj3D) ./ (1- pi_i3D);  % Ejs
EjsEjs_h3D=betajs3D.*(wj_h3D.*Yj3D+Dj_h3D.*Dj3D.*(wj_h3D.^mu)) ./ ...
    (1 - pi_i_p3D); % Ejs*E^js
Ejs_h3D=EjsEjs_h3D./Ejs3D;  % E^js


% 6. Compute Xijs_h3D and Xijs_new3D
Xijs_h3D=Lijs_h3D.*Ejs_h3D;
Xijs_new3D=Xijs_h3D.*Xijs3D;
Dj_new3D=zeros(N,N,S);

% Save the zero-deficit data
save workspace3_zero_deficit_data.mat N S mu Yi_new3D...
    Xijs_new3D Lijs_new3D Dj_new3D sigma_s3D betajs3D

% Write the baseline flows
dlmwrite('cbam_fta_Xijs_new_3D.csv', Xijs_new3D, 'delimiter', ',', 'precision', 16);


%~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
%                  Scenario 3: CBAM and FTA together
%~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
% ------------- Load the zero-deficit data
load workspace3_zero_deficit_data.mat;
Dj3D=Dj_new3D;      
Lijs3D=Lijs_new3D;
Yi3D=Yi_new3D;      

% Tariff files come from code/20_tariffs_creation.R, WITS UNCTAD TRAINS applied rates 2014

% Initial tariffs: BAU; 50_results.R compares this equilibrium with the CBAM one

tijs3D = readtable(fullfile(DIR_MATLAB_INPUTS, 'tariffs_bau.csv'), 'Range','B2:XU617'); 

tijs3D = table2array(tijs3D);

tijs3D = reshape(tijs3D, [N, N, S]);

% New tariffs: CBAM combined with the Scenario 1c FTA cuts of Gallina et al. (2020)

tijs_p3D = readtable(fullfile(DIR_MATLAB_INPUTS, 'tariffs_cbam_fta.csv'), 'Range','B2:XU617'); 

tijs_p3D = table2array(tijs_p3D);

tijs_p3D = reshape(tijs_p3D, [N, N, S]);

% Changes in transportation costs
tauijs_h3D=ones(N,N,S);
% Other parameters
Dj_h3D=zeros(N,N,S);
X0=ones(N,1);

% ------------- Compute a new equilibrium for the system
syst=@(X) DEK_TRF_SYSTEM_N1(X, N ,S, mu, Yi3D, Dj3D, Dj_h3D, betajs3D, ...
    sigma_s3D, tijs3D, tijs_p3D, tauijs_h3D, Lijs3D);
options=optimset('Display','iter','Algorithm', 'trust-region-dogleg',...
    'MaxFunEvals',50000000,'MaxIter',100,'TolFun',1e-10,'TolX',1e-10); 
[x_fsolve,fval_fsolve]=fsolve(syst, X0, options);
fprintf('[%s] max residual after fsolve: %.2e\n', mfilename, max(abs(fval_fsolve)));
wi_h=abs(x_fsolve((end-N+1):end,1));
wi_h3D=repmat(wi_h,[1 N S]);
% One expenditure share, total absorption, in market clearing and in the price index
[wj_h, Pj_h, Ej_h, Cj_h]=DEK_WELFARE2_N1(wi_h3D, N , S, mu, Yi3D,...
    Dj3D, Dj_h3D, betajs3D, betajs3D, sigma_s3D,...
    tijs3D, tijs_p3D, tauijs_h3D, Lijs3D);
RESULT_SAVE=Cj_h;

% Save the wage changes under the new tariffs for the trade effects below
save workspace4_scenario_wages.mat wi_h3D

dlmwrite('cbam_fta_result_save.csv', RESULT_SAVE, 'delimiter', ',', 'precision', 16);

%==========================================================================
% Trade effects under the new tariffs, CBAM-FTA, from the zero-deficit solution
%==========================================================================
clear all;
run(fullfile(fileparts(mfilename('fullpath')), 'setup.m'));

% The zero-deficit data and the wage changes solved under the new tariffs
load workspace3_zero_deficit_data.mat;
load workspace4_scenario_wages.mat;
Dj3D=Dj_new3D;
Lijs3D=Lijs_new3D;
Yi3D=Yi_new3D;
Xijs3D=Xijs_new3D;
Yj3D=permute(Yi3D,[2 1 3]);

% All loaded variables are N by N by S cubes, (i,j,s)

wj_h3D=permute(wi_h3D,[2 1 3]);
tauijs_h3D=ones(N,N,S);   % "cube" of tau_ijs_hat's

% Initial tariffs: BAU; 50_results.R compares this equilibrium with the CBAM one

tijs3D = readtable(fullfile(DIR_MATLAB_INPUTS, 'tariffs_bau.csv'), 'Range','B2:XU617'); 

tijs3D = table2array(tijs3D);

tijs3D = reshape(tijs3D, [N, N, S]);

% New tariffs: CBAM combined with the Scenario 1c FTA cuts of Gallina et al. (2020)

tijs_p3D = readtable(fullfile(DIR_MATLAB_INPUTS, 'tariffs_cbam_fta.csv'), 'Range','B2:XU617'); 

tijs_p3D = table2array(tijs_p3D);

tijs_p3D = reshape(tijs_p3D, [N, N, S]);

Dj_h3D=zeros(N,N,S);
phiijs3D=tauijs_h3D.*(1+tijs_p3D)./(1+tijs3D);  % ratio of shipping costs 
% (trans+tariffs): t'/t

% 1. Compute lambda_hat_ijs under the new tariffs
Lijs_h3D_numerator = ((phiijs3D.*wi_h3D).^(1-sigma_s3D));
Lijs_h3D_denominator =  repmat(sum(Lijs3D.*Lijs_h3D_numerator,1),[N 1 1]);
Lijs_h3D = Lijs_h3D_numerator./Lijs_h3D_denominator;

% 2. Compute "new" lambda_ijs
Lijs_new3D=Lijs3D.*Lijs_h3D;

% 3. Compute Pi and Pi'
pi_i_p = betajs3D.*tijs_p3D./(1+tijs_p3D) .* Lijs_new3D;
pi_i_p3D = repmat(sum(sum(pi_i_p,3),1),[N 1 S]);

pi_i = betajs3D.*tijs3D./(1+tijs3D) .* Lijs3D;
pi_i3D = repmat(sum(sum(pi_i,3),1),[N 1 S]);


% 4. Compute Ejs, Ejs*E^js, and E^js
Ejs3D=betajs3D.*(Yj3D+Dj3D) ./ (1- pi_i3D);  % Ejs
EjsEjs_h3D=betajs3D.*(wj_h3D.*Yj3D+Dj_h3D.*Dj3D.*(wj_h3D.^mu)) ./ ...
    (1 - pi_i_p3D); % Ejs*E^js
Ejs_h3D=EjsEjs_h3D./Ejs3D;  % E^js


% 5. Compute Xijs_h3D and Xijs_new3D
Xijs_h3D=Lijs_h3D.*Ejs_h3D;
Xijs_new3D=Xijs_h3D.*Xijs3D;

dlmwrite('cbam_fta_Xijs_new_tariffs_3D.csv', Xijs_new3D, 'delimiter', ',', 'precision', 16);
