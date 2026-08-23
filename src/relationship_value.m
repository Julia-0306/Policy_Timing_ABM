function [VL, VG, V] = relationship_value( ...
    potentialScores, localMask, globalMask, eL, eG, beta)
% RELATIONSHIP_VALUE
% Evaluates the inclusive local and global opportunity values
% BEFORE the stay/switch decision.
%
% Local relationship value:
%
%   V_i,L^{c,t}
%       = (1/beta) * log(sum_{k in L_i} exp(beta*S_hat_ik^{c,t}))
%         - e_L
%
% Global relationship value:
%
%   V_i,G^{c,t}
%       = (1/beta) * log(sum_{k in G_i} exp(beta*S_hat_ik^{c,t}))
%         - e_G
%
% Overall potential relationship value:
%
%   V_i^{c,t} = max(V_i,L^{c,t}, V_i,G^{c,t})
%
% e_G > e_L reflects the higher cost of global adjustment.

if nargin < 6
    beta = 4.0;
end

assert(isfinite(beta) && beta > 0, ...
    "Choice sensitivity beta must be positive and finite.");

assert(eG > eL, ...
    "Global switching cost eG must exceed local switching cost eL.");

%% Local relationship value

if any(localMask)

    localScores = potentialScores(localMask);
    localMaximum = max(localScores);

    VL = localMaximum ...
        + log(sum(exp(beta .* (localScores - localMaximum)))) ./ beta ...
        - eL;

else

    VL = -Inf;

end

%% Global relationship value

if any(globalMask)

    globalScores = potentialScores(globalMask);
    globalMaximum = max(globalScores);

    VG = globalMaximum ...
        + log(sum(exp(beta .* (globalScores - globalMaximum)))) ./ beta ...
        - eG;

else

    VG = -Inf;

end

%% Overall potential relationship value

V = max(VL, VG);

end
