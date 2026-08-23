%% COMPARE_ONE_VS_MULTICOMMODITY
% Reviewer-style diagnostic for Question #1:
%
% Would the model outcomes be the same or equivalent if the model contained
% only one commodity layer?
%
% DESIGN
% ------
% Run the FULL benchmark behavioral model under:
%
%   1. Palm oil only
%   2. Soy only
%   3. Timber only
%   4. Paper only
%   5. All four commodity layers together
%
% For EACH specification, run all five benchmark policy scenarios:
%
%   Baseline
%   Early Mover
%   Sequential
%   Coordinated
%   Delayed Coordination
%
% IMPORTANT
% ---------
% This diagnostic does NOT remove any other mechanism.
%
% Adjustment/trade-volume adjustment, regulation, switching costs, Softmax,
% clusters, and the current market-potential logic all remain active.
%
% Therefore the only question tested here is:
%
%   What does the multilayer commodity structure add?
%
% The script does NOT modify the main model.

clear;
clc;

%% ------------------------------------------------------------------------
% Paths
%% ------------------------------------------------------------------------

scriptDir = fileparts(mfilename("fullpath"));

% Script location:
% project_root/robustness/initial_model_checks/
projectRoot = fileparts(fileparts(scriptDir));

addpath(fullfile(projectRoot, "src"));
addpath(fullfile(projectRoot, "scenarios"));

dataDir = fullfile(projectRoot, "data");

outputDir = fullfile( ...
    projectRoot, ...
    "results", ...
    "robustness", ...
    "initial_model_checks", ...
    "one_vs_multicommodity");

if ~exist(outputDir, "dir")
    mkdir(outputDir);
end

%% ------------------------------------------------------------------------
% Load inputs and benchmark parameters
%% ------------------------------------------------------------------------

rng(42, "twister");

data = load_model_data(dataDir);

params.T = 20;
params.p = 0.50;
params.eL = 0.10;
params.eG = 0.20;
params.beta = 4.0;
params.adjustmentHorizon = 5;

%% ------------------------------------------------------------------------
% Common initialized four-layer network
%% ------------------------------------------------------------------------

fullInitialState = initialize_network(data);

% Save random-number state AFTER initialization.
% Every scenario within a given specification uses the same stochastic
% sequence so differences are driven by the policy schedule.
simulationRNG = rng;

%% ------------------------------------------------------------------------
% Policy scenarios
%% ------------------------------------------------------------------------

scenarioList = {
    baseline(data, params.T)
    early_mover(data, params.T)
    sequential(data, params.T)
    coordinated(data, params.T)
    delayed_coordination(data, params.T)
};

nScenarios = numel(scenarioList);

%% ------------------------------------------------------------------------
% Specifications
%% ------------------------------------------------------------------------

specNames = [
    "palm_oil"
    "soy"
    "timber"
    "paper"
    "all_commodities"
];

nSpecs = numel(specNames);

nRows = nSpecs * nScenarios;

specification = strings(nRows,1);
nCommodityLayers = zeros(nRows,1);

scenarioID = strings(nRows,1);
scenarioName = strings(nRows,1);

finalFitness = zeros(nRows,1);
finalRisk = zeros(nRows,1);
finalTrade = zeros(nRows,1);
finalAdjustingLinks = zeros(nRows,1);

totalSwitches = zeros(nRows,1);
localSwitches = zeros(nRows,1);
globalSwitches = zeros(nRows,1);

row = 0;

fprintf("\n");
fprintf("============================================================\n");
fprintf(" One-Commodity vs Multicommodity Benchmark Comparison\n");
fprintf("============================================================\n\n");

%% ------------------------------------------------------------------------
% Run one-commodity specifications
%% ------------------------------------------------------------------------

for c = 1:data.C

    specName = string(data.commodity_names(c));

    fprintf("Specification: %s only\n", specName);

    initialState = slice_one_commodity( ...
        fullInitialState, ...
        c);

    for s = 1:nScenarios

        scenario = scenarioList{s};

        rng(simulationRNG);

        result = run_model( ...
            initialState, ...
            data, ...
            params, ...
            scenario);

        row = row + 1;

        specification(row) = specName;
        nCommodityLayers(row) = 1;

        scenarioID(row) = string(scenario.id);
        scenarioName(row) = string(scenario.name);

        finalFitness(row) = result.F(end);
        finalRisk(row) = result.R(end);
        finalTrade(row) = result.totalTrade(end);

        % Variable still has the old code name numAdjustingLinks.
        % Conceptually these are adjusting links under the new volume logic.
        finalAdjustingLinks(row) = result.numAdjustingLinks(end);

        totalSwitches(row) = sum(result.numSwitches);
        localSwitches(row) = sum(result.numLocalSwitches);
        globalSwitches(row) = sum(result.numGlobalSwitches);

        clear result;

    end

