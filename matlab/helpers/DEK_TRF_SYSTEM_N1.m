function [ERR]=DEK_TRF_SYSTEM_N1(X0, N ,S, mu, Yi3D, Dj3D, Dj_h3D, ...
    betajs3D, sigma_s3D, tijs3D, tijs_p3D, tauijs_h3D, Lijs3D)
%
% Trade and Climate Policy Interactions:
% The Case of an EU-India FTA and a Carbon Border Adjustment Mechanism
%
% Journal:  International Economics
% Author:   Gero Dasbach
%
% DEK_TRF_SYSTEM_N1.m -- excess-demand system in changes, with tariffs
%
% Source:   Adapted from the replication code of Costinot and Rodriguez-Clare (2014),
%           Handbook of International Economics, Vol. 4, https://andres.econ.berkeley.edu/
%           Variable names rewritten. No licence on that code, reused with citation.
%

% Excess demand of the tariff system; _h is hat, _p is prime, 3D a cube ordered (i,j,s)

% Take the modulus, so a negative trial wage cannot produce a complex power
wi_h=abs(X0);
    
% construct 3D cubes from 1D vectors
wi_h3D=repmat(wi_h,[1 N S]);
wj_h3D=permute(wi_h3D,[2 1 3]); 
Yj3D=permute(Yi3D,[2 1 3]);
phiijs3D=tauijs_h3D .* (1 + tijs_p3D)./(1 + tijs3D);  % ratio of shipping costs (variable trade costs tau_hat plus tariffs): t'/t

% Compute the excess demand
Lijs_p3D_numerator = Lijs3D.*((phiijs3D.*wi_h3D).^(1-sigma_s3D));
Lijs_p3D_denominator =  repmat(sum(Lijs_p3D_numerator,1),[N 1 1]);
Lijs_p3D = Lijs_p3D_numerator./Lijs_p3D_denominator;
pi_i_p = betajs3D.*tijs_p3D./(1+tijs_p3D) .* Lijs_p3D;
pi_i_p3D = repmat(sum(sum(pi_i_p,3),1),[N 1 S]);

RHS = (1 ./ (1+tijs_p3D)) .* Lijs_p3D .* ( betajs3D .* (wj_h3D.*Yj3D+Dj3D.*Dj_h3D.*(wj_h3D.^mu)) ./ (1-pi_i_p3D));

ERR = sum(sum(RHS,3),2) - wi_h.*Yi3D(:,1,1);

% Walras' law makes one condition redundant; replace the last by the numeraire
% sum_i Y_i*(w_hat_i - 1) = 0, which holds world labour income constant
ERR(N,1)=sum(Yi3D(:,1,1).*(wi_h-1));

end

