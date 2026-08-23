%% SIMPLE_BASELINE_ONE_COMMODITY_NO_ADJUSTMENT
% Simplest executable Baseline version requested for model understanding.
%
% PURPOSE
%   Run the adaptive trade-network model with:
%   - ONE commodity only: palm oil (commodity index 1)
%   - NO regulation
%   - NO trade-volume adjustment
%   - NO adjustment state variables or adjustment procedure in the dynamic run
%
% Benchmark features retained:
%   - 30 country agents
%   - 5 fixed trade communities
%   - 5 outgoing partners per exporter at initialization
%   - community, distance and market-potential scoring
%   - local/global switching costs
%   - benchmark Softmax partner selection
%   - one-for-one partner replacement
%   - synchronous network updating
%
% IMPORTANT
%   This is a separate diagnostic model. It does NOT modify main.m or any
%   benchmark source file.
%
% NO-ADJUSTMENT RULE
%   If exporter i replaces importer j with importer k, the new link
%   immediately inherits the full trade volume of the old link.
%
% OUTPUT
%   results/robustness/simple_baseline_one_commodity/
%       simple_baseline_summary.csv
%       simple_baseline_results.mat
%       simple_baseline_periods.csv

clear;
clc;

%% Paths

scriptDir = fileparts(mfilename("fullpath"));

% Script is located in:
% project_root/robustness/initial_model_checks/
projectRoot = fileparts(fileparts(scriptDir));

addpath(fullfile(projectRoot, "src"));
addpath(fullfile(projectRoot, "scenarios"));

dataDir = fullfile(projectRoot, "data");
outputDir = fullfile(projectRoot, "results", "robustness", ...
    "simple_baseline_one_commodity");

if ~exist(outputDir, "dir")
    mkdir(outputDir);
end

%% Reproducibility

rng(42, "twister");

%% Load model data

data = load_model_data(dataDir);

%% Benchmark behavioural parameters retained

params.T = 20;
params.p = 0.50;        % inactive because Baseline has no regulation
params.eL = 0.10;
params.eG = 0.20;
params.beta = 4.0;

assert(params.eG > params.eL, ...
    "Global switching cost eG must exceed local switching cost eL.");

%% Initialize benchmark network once

fullInitialState = initialize_network(data);

%% Keep one commodity only: palm oil

commodityIndex = 1;
commodityName = string(data.commodity_names(commodityIndex));

state = struct();
state.A = fullInitialState.A(:,:,commodityIndex);
state.W = fullInitialState.W(:,:,commodityIndex);
state.community = fullInitialState.community;
state.Phi = fullInitialState.Phi;
state.distance = fullInitialState.distance;
state.delta = fullInitialState.delta(:,commodityIndex);
state.iso3 = fullInitialState.iso3;
state.country_name = fullInitialState.country_name;
state.commodity_names = commodityName;

clear fullInitialState;

%% Run simple Baseline

results = run_simple_baseline(state, params);

%% Period-level output

period = (0:params.T)';
networkState = "N(" + string(1:params.T+1)' + ")";
fitness = results.F;
risk = results.R;
totalTrade = results.totalTrade;
switches = [NaN; results.numSwitches];
localSwitches = [NaN; results.numLocalSwitches];
globalSwitches = [NaN; results.numGlobalSwitches];

periodTable = table(period, networkState, fitness, risk, totalTrade, ...
    switches, localSwitches, globalSwitches);

writetable(periodTable, fullfile(outputDir, "simple_baseline_periods.csv"));

%% Compact summary

summaryTable = table( ...
    commodityName, ...
    params.T, ...
    results.totalTrade(1), ...
    results.totalTrade(end), ...
    results.R(1), ...
    results.R(end), ...
    results.F(1), ...
    results.F(end), ...
    sum(results.numSwitches), ...
    sum(results.numLocalSwitches), ...
    sum(results.numGlobalSwitches), ...
    'VariableNames', { ...
        'commodity', ...
        'T', ...
        'initialTrade', ...
        'finalTrade', ...
        'initialRisk', ...
        'finalRisk', ...
        'initialFitness', ...
        'finalFitness', ...
        'totalSwitches', ...
        'localSwitches', ...
        'globalSwitches'});

writetable(summaryTable, fullfile(outputDir, "simple_baseline_summary.csv"));

save(fullfile(outputDir, "simple_baseline_results.mat"), ...
    "results", "params", "commodityIndex", "commodityName", ...
    "summaryTable", "periodTable", "-v7.3");

fprintf("\n============================================================\n");
fprintf(" Simple Baseline: One Commodity, No Adjustment\n");
fprintf("============================================================\n\n");
fprintf("Commodity: %s\n", commodityName);
fprintf("Regulation: OFF\n");
fprintf("Adjustment: OFF\n");
fprintf("Switching costs: ON (benchmark values)\n");
fprintf("Softmax partner choice: ON (benchmark beta)\n");
fprintf("Updating: synchronous\n\n");
disp(summaryTable);
fprintf("\nSaved to:\n  %s\n", outputDir);


%% =========================================================================
% LOCAL FUNCTION: SIMPLE BASELINE DYNAMICS
%% =========================================================================

function results = run_simple_baseline(state, params)

T = params.T;
N = size(state.W,1);

assert(ndims(state.A) == 2, ...
    "Simple model expects one 2-D commodity network.");
assert(ndims(state.W) == 2, ...
    "Simple model expects one 2-D trade-volume matrix.");