end

%% ------------------------------------------------------------------------
% Run full four-commodity specification
%% ------------------------------------------------------------------------

fprintf("Specification: all four commodities\n");

initialState = fullInitialState;

for s = 1:nScenarios

    scenario = scenarioList{s};

    rng(simulationRNG);

    result = run_model( ...
        initialState, ...
        data, ...
        params, ...
        scenario);

    row = row + 1;

    specification(row) = "all_commodities";
    nCommodityLayers(row) = data.C;

    scenarioID(row) = string(scenario.id);
    scenarioName(row) = string(scenario.name);

    finalFitness(row) = result.F(end);
    finalRisk(row) = result.R(end);
    finalTrade(row) = result.totalTrade(end);
    finalAdjustingLinks(row) = result.numAdjustingLinks(end);

    totalSwitches(row) = sum(result.numSwitches);
    localSwitches(row) = sum(result.numLocalSwitches);
    globalSwitches(row) = sum(result.numGlobalSwitches);

    clear result;

end

assert(row == nRows, ...
    "Unexpected number of output rows.");

%% ------------------------------------------------------------------------
% Main results table
%% ------------------------------------------------------------------------

resultsTable = table( ...
    specification, ...
    nCommodityLayers, ...
    scenarioID, ...
    scenarioName, ...
    finalFitness, ...
    finalRisk, ...
    finalTrade, ...
    finalAdjustingLinks, ...
    totalSwitches, ...
    localSwitches, ...
    globalSwitches);

resultsFile = fullfile( ...
    outputDir, ...
    "one_vs_multicommodity_results.csv");

writetable(resultsTable, resultsFile);

%% ------------------------------------------------------------------------
% Within-specification policy effects relative to Baseline
%% ------------------------------------------------------------------------

deltaRiskVsBaseline = zeros(nRows,1);
deltaTradeVsBaseline = zeros(nRows,1);
deltaFitnessVsBaseline = zeros(nRows,1);
deltaSwitchesVsBaseline = zeros(nRows,1);

for q = 1:nSpecs

    spec = specNames(q);

    specMask = ...
        resultsTable.specification == spec;

    baselineMask = ...
        specMask ...
        & resultsTable.scenarioID == "baseline";

    baseRisk = resultsTable.finalRisk(baselineMask);
    baseTrade = resultsTable.finalTrade(baselineMask);
    baseFitness = resultsTable.finalFitness(baselineMask);
    baseSwitches = resultsTable.totalSwitches(baselineMask);

    assert(numel(baseRisk) == 1, ...
        "Each specification must contain exactly one Baseline.");

    rowsSpec = find(specMask);

    deltaRiskVsBaseline(rowsSpec) = ...
        resultsTable.finalRisk(rowsSpec) - baseRisk;

    deltaTradeVsBaseline(rowsSpec) = ...
        resultsTable.finalTrade(rowsSpec) - baseTrade;

    deltaFitnessVsBaseline(rowsSpec) = ...
        resultsTable.finalFitness(rowsSpec) - baseFitness;

    deltaSwitchesVsBaseline(rowsSpec) = ...
        resultsTable.totalSwitches(rowsSpec) - baseSwitches;

end

policyEffectsTable = table( ...
    resultsTable.specification, ...
    resultsTable.scenarioID, ...
    deltaRiskVsBaseline, ...
    deltaTradeVsBaseline, ...
    deltaFitnessVsBaseline, ...
    deltaSwitchesVsBaseline, ...
    'VariableNames', { ...
        'specification', ...
        'scenarioID', ...
        'deltaFinalRiskVsBaseline', ...
        'deltaFinalTradeVsBaseline', ...
        'deltaFinalFitnessVsBaseline', ...
        'deltaTotalSwitchesVsBaseline'});

effectsFile = fullfile( ...
    outputDir, ...
    "one_vs_multicommodity_policy_effects.csv");

writetable(policyEffectsTable, effectsFile);

%% ------------------------------------------------------------------------
% Timing summary for each specification
%% ------------------------------------------------------------------------
%
% Excludes Baseline.
% Reports:
%
%   - scenario with minimum final risk
%   - scenario with maximum final risk
%   - range of final risk across timing scenarios
%   - risk SD across timing scenarios
%   - range of final trade
%   - range of total switches
%
% If these values are near zero in a one-layer model, timing has little
% effect within that commodity.
%
% If they differ materially by commodity, the multilayer structure captures
% heterogeneous commodity-specific transition dynamics.

