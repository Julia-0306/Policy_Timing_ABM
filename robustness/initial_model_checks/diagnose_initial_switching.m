%% DIAGNOSE_INITIAL_SWITCHING
% Diagnostic for the one-commodity Baseline:
% Why do so many links switch in the first transition N(1) -> N(2)?
%
% For each initial palm-oil link calculate:
%   currentScore
%   best available opportunity value V
%   scoreGap = V - currentScore
%
% A link is predicted to switch when scoreGap > 0.
%
% This script does NOT change the model.

clear;
clc;

%% Paths
scriptDir = fileparts(mfilename("fullpath"));
projectRoot = fileparts(fileparts(scriptDir));

addpath(fullfile(projectRoot, "src"));
addpath(fullfile(projectRoot, "scenarios"));

dataDir = fullfile(projectRoot, "data");
outputDir = fullfile(projectRoot, "results", "robustness", ...
    "initial_model_checks", "initial_switch_diagnostic");

if ~exist(outputDir, "dir")
    mkdir(outputDir);
end

%% Load and initialize
rng(42, "twister");

data = load_model_data(dataDir);

params.p = 0.50;
params.eL = 0.10;
params.eG = 0.20;
params.beta = 4.0;

fullState = initialize_network(data);

commodityIndex = 1;
commodityName = string(data.commodity_names(commodityIndex));

A = fullState.A(:,:,commodityIndex);
W = fullState.W(:,:,commodityIndex);

community = fullState.community;
distance = fullState.distance;
iso3 = string(fullState.iso3);

N = size(A,1);

%% Importer market potential at N(1)
importerTotal = sum(W,1)';
maxImporterTotal = max(importerTotal);

importPotential = zeros(N,1);
if maxImporterTotal > 0
    importPotential = importerTotal ./ maxImporterTotal;
end

%% Preallocate
nInitialLinks = nnz(A);

exporter = strings(nInitialLinks,1);
importer = strings(nInitialLinks,1);

sameCommunityCurrent = false(nInitialLinks,1);
currentTradeVolume = zeros(nInitialLinks,1);
currentTradeShare = zeros(nInitialLinks,1);
currentDistance = zeros(nInitialLinks,1);
currentScore = zeros(nInitialLinks,1);

bestLocalValue = zeros(nInitialLinks,1);
bestGlobalValue = zeros(nInitialLinks,1);
opportunityValue = zeros(nInitialLinks,1);
scoreGap = zeros(nInitialLinks,1);
predictedSwitch = false(nInitialLinks,1);

nFeasibleAlternatives = zeros(nInitialLinks,1);

bestAlternative = strings(nInitialLinks,1);
bestAlternativeScore = zeros(nInitialLinks,1);
bestAlternativeSameCommunity = false(nInitialLinks,1);
bestAlternativeDistance = zeros(nInitialLinks,1);
bestAlternativeMarketPotential = zeros(nInitialLinks,1);

row = 0;

%% Inspect every existing relationship
for i = 1:N

    currentPartners = find(A(i,:));
    totalExporterTrade = sum(W(i,currentPartners));

    for jj = 1:numel(currentPartners)

        j = currentPartners(jj);
        row = row + 1;

        exporter(row) = iso3(i);
        importer(row) = iso3(j);

        sameCommunityCurrent(row) = community(i) == community(j);
        currentTradeVolume(row) = W(i,j);
        currentTradeShare(row) = W(i,j) ./ totalExporterTrade;
        currentDistance(row) = distance(i,j);

        currentScore(row) = partner_score( ...
            double(sameCommunityCurrent(row)), ...
            currentDistance(row), ...
            currentTradeShare(row), ...
            0, ...
            params.p);

        %% Feasible alternatives
        feasible = true(1,N);
        feasible(i) = false;
        feasible(A(i,:)) = false;
        feasible(importPotential' <= 0) = false;

        K_i = find(feasible);
        nFeasibleAlternatives(row) = numel(K_i);

        if isempty(K_i)
            bestLocalValue(row) = -Inf;
            bestGlobalValue(row) = -Inf;
            opportunityValue(row) = -Inf;
            scoreGap(row) = -Inf;
            predictedSwitch(row) = false;
            bestAlternative(row) = "";
            bestAlternativeScore(row) = NaN;
            bestAlternativeDistance(row) = NaN;
            bestAlternativeMarketPotential(row) = NaN;
            continue;
        end

        potentialScores = zeros(1,numel(K_i));

        for kk = 1:numel(K_i)
            k = K_i(kk);

            potentialScores(kk) = partner_score( ...
                double(community(i) == community(k)), ...
                distance(i,k), ...
                importPotential(k), ...
                0, ...
                params.p);
        end

        localMask = community(K_i)' == community(i);
        globalMask = ~localMask;

        [VL, VG, V] = relationship_value( ...
            potentialScores, ...
            localMask, ...
            globalMask, ...
            params.eL, ...
            params.eG);

        bestLocalValue(row) = VL;
        bestGlobalValue(row) = VG;
        opportunityValue(row) = V;

        scoreGap(row) = V - currentScore(row);
        predictedSwitch(row) = currentScore(row) < V;

        [bestScore, idxBest] = max(potentialScores);
        kBest = K_i(idxBest);

        bestAlternative(row) = iso3(kBest);
        bestAlternativeScore(row) = bestScore;
        bestAlternativeSameCommunity(row) = community(i) == community(kBest);
        bestAlternativeDistance(row) = distance(i,kBest);
        bestAlternativeMarketPotential(row) = importPotential(kBest);
    end
end

assert(row == nInitialLinks, "Unexpected number of initial links inspected.");

%% Detailed table
diagnosticTable = table( ...
    exporter, importer, ...
    sameCommunityCurrent, ...
    currentTradeVolume, currentTradeShare, currentDistance, currentScore, ...
    nFeasibleAlternatives, ...
    bestLocalValue, bestGlobalValue, opportunityValue, ...
    scoreGap, predictedSwitch, ...
    bestAlternative, bestAlternativeScore, bestAlternativeSameCommunity, ...
    bestAlternativeDistance, bestAlternativeMarketPotential);

writetable(diagnosticTable, ...
    fullfile(outputDir, "initial_switch_diagnostic.csv"));

%% Summary
nPredictedSwitch = sum(predictedSwitch);
switchShare = nPredictedSwitch / nInitialLinks;

summaryTable = table( ...
    commodityName, ...
    nInitialLinks, ...
    nPredictedSwitch, ...
    switchShare, ...
    mean(currentScore), ...
    mean(opportunityValue), ...
    mean(scoreGap), ...
    median(scoreGap), ...
    mean(currentDistance), ...
    mean(bestAlternativeDistance, "omitnan"), ...
    mean(sameCommunityCurrent), ...
    mean(bestAlternativeSameCommunity), ...
    mean(currentTradeShare), ...
    mean(bestAlternativeMarketPotential, "omitnan"), ...
    'VariableNames', { ...
        'commodity', ...
        'nInitialLinks', ...
        'nPredictedSwitch', ...
        'predictedSwitchShare', ...
        'meanCurrentScore', ...
        'meanOpportunityValue', ...
        'meanScoreGap', ...
        'medianScoreGap', ...
        'meanCurrentDistance', ...
        'meanBestAlternativeDistance', ...
        'shareCurrentSameCommunity', ...
        'shareBestAlternativeSameCommunity', ...
        'meanCurrentTradeShare', ...
        'meanBestAlternativeMarketPotential'});

writetable(summaryTable, ...
    fullfile(outputDir, "initial_switch_summary.csv"));

save(fullfile(outputDir, "initial_switch_diagnostic.mat"), ...
    "diagnosticTable", "summaryTable", "params", ...
    "commodityIndex", "commodityName", "-v7.3");

%% Console output
fprintf("\n============================================================\n");
fprintf(" Initial Switching Diagnostic\n");
fprintf("============================================================\n\n");

disp(summaryTable);

fprintf("\nInitial links inspected:      %d\n", nInitialLinks);
fprintf("Predicted to switch at t=1:   %d\n", nPredictedSwitch);
fprintf("Predicted switching share:    %.2f%%\n", 100*switchShare);
fprintf("Mean current score:           %.4f\n", mean(currentScore));
fprintf("Mean opportunity value:       %.4f\n", mean(opportunityValue));
fprintf("Mean V-currentScore:          %.4f\n", mean(scoreGap));
fprintf("Current same-community share: %.2f%%\n", 100*mean(sameCommunityCurrent));
fprintf("Best-alt same-community share: %.2f%%\n", ...
    100*mean(bestAlternativeSameCommunity));
fprintf("Mean current distance:        %.4f\n", mean(currentDistance));
fprintf("Mean best-alt distance:       %.4f\n", ...
    mean(bestAlternativeDistance, "omitnan"));

fprintf("\nSaved to:\n  %s\n", outputDir);