results.F = zeros(T+1,1);
results.R = zeros(T+1,1);
results.numSwitches = zeros(T,1);
results.numLocalSwitches = zeros(T,1);
results.numGlobalSwitches = zeros(T,1);
results.totalTrade = zeros(T+1,1);
results.A = cell(T+1,1);
results.W = cell(T+1,1);

results.A{1} = state.A;
results.W{1} = state.W;
results.totalTrade(1) = sum(state.W(:));

initialOutcomes = simple_outcomes(state);
results.F(1) = initialOutcomes.F;
results.R(1) = initialOutcomes.R;

for t = 1:T

    A_t = state.A;
    W_t = state.W;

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

            phiCurrent = double(state.community(i) == state.community(j));
            observedWeight = W_t(i,j) ./ totalExporterTrade;

            currentScore = partner_score( ...
                phiCurrent, ...
                state.distance(i,j), ...
                observedWeight, ...
                0, ...          % no regulatory exposure
                params.p);

            %% Feasible alternatives

            feasible = true(1,N);
            feasible(i) = false;               % no self-trade
            feasible(A_t(i,:)) = false;       % not an existing partner
            feasible(importPotential' <= 0) = false;

            if ~isempty(reservedNewPartners)
                feasible(reservedNewPartners) = false;
            end

            K_i = find(feasible);
            if isempty(K_i)
                continue;
            end

            %% Potential-partner scores

            potentialScores = zeros(1,numel(K_i));

            for kk = 1:numel(K_i)

                k = K_i(kk);
                phiPotential = double(state.community(i) == state.community(k));
                expectedWeight = importPotential(k);

                potentialScores(kk) = partner_score( ...
                    phiPotential, ...
                    state.distance(i,k), ...
                    expectedWeight, ...
                    0, ...      % no regulatory exposure
                    params.p);

            end

            %% Local/global opportunity values

            localMask = state.community(K_i)' == state.community(i);
            globalMask = ~localMask;

            [VL, VG, V] = relationship_value( ...
                potentialScores, ...
                localMask, ...
                globalMask, ...
                params.eL, ...
                params.eG);

            %% Stay or switch

            shouldSwitch = stay_switch_decision(currentScore, V);
            if ~shouldSwitch
                continue;
            end

            %% Select adjustment mode

            localCandidates = K_i(localMask);
            globalCandidates = K_i(globalMask);

            [candidatePool, mode] = select_adjustment_mode( ...
                localCandidates, globalCandidates, VL, VG);

            if isempty(candidatePool)
                continue;
            end

            %% Select replacement partner

            selectedMask = ismember(K_i, candidatePool);
            poolScores = potentialScores(selectedMask);

            [newPartner, ~] = select_partner( ...
                candidatePool, poolScores, params.beta);

            if isempty(newPartner)
                continue;
            end

            reservedNewPartners(end+1) = newPartner; %#ok<AGROW>

            %% Record replacement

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

    %% Apply all replacements synchronously, with no adjustment

    [Anew, Wnew] = apply_replacements_no_adjustment( ...
        A_t, W_t, switchDecisions);

    state.A = Anew;
    state.W = Wnew;

    %% Store N(t+1)

    results.A{t+1} = state.A;
    results.W{t+1} = state.W;
    results.numSwitches(t) = numel(switchDecisions);
    results.numLocalSwitches(t) = localCount;
    results.numGlobalSwitches(t) = globalCount;
    results.totalTrade(t+1) = sum(state.W(:));

    outcomes = simple_outcomes(state);
    results.F(t+1) = outcomes.F;
    results.R(t+1) = outcomes.R;

end

end


%% =========================================================================
% LOCAL FUNCTION: ONE-FOR-ONE REPLACEMENT, NO ADJUSTMENT
%% =========================================================================

function [Anew, Wnew] = apply_replacements_no_adjustment(A, W, switchDecisions)

Anew = A;
Wnew = W;

for q = 1:numel(switchDecisions)

    i = switchDecisions(q).i;
    j = switchDecisions(q).oldPartner;
    k = switchDecisions(q).newPartner;

    oldTradeVolume = W(i,j);

    Anew(i,j) = false;
    Wnew(i,j) = 0;

    Anew(i,k) = true;
    Wnew(i,k) = oldTradeVolume;

end

Wnew(Wnew < 0) = 0;
Wnew(~isfinite(Wnew)) = 0;

end


%% =========================================================================
% LOCAL FUNCTION: SIMPLE OUTCOMES
%% =========================================================================

function outcomes = simple_outcomes(state)

A = state.A;
W = state.W;
N = size(W,1);

%% Environmental risk

delta = state.delta(:);
riskMatrix = W .* repmat(delta, 1, N);
outcomes.R = sum(riskMatrix(:));

%% Simple network fitness

F = 0;

for i = 1:N

    partners = find(A(i,:));
    if isempty(partners)
        continue;
    end

    totalExporterTrade = sum(W(i,partners));
    if totalExporterTrade <= 0
        continue;
    end

    for jj = 1:numel(partners)

        j = partners(jj);
        phi = double(state.community(i) == state.community(j));
        tradeShare = W(i,j) ./ totalExporterTrade;

        score = partner_score( ...
            phi, ...
            state.distance(i,j), ...
            tradeShare, ...
            0, ...
            0);

        F = F + score;

    end
end

outcomes.F = F;

end