timingMinRiskScenario = strings(nSpecs,1);
timingMaxRiskScenario = strings(nSpecs,1);

timingMinRisk = zeros(nSpecs,1);
timingMaxRisk = zeros(nSpecs,1);
timingRiskRange = zeros(nSpecs,1);
timingRiskSD = zeros(nSpecs,1);

timingTradeRange = zeros(nSpecs,1);
timingSwitchRange = zeros(nSpecs,1);

for q = 1:nSpecs

    spec = specNames(q);

    mask = ...
        resultsTable.specification == spec ...
        & resultsTable.scenarioID ~= "baseline";

    rows = resultsTable(mask,:);

    [timingMinRisk(q), idxMin] = ...
        min(rows.finalRisk);

    [timingMaxRisk(q), idxMax] = ...
        max(rows.finalRisk);

    timingMinRiskScenario(q) = ...
        rows.scenarioID(idxMin);

    timingMaxRiskScenario(q) = ...
        rows.scenarioID(idxMax);

    timingRiskRange(q) = ...
        max(rows.finalRisk) ...
        - min(rows.finalRisk);

    timingRiskSD(q) = ...
        std(rows.finalRisk);

    timingTradeRange(q) = ...
        max(rows.finalTrade) ...
        - min(rows.finalTrade);

    timingSwitchRange(q) = ...
        max(rows.totalSwitches) ...
        - min(rows.totalSwitches);

end

timingSummaryTable = table( ...
    specNames, ...
    timingMinRiskScenario, ...
    timingMaxRiskScenario, ...
    timingMinRisk, ...
    timingMaxRisk, ...
    timingRiskRange, ...
    timingRiskSD, ...
    timingTradeRange, ...
    timingSwitchRange, ...
    'VariableNames', { ...
        'specification', ...
        'lowestRiskTimingScenario', ...
        'highestRiskTimingScenario', ...
        'lowestFinalRisk', ...
        'highestFinalRisk', ...
        'timingRiskRange', ...
        'timingRiskSD', ...
        'timingTradeRange', ...
        'timingSwitchRange'});

timingFile = fullfile( ...
    outputDir, ...
    "one_vs_multicommodity_timing_summary.csv");

writetable(timingSummaryTable, timingFile);

%% ------------------------------------------------------------------------
% Save MAT
%% ------------------------------------------------------------------------

save( ...
    fullfile(outputDir, "one_vs_multicommodity_results.mat"), ...
    "resultsTable", ...
    "policyEffectsTable", ...
    "timingSummaryTable", ...
    "params", ...
    "specNames", ...
    "-v7.3");

%% ------------------------------------------------------------------------
% Console output
%% ------------------------------------------------------------------------

fprintf("\n");
fprintf("============================================================\n");
fprintf(" Results\n");
fprintf("============================================================\n\n");

disp(resultsTable);

fprintf("\nPolicy effects relative to each specification's Baseline:\n\n");
disp(policyEffectsTable);

fprintf("\nTiming comparison by commodity specification:\n\n");
disp(timingSummaryTable);

fprintf("\nInterpretation guide:\n");
fprintf("  1. Compare the ranking of timing scenarios across commodities.\n");
fprintf("  2. Compare timingRiskRange across the four single commodities.\n");
fprintf("  3. Compare those with the four-layer model.\n");
fprintf("  4. If commodity-specific rankings/magnitudes differ, the layers add\n");
fprintf("     heterogeneous transition information rather than simple duplication.\n");

fprintf("\nSaved to:\n  %s\n", outputDir);


%% =========================================================================
% LOCAL FUNCTION
%% =========================================================================

function state = slice_one_commodity(fullState, c)
% SLICE_ONE_COMMODITY
% Keeps all node/bilateral attributes unchanged while retaining only one
% commodity layer of link and environmental variables.

state = fullState;

state.A = ...
    fullState.A(:,:,c);

state.W = ...
    fullState.W(:,:,c);

state.delta = ...
    fullState.delta(:,c);

state.commodity_names = ...
    fullState.commodity_names(c);

state.isAdjusting = ...
    fullState.isAdjusting(:,:,c);

state.adjustmentAge = ...
    fullState.adjustmentAge(:,:,c);

state.adjustmentStartWeight = ...
    fullState.adjustmentStartWeight(:,:,c);

state.adjustmentDestinationWeight = ...
    fullState.adjustmentDestinationWeight(:,:,c);

end
