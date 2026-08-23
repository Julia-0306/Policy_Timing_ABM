function nextState = update_network(state, switchDecisions)
% UPDATE_NETWORK
% Applies all partner-switching decisions simultaneously.
%
%   A^{c,t} -> A^{c,t+1}
%   W^{c,t} -> W^{c,t+1}
%
% -------------------------------------------------------------------------
% ONE-FOR-ONE REPLACEMENT
% -------------------------------------------------------------------------
%
% Every dissolved relationship is replaced by one distinct new relationship.
% Therefore switching does not mechanically reduce the number of active
% links.
%
% -------------------------------------------------------------------------
% TRADE-VOLUME ADJUSTMENT
% -------------------------------------------------------------------------
%
% If exporter i replaces importer j with importer k:
%
%   W_new,0 = W_old
%
% The new relationship initially inherits the realized trade volume of
% the relationship it replaces.
%
% Its target volume depends on the difference between the market potential
% of the new and old importer:
%
%   W_target
%       = W_old * [1 + (wHat_k - wHat_j)]
%
% Therefore:
%
%   wHat_k > wHat_j
%       -> target volume is higher than old volume
%
%   wHat_k = wHat_j
%       -> target volume equals old volume
%
%   wHat_k < wHat_j
%       -> target volume is lower than old volume
%
% Since both market-potential values lie in [0,1], the target multiplier
% lies in [0,2].
%
% The new relationship starts at age zero.
%
% Trade-volume adjustment itself is handled separately by
% update_trade_recovery.m.

A = state.A;
W = state.W;

nextState = state;

%% Work on copies

Anew = A;
Wnew = W;

isRecovering = state.isRecovering;

recoveryAge = state.recoveryAge;

recoveryStartWeight = state.recoveryStartWeight;

recoveryTargetWeight = state.recoveryTargetWeight;

%% Apply switching decisions

for q = 1:numel(switchDecisions)

    i = ...
        switchDecisions(q).i;

    j = ...
        switchDecisions(q).oldPartner;

    k = ...
        switchDecisions(q).newPartner;

    c = ...
        switchDecisions(q).commodity;

    oldMarketPotential = ...
        switchDecisions(q).oldMarketPotential;

    newMarketPotential = ...
        switchDecisions(q).newMarketPotential;

    %% Validate market potentials

    assert( ...
        oldMarketPotential >= 0 && ...
        oldMarketPotential <= 1, ...
        "Old importer market potential must lie in [0,1].");

    assert( ...
        newMarketPotential >= 0 && ...
        newMarketPotential <= 1, ...
        "New importer market potential must lie in [0,1].");

    %% Pre-switch realized trade volume

    oldTradeVolume = ...
        W(i,j,c);

    %% -------------------------------------------------------------
    % Initial volume
    %% -------------------------------------------------------------
    %
    % The new relationship starts with the realized volume of the
    % relationship it replaces.

    initialNewVolume = ...
        oldTradeVolume;

    %% -------------------------------------------------------------
    % Target trade volume
    %% -------------------------------------------------------------
    %
    % W_target
    %   = W_old * [1 + (wHat_new - wHat_old)]

    targetMultiplier = ...
        1 ...
        + newMarketPotential ...
        - oldMarketPotential;

    %% Numerical protection

    targetMultiplier = ...
        min( ...
            max(targetMultiplier, 0), ...
            2);

    targetTradeVolume = ...
        oldTradeVolume ...
        .* targetMultiplier;

    %% -------------------------------------------------------------
    % Remove old relationship
    %% -------------------------------------------------------------

    Anew(i,j,c) = false;

    Wnew(i,j,c) = 0;

    %% Clear old adjustment record

    isRecovering(i,j,c) = false;

    recoveryAge(i,j,c) = 0;

    recoveryStartWeight(i,j,c) = 0;

    recoveryTargetWeight(i,j,c) = 0;

    %% -------------------------------------------------------------
    % Create replacement relationship
    %% -------------------------------------------------------------

    Anew(i,k,c) = true;

    Wnew(i,k,c) = ...
        initialNewVolume;

    %% Start adjustment clock at age zero

    recoveryAge(i,k,c) = 0;

    recoveryStartWeight(i,k,c) = ...
        initialNewVolume;

    recoveryTargetWeight(i,k,c) = ...
        targetTradeVolume;

    %% Adjustment is needed whenever target differs from starting volume

    isRecovering(i,k,c) = ...
        abs( ...
            targetTradeVolume ...
            - initialNewVolume) ...
        > 1e-12;

end

%% Numerical protection

Wnew(Wnew < 0) = 0;

Wnew(~isfinite(Wnew)) = 0;

%% Updated state

nextState.A = Anew;
nextState.W = Wnew;

nextState.isRecovering = isRecovering;

nextState.recoveryAge = recoveryAge;

nextState.recoveryStartWeight = recoveryStartWeight;

nextState.recoveryTargetWeight = recoveryTargetWeight;

end