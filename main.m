%% TRADE NETWORK ADJUSTMENT ABM
% Main entry point for the Chapter 2 ABM.
%
% MODEL FLOW
%
% 1. Network at time t
% 2. Partner evaluation, including regulation when active
% 3. Stay or switch
% 4. Adjustment mode and partner selection
% 5. Relationship replacement
% 6. Initial volume and destination volume
% 7. Trade-volume adjustment
% 8. Outcomes and network at t+1
%
% IMPORTANT:
% The behavioral logic is implemented in src/.
% Scenario files change ONLY policy timing.
%
% One model period t represents ONE YEAR.

clear;
clc;

%% Paths

projectRoot = ...
    fileparts(mfilename("fullpath"));

addpath( ...
    fullfile( ...
        projectRoot, ...
        "src"));

addpath( ...
    fullfile( ...
        projectRoot, ...
        "scenarios"));

dataDir = ...
    fullfile( ...
        projectRoot, ...
        "data");

resultsDir = ...
    fullfile( ...
        projectRoot, ...
        "results");

if ~exist(resultsDir, "dir")

    mkdir(resultsDir);

end

%% ------------------------------------------------------------------------
% Reproducibility
%% ------------------------------------------------------------------------
%
% Fixed seed for:
%
%   - synthetic-network initialization
%   - stochastic softmax partner selection
%
% This is an experimental-design choice, not a behavioral parameter.

rng(42, "twister");

%% Load empirical / semi-empirical inputs

data = ...
    load_model_data( ...
        dataDir);

%% ------------------------------------------------------------------------
% Simulation horizon
%% ------------------------------------------------------------------------
%
% One period = one year.

params.T = 20;

%% ------------------------------------------------------------------------
% LOCKED BEHAVIORAL PARAMETERS
%% ------------------------------------------------------------------------

%% Regulatory penalty

params.p = 0.50;

%% Local switching cost

params.eL = 0.10;

%% Global switching cost

params.eG = 0.20;

assert( ...
    params.eG > params.eL, ...
    "Global switching cost eG must exceed local switching cost eL.");

%% Choice sensitivity
%
% Used for inclusive opportunity values and softmax partner selection.

params.beta = 4.0;

%% ------------------------------------------------------------------------
% TRADE-VOLUME ADJUSTMENT HORIZON
%% ------------------------------------------------------------------------
%
% One model period = one year.
%
% Literature-guided baseline assumption:
%
% A newly formed replacement relationship adjusts linearly toward its
% Market-Potential-based destination volume over five years, conditional
% on surviving.
%
% A link created at age 0 receives its first adjustment increment one year
% later and reaches its destination volume at age 5.
%
% This replaces the previous eta-based adjustment mechanism.

params.adjustmentHorizon = 5;

%% ------------------------------------------------------------------------
% Initialize synthetic trade network
%% ------------------------------------------------------------------------

initialState = ...
    initialize_network( ...
        data);

%% ------------------------------------------------------------------------
% Common random numbers
%% ------------------------------------------------------------------------
%
% Store RNG state AFTER network initialization.
%
% Every policy scenario starts from:
%
%   - the same initial network
%   - the same stochastic state
%
% Therefore scenarios remain identical until their policy regimes diverge.

simulationRNG = rng;

%% ------------------------------------------------------------------------
% Define policy-timing scenarios
%% ------------------------------------------------------------------------

scenarioList = {
    baseline(data, params.T)
    early_mover(data, params.T)
    sequential(data, params.T)
    coordinated(data, params.T)
    delayed_coordination(data, params.T)
};

%% ------------------------------------------------------------------------
% Run scenarios
%% ------------------------------------------------------------------------

results = struct();

fprintf("\n");
fprintf("============================================================\n");
fprintf(" Chapter 2 Adaptive Trade Network Model\n");
fprintf("============================================================\n\n");

for s = 1:numel(scenarioList)

    scenario = ...
        scenarioList{s};

    fprintf( ...
        "Running scenario %d/%d: %s\n", ...
        s, ...
        numel(scenarioList), ...
        scenario.name);

    %% Common random numbers

    rng(simulationRNG);

    %% Run scenario

    results.(scenario.id) = ...
        run_model( ...
            initialState, ...
            data, ...
            params, ...
            scenario);

end

%% ------------------------------------------------------------------------
% Save complete output
%% ------------------------------------------------------------------------

outputFile = ...
    fullfile( ...
        resultsDir, ...
        "chapter2_results.mat");

save( ...
    outputFile, ...
    "results", ...
    "params", ...
    "scenarioList", ...
    "data", ...
    "simulationRNG", ...
    "-v7.3");

%% ------------------------------------------------------------------------
% Create compact scenario summary
%% ------------------------------------------------------------------------

nScenarios = ...
    numel(scenarioList);

scenarioID = ...
    strings(nScenarios,1);

scenarioName = ...
    strings(nScenarios,1);

finalFitness = ...
    zeros(nScenarios,1);

finalRisk = ...
    zeros(nScenarios,1);

finalTrade = ...
    zeros(nScenarios,1);

finalAdjustingLinks = ...
    zeros(nScenarios,1);

totalSwitches = ...
    zeros(nScenarios,1);

localSwitches = ...
    zeros(nScenarios,1);

globalSwitches = ...
    zeros(nScenarios,1);

for s = 1:nScenarios

    scenario = ...
        scenarioList{s};

    r = ...
        results.(scenario.id);

    scenarioID(s) = ...
        scenario.id;

    scenarioName(s) = ...
        scenario.name;

    finalFitness(s) = ...
        r.F(end);

    finalRisk(s) = ...
        r.R(end);

    finalTrade(s) = ...
        r.totalTrade(end);

    finalAdjustingLinks(s) = ...
        r.numAdjustingLinks(end);

    totalSwitches(s) = ...
        sum(r.numSwitches);

    localSwitches(s) = ...
        sum(r.numLocalSwitches);

    globalSwitches(s) = ...
        sum(r.numGlobalSwitches);

end

summaryTable = ...
    table( ...
        scenarioID, ...
        scenarioName, ...
        finalFitness, ...
        finalRisk, ...
        finalTrade, ...
        finalAdjustingLinks, ...
        totalSwitches, ...
        localSwitches, ...
        globalSwitches);

summaryFile = ...
    fullfile( ...
        resultsDir, ...
        "scenario_summary.csv");

writetable( ...
    summaryTable, ...
    summaryFile);

%% ------------------------------------------------------------------------
% Display summary
%% ------------------------------------------------------------------------

fprintf("\nSimulation complete.\n\n");

disp(summaryTable);

fprintf( ...
    "Full results saved to:\n  %s\n", ...
    outputFile);

fprintf( ...
    "Scenario summary saved to:\n  %s\n", ...
    summaryFile);

%% ------------------------------------------------------------------------
% ROBUSTNESS NOTE
%% ------------------------------------------------------------------------
%
% eta is no longer part of the model.
%
% The former adjustment-speed robustness exercise should therefore be
% removed.
%
% A conceptually relevant replacement robustness analysis is the assumed
% trade-volume adjustment horizon, for example:
%
%   H = 3 years
%   H = 5 years   [baseline]
%   H = 7 years
%
% Other robustness exercises remain:
%
%   - initial-network Monte Carlo
%   - p sensitivity
%   - eL/eG sensitivity
%   - beta sensitivity
%   - environmental calibration sensitivity
%
