function nextState = update_trade_volume_adjustment( ...
    state, ...
    newlyCreatedLinks, ...
    adjustmentHorizon)
% UPDATE_TRADE_VOLUME_ADJUSTMENT
% Updates trade volumes of surviving replacement relationships toward
% their market-potential-based destination volume.
%
% One model period equals one year.
%
% -------------------------------------------------------------------------
% TRADE-VOLUME ADJUSTMENT RULE
% -------------------------------------------------------------------------
%
% A replacement relationship begins with:
%
%   W_new,0
%
% and has a market-potential-based destination volume:
%
%   W_star
%
% If the relationship survives, trade adjusts linearly:
%
%   W(a)
%       = W_new,0
%         + min(a/H,1)
%           * (W_star - W_new,0)
%
% where:
%
%   a = age of replacement relationship in years
%   H = adjustment horizon in years
%
% The adjustment can operate in either direction:
%
%   W_star > W_new,0
%       -> trade volume grows
%
%   W_star < W_new,0
%       -> trade volume declines
%
% Baseline:
%
%   H = 5
%
% The destination volume is therefore reached after five surviving years.
%
% -------------------------------------------------------------------------
% TIMING CONVENTION
% -------------------------------------------------------------------------
%
% A link formed during the current t -> t+1 transition enters the new
% network at age zero.
%
% It does NOT immediately receive an age-1 adjustment.
%
% At the next annual transition, if it survives, its age increases from
% zero to one and it receives its first adjustment step.

nextState = state;

A = state.A;
W = state.W;

isAdjusting = state.isAdjusting;

adjustmentAge = state.adjustmentAge;

adjustmentStartWeight = state.adjustmentStartWeight;

adjustmentDestinationWeight = state.adjustmentDestinationWeight;

[N,~,C] = size(W);

%% Links created during current transition

createdNow = ...
    false(N,N,C);

for q = 1:numel(newlyCreatedLinks)

    i = ...
        newlyCreatedLinks(q).i;

    k = ...
        newlyCreatedLinks(q).newPartner;

    c = ...
        newlyCreatedLinks(q).commodity;

    createdNow(i,k,c) = true;

end

%% Update surviving adjusting relationships

for c = 1:C

    for i = 1:N

        for j = 1:N

            if ~A(i,j,c)
                continue;
            end

            if ~isAdjusting(i,j,c)
                continue;
            end

            %% Newly created relationship remains age zero

            if createdNow(i,j,c)
                continue;
            end

            %% Increase relationship age

            adjustmentAge(i,j,c) = ...
                adjustmentAge(i,j,c) + 1;

            age = ...
                adjustmentAge(i,j,c);

            startWeight = ...
                adjustmentStartWeight(i,j,c);

            destinationWeight = ...
                adjustmentDestinationWeight(i,j,c);

            %% Linear adjustment

            adjustmentShare = ...
                min( ...
                    age ./ adjustmentHorizon, ...
                    1);

            W(i,j,c) = ...
                startWeight ...
                + adjustmentShare ...
                .* (destinationWeight - startWeight);

            %% Destination volume reached

            if age >= adjustmentHorizon

                W(i,j,c) = ...
                    destinationWeight;

                isAdjusting(i,j,c) = false;

            end

        end

    end

end

%% Numerical protection

W(W < 0) = 0;

W(~isfinite(W)) = 0;

%% Store updated state

nextState.W = W;

nextState.isAdjusting = isAdjusting;

nextState.adjustmentAge = adjustmentAge;

nextState.adjustmentStartWeight = adjustmentStartWeight;

nextState.adjustmentDestinationWeight = adjustmentDestinationWeight;

end
