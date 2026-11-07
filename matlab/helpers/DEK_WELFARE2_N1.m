function [wj_h, Pj_h, Ej_h, Cj_h]=DEK_WELFARE2_N1(wi_h3D, N , S, mu, Yi3D, Dj3D, Dj_h3D, betajs3D, consjs3D, sigma_s3D, tijs3D, tijs_p3D, tauijs_h3D, Lijs3D)
%
% Trade and Climate Policy Interactions:
% The Case of an EU-India FTA and a Carbon Border Adjustment Mechanism
%
% Journal:  International Economics
% Author:   Gero Dasbach
%
% DEK_WELFARE2_N1.m -- welfare and expenditure changes, with tariffs
%
% Source:   Adapted from the replication code of Costinot and Rodriguez-Clare (2014),
%           Handbook of International Economics, Vol. 4, https://andres.econ.berkeley.edu/
%           Variable names rewritten. No licence on that code, reused with citation.
%
% Returns the changes in wages (wj_h), the inverse price index (Pj_h), expenditure (Ej_h)
% and welfare (Cj_h)

wj_h=wi_h3D(:,1,1);
wj_h3D=permute(wi_h3D,[2 1 3]);
Yj3D=permute(Yi3D,[2 1 3]);

% lambda_hat
phiijs_h3D=tauijs_h3D.*(1+tijs_p3D)./(1+tijs3D);    % changes in tariffs
Lijs_h3D_numerator = ((phiijs_h3D.*wi_h3D).^(1-sigma_s3D));
Lijs_h3D_denominator =  repmat(sum(Lijs3D.*Lijs_h3D_numerator,1),[N 1 1]);
Lijs_h3D = Lijs_h3D_numerator./Lijs_h3D_denominator;

% pi_prime
pi_i_p = betajs3D.*tijs_p3D./(1+tijs_p3D) .* Lijs3D.*Lijs_h3D;
pi_i_p3D = repmat(sum(sum(pi_i_p,3),1),[N 1 S]);

pi_i = betajs3D.*tijs3D./(1+tijs3D) .* Lijs3D;
pi_i3D = repmat(sum(sum(pi_i,3),1),[N 1 S]);


% Compute Ejs, Ejs*E^js, and E^js
Ejs3D=betajs3D.*(Yj3D+Dj3D) ./ (1- pi_i3D);  % Ejs
EjsEjs_h3D=betajs3D.*(wj_h3D.*Yj3D+Dj_h3D.*Dj3D.*(wj_h3D.^mu)) ./ (1 - pi_i_p3D); % Ejs*E^js
Ejs_h3D=EjsEjs_h3D./Ejs3D;  % E^js

Ej_h=(Ejs_h3D(1,:,1))';

% Pj_hat, here the inverse of the change in the price index
idx=find(eye(N));
Lijs_h2D=reshape(Lijs_h3D,N*N,S);
Ljjs_h2D=Lijs_h2D(idx,:);
Ljjs_h3D=permute(repmat(Ljjs_h2D,[1 1 N]),[3 1 2]);
Pj_exponent3D=consjs3D./(1-sigma_s3D);
Pj_h2D=prod(Ljjs_h3D.^Pj_exponent3D,3);
Pj_h=(Pj_h2D(1,:))'./wj_h;

% Cj_hat
Cj_h=Ej_h.*Pj_h;
end