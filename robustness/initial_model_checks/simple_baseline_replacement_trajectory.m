%% SIMPLE_BASELINE_REPLACEMENT_TRAJECTORY
% One-commodity, no-adjustment Baseline diagnostic over multiple periods.
%
% PURPOSE
% Check whether the simplified adaptive network settles over time or remains
% dominated by persistent partner replacement.
%
% MODEL
%   - one commodity: palm oil
%   - Baseline only: no regulation
%   - no adjustment
%   - current initialization logic
%   - current stay/switch, local/global, switching-cost, and Softmax logic
%   - synchronous one-for-one replacement
%
% OUTPUT
%   results/robustness/initial_model_checks/simple_baseline_trajectory/
%       replacement_trajectory.csv
%       replacement_trajectory_summary.csv
%       replacement_trajectory.mat
%
% Main diagnostic:
%
%   replacementRate_t = numSwitches_t / numActiveLinks_t
%
% If the replacement rate falls sharply and stabilizes at a low level, the
% high first-period switching can be interpreted as an initialization
% adjustment / burn-in effect.
%
% If the replacement rate remains persistently high, the Baseline dynamics
% themselves may be excessively churn-heavy.

clear;
clc;

%% ------------------------------------------------------------------------
% Paths
%% ------------------------------------------------------------------------

scriptDir = fileparts(mfilename("fullpath"));
projectRoot = fileparts(fileparts(scriptDir));

addpath(fullfile(projectRoot, "src"));
addpath(fullfile(projectRoot, "scenarios"));

dataDir = fullfile(projectRoot, "data");

outputDir = fullfile( ...
    projectRoot, ...
    "results", ...
    "robustness", ...
    "initial_model_checks", ...
    "simple_baseline_trajectory");

if ~exist(outputDir, "dir")
    mkdir(outputDir);
end

%% ------------------------------------------------------------------------
% Reproducibility and inputs
%% ------------------------------------------------------------------------

rng(42, "twister");

data = load_model_data(dataDir);

params.T = 20;
params.p = 0.50;
params.eL = 0.10;
params.eG = 0.20;
params.beta = 4.0;

%% ------------------------------------------------------------------------
% Initialize current benchmark network
%% ------------------------------------------------------------------------

fullState = initialize_network(data);

commodityIndex = 1;
commodityName = string(data.commodity_names(commodityIndex));

state = struct();

state.A = fullState.A(:,:,commodityIndex);
state.W = fullState.W(:,:,commodityIndex);

state.community = fullState.community;
state.Phi = fullState.Phi;
state.distance = fullState.distance;
state.delta = fullState.delta(:,commodityIndex);

state.iso3 = fullState.iso3;
state.country_name = fullState.country_name;
state.commodity_names = commodityName;

clear fullState;

%% ------------------------------------------------------------------------
% Run simplified Baseline trajectory
%% ------------------------------------------------------------------------

results = run_simple_baseline_trajectory(state, params);

%% ------------------------------------------------------------------------
% Build trajectory table
%% ------------------------------------------------------------------------

period = (1:params.T)';

networkFrom = "N(" + string(1:params.T)' + ")";
networkTo   = "N(" + string(2:params.T+1)' + ")";

numActiveLinks = results.numActiveLinks;
numSwitches = results.numSwitches;
replacementRate = results.replacementRate;

numLocalSwitches = results.numLocalSwitches;
numGlobalSwitches = results.numGlobalSwitches;

localShareAmongSwitches = zeros(params.T,1);
globalShareAmongSwitches = zeros(params.T,1);

hasSwitches = numSwitches > 0;

localShareAmongSwitches(hasSwitches) = ...
    numLocalSwitches(hasSwitches) ./ numSwitches(hasSwitches);

globalShareAmongSwitches(hasSwitches) = ...
    numGlobalSwitches(hasSwitches) ./ numSwitches(hasSwitches);

totalTradeFrom = results.totalTrade(1:end-1);
totalTradeTo   = results.totalTrade(2:end);

riskFrom = results.R(1:end-1);
riskTo   = results.R(2:end);

trajectoryTable = table( ...
    period, ...
    networkFrom, ...
    networkTo, ...
    numActiveLinks, ...
    numSwitches, ...
    replacementRate, ...
    numLocalSwitches, ...
    numGlobalSwitches, ...
    localShareAmongSwitches, ...
    globalShareAmongSwitches, ...
    totalTradeFrom, ...
    totalTradeTo, ...
    riskFrom, ...
    riskTo);

trajectoryFile = fullfile( ...
    outputDir, ...
    "replacement_trajectory.csv");

writetable(trajectoryTable, trajectoryFile);

%% ------------------------------------------------------------------------
% Summary
%% ------------------------------------------------------------------------

firstPeriodRate = replacementRate(1);

meanRateFirst5 = mean(replacementRate(1:min(5,params.T)));
meanRateLast5 = mean(replacementRate(max(1,params.T-4):params.T));

minRate = min(replacementRate);
maxRate = max(replacementRate);

finalRate = replacementRate(end);

summaryTable = table( ...
    commodityName, ...
    params.T, ...
    firstPeriodRate, ...
    meanRateFirst5, ...
    meanRateLast5, ...
    finalRate, ...
    minRate, ...
    maxRate, ...
    sum(numSwitches), ...
    mean(replacementRate), ...
    'VariableNames', { ...
        'commodity', ...
        'T', ...
        'firstPeriodReplacementRate', ...
        'meanReplacementRateFirst5', ...
        'meanReplacementRateLast5', ...
        'finalPeriodReplacementRate', ...
        'minReplacementRate', ...
        'maxReplacementRate', ...
        'totalSwitches', ...
        'meanReplacementRate'});

summaryFile = fullfile( ...
    outputDir, ...
    "replacement_trajectory_summary.csv");

writetable(summaryTable, summaryFile);

save( ...
    fullfile(outputDir, "replacement_trajectory.mat"), ...
    "trajectoryTable", ...
    "summaryTable", ...
    "results", ...
    "params", ...
    "commodityIndex", ...
    "commodityName", ...
    "-v7.3");

%% ------------------------------------------------------------------------
% Console
%% ------------------------------------------------------------------------

fprintf("\n============================================================\n");
fprintf(" Simple Baseline Replacement Trajectory\n");
fprintf("============================================================\n\n");

disp(summaryTable);

fprintf("\nPeriod-by-period replacement rates:\n\n");

for t = 1:params.T

    fprintf( ...
        "t=%2d: %3d/%3d links replaced = %6.2f%%\n", ...
        t, ...
        numSwitches(t), ...
        numActiveLinks(t), ...
        100*replacementRate(t));

end

fprintf("\nSaved to:\n  %s\n", outputDir);


%% =========================================================================
% LOCAL FUNCTION
%% =========================================================================

function results = run_simple_baseline_trajectory(state, params)
% RUN_SIMPLE_BASELINE_TRAJECTORY
%
% One commodity, no regulation, no adjustment.
%
% Replacement rule:
% If i replaces j with k, the new link inherits the FULL old trade volume.
%
% This isolates network rewiring from trade-volume adjustment.

T = params.T;

N = size(state.W,1);

results.numSwitches = zeros(T,1);
results.numLocalSwitches = zeros(T,1);
results.numGlobalSwitches = zeros(T,1);
results.numActiveLinks = zeros(T,1);
results.replacementRate = zeros(T,1);

results.totalTrade = zeros(T+1,1);
results.R = zeros(T+1,1);

results.A = cell(T+1,1);
results.W = cell(T+1,1);

results.A{1} = state.A;
results.W{1} = state.W;

results.totalTrade(1) = sum(state.W(:));
results.R(1) = simple_risk(state);

