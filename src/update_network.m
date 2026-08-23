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
% Its destination volume depends on the difference between the market potential
% of the new and old importer:
%
%   W_star
%       = W_old * [1 + (wHat_k - wHat_j)]
%
% Therefore:
%
%   wHat_k > wHat_j
%       -> destination volume is higher than old volume
%
%   wHat_k = wHat_j
%       -> destination volume equals old volume
%
%   wHat_k < wHat_j
%       -> destination volume is lower than old volume
%
% Since both market-potential values lie in [0,1], the destination-volume multiplier
% lies in [0,2].
%
% The new relationship starts at age zero.
%
% Trade-volume adjustment itself is handled separately by
% update_trade_volume_adjustment.m.

A = state.A;
W = state.W;

nextState = state;

%% Work on copies

Anew = A;
Wnew = W;

isAdjusting = state.isAdjusting;

adjustmentAge = state.adjustmentAge;

adjustmentStartWeight = state.adjustmentStartWeight;

adjustmentDestinationWeight = state.adjustmentDestinationWeight;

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
    % Destination trade volume
    %% -------------------------------------------------------------
    %
    % W_star
    %   = W_old * [1 + (wHat_new - wHat_old)]

    destinationMultiplier = ...
        1 ...
        + newMarketPotential ...
        - oldMarketPotential;

    %% Numerical protection

    destinationMultiplier = ...
        min( ...
            max(destinationMultiplier, 0), ...
            2);

    destinationTradeVolume = ...
        oldTradeVolume ...
        .* destinationMultiplier;

    %% -------------------------------------------------------------
    % Remove old relationship
    %% -------------------------------------------------------------

    Anew(i,j,c) = false;

    Wnew(i,j,c) = 0;

    %% Clear old adjustment record

    isAdjusting(i,j,c) = false;

    adjustmentAge(i,j,c) = 0;

    adjustmentStartWeight(i,j,c) = 0;

    adjustmentDestinationWeight(i,j,c) = 0;

    %% -------------------------------------------------------------
    % Create replacement relationship
    %% -------------------------------------------------------------

    Anew(i,k,c) = true;

    Wnew(i,k,c) = ...
        initialNewVolume;

    %% Start adjustment clock at age zero

    adjustmentAge(i,k,c) = 0;

    adjustmentStartWeight(i,k,c) = ...
        initialNewVolume;

    adjustmentDestinationWeight(i,k,c) = ...
        destinationTradeVolume;

    %% Adjustment is needed whenever destination volume differs from starting volume

    isAdjusting(i,k,c) = ...
        abs( ...
            destinationTradeVolume ...
            - initialNewVolume) ...
        > 1e-12;

end

%% Numerical protection

Wnew(Wnew < 0) = 0;

Wnew(~isfinite(Wnew)) = 0;

%% Updated state

nextState.A = Anew;
nextState.W = Wnew;

nextState.isAdjusting = isAdjusting;

nextState.adjustmentAge = adjustmentAge;

nextState.adjustmentStartWeight = adjustmentStartWeight;

nextState.adjustmentDestinationWeight = adjustmentDestinationWeight;

end