for t = 1:T

    A_t = state.A;
    W_t = state.W;

    nActive = nnz(A_t);

    results.numActiveLinks(t) = nActive;

    %% Importer market potential

    importerTotal = sum(W_t,1)';
    maxImporterTotal = max(importerTotal);

    importPotential = zeros(N,1);

    if maxImporterTotal > 0
        importPotential = importerTotal ./ maxImporterTotal;
    end

    %% Collect switching decisions

    switchDecisions = struct( ...
        "i", {}, ...
        "oldPartner", {}, ...
        "newPartner", {}, ...
        "mode", {});

    localCount = 0;
    globalCount = 0;

    for i = 1:N

        currentPartners = find(A_t(i,:));

        if isempty(currentPartners)
            continue;
        end

        totalExporterTrade = sum(W_t(i,currentPartners));

        if totalExporterTrade <= 0
            continue;
        end

        reservedNewPartners = [];

        for jj = 1:numel(currentPartners)

            j = currentPartners(jj);

            %% Current relationship score

            phiCurrent = double( ...
                state.community(i) == state.community(j));

            observedWeight = ...
                W_t(i,j) ./ totalExporterTrade;

            currentScore = partner_score( ...
                phiCurrent, ...
                state.distance(i,j), ...
                observedWeight, ...
                0, ...
                params.p);

            %% Feasible alternatives

            feasible = true(1,N);

            feasible(i) = false;
            feasible(A_t(i,:)) = false;
            feasible(importPotential' <= 0) = false;

            if ~isempty(reservedNewPartners)
                feasible(reservedNewPartners) = false;
            end

            K_i = find(feasible);

            if isempty(K_i)
                continue;
            end

            %% Potential scores

            potentialScores = zeros(1,numel(K_i));

            for kk = 1:numel(K_i)

                k = K_i(kk);

                phiPotential = double( ...
                    state.community(i) == state.community(k));

                expectedWeight = importPotential(k);

                potentialScores(kk) = partner_score( ...
                    phiPotential, ...
                    state.distance(i,k), ...
                    expectedWeight, ...
                    0, ...
                    params.p);

            end

            %% Local/global opportunity values

            localMask = ...
                state.community(K_i)' == state.community(i);

            globalMask = ...
                ~localMask;

            [VL, VG, V] = relationship_value( ...
                potentialScores, ...
                localMask, ...
                globalMask, ...
                params.eL, ...
                params.eG);

            %% Stay/switch

            shouldSwitch = ...
                stay_switch_decision( ...
                    currentScore, ...
                    V);

            if ~shouldSwitch
                continue;
            end

            %% Adjustment mode

            localCandidates = K_i(localMask);
            globalCandidates = K_i(globalMask);

            [candidatePool, mode] = ...
                select_adjustment_mode( ...
                    localCandidates, ...
                    globalCandidates, ...
                    VL, ...
                    VG);

            if isempty(candidatePool)
                continue;
            end

            %% Partner selection

            selectedMask = ismember(K_i, candidatePool);
            poolScores = potentialScores(selectedMask);

            [newPartner, ~] = select_partner( ...
                candidatePool, ...
                poolScores, ...
                params.beta);

            if isempty(newPartner)
                continue;
            end

            reservedNewPartners(end+1) = newPartner; %#ok<AGROW>

            %% Record decision

            q = numel(switchDecisions) + 1;

            switchDecisions(q).i = i;
            switchDecisions(q).oldPartner = j;
            switchDecisions(q).newPartner = newPartner;
            switchDecisions(q).mode = mode;

            if mode == "local"
                localCount = localCount + 1;
            else
                globalCount = globalCount + 1;
            end

        end

    end

    %% Apply replacements synchronously

    Anew = A_t;
    Wnew = W_t;

    for q = 1:numel(switchDecisions)

        i = switchDecisions(q).i;
        j = switchDecisions(q).oldPartner;
        k = switchDecisions(q).newPartner;

        oldVolume = W_t(i,j);

        Anew(i,j) = false;
        Wnew(i,j) = 0;

        Anew(i,k) = true;
        Wnew(i,k) = oldVolume;

    end

    state.A = Anew;
    state.W = Wnew;

    %% Store

    nSwitch = numel(switchDecisions);

    results.numSwitches(t) = nSwitch;
    results.numLocalSwitches(t) = localCount;
    results.numGlobalSwitches(t) = globalCount;

    results.replacementRate(t) = nSwitch / nActive;

    results.A{t+1} = state.A;
    results.W{t+1} = state.W;

    results.totalTrade(t+1) = sum(state.W(:));
    results.R(t+1) = simple_risk(state);

end

end


function R = simple_risk(state)

W = state.W;
delta = state.delta(:);

N = size(W,1);

riskMatrix = ...
    W ...
    .* repmat(delta,1,N);

R = sum(riskMatrix(:));

end
