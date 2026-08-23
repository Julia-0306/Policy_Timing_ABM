%% DIAGNOSE_CLUSTER_BONUS
% Diagnostic:
% Does the direct same-cluster bonus drive excessive first-period switching?
%
% This test keeps:
%   - 5 fixed trade clusters
%   - local/global candidate pools
%   - local switching cost eL
%   - global switching cost eG
%   - importer market potential
%
% It changes ONLY the direct partner-score contribution of cluster
% membership.
%
% CURRENT MODEL:
%
%   Current relationship:
%       S_ij = Phi_ij - d_ij + w_ij
%
%   Potential relationship:
%       S_hat_ik = Phi_ik - d_ik + wHat_k
%
% TEST MODEL:
%
%   Current relationship:
%       S_ij = - d_ij + w_ij
%
%   Potential relationship:
%       S_hat_ik = - d_ik + wHat_k
%
% Clusters STILL determine whether an adjustment is local or global and
% therefore whether eL or eG applies.
%
% This script DOES NOT modify the main model.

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
    "cluster_bonus_diagnostic");

if ~exist(outputDir, "dir")
    mkdir(outputDir);
end

%% ------------------------------------------------------------------------
% Load and initialize
%% ------------------------------------------------------------------------

rng(42, "twister");

data = load_model_data(dataDir);

params.p = 0.50;
params.eL = 0.10;
params.eG = 0.20;

state = initialize_network(data);

commodityIndex = 1;
commodityName = string(data.commodity_names(commodityIndex));

A = state.A(:,:,commodityIndex);
W = state.W(:,:,commodityIndex);

cluster = state.community;
distance = state.distance;
iso3 = string(state.iso3);

N = size(A,1);

%% ------------------------------------------------------------------------
% Importer market potential at N(1)
%% ------------------------------------------------------------------------

importerTotal = sum(W,1)';
maxImporterTotal = max(importerTotal);

importPotential = zeros(N,1);

if maxImporterTotal > 0
    importPotential = importerTotal ./ maxImporterTotal;
end

%% ------------------------------------------------------------------------
% Preallocate
%% ------------------------------------------------------------------------

nInitialLinks = nnz(A);

exporter = strings(nInitialLinks,1);
currentImporter = strings(nInitialLinks,1);

currentSameCluster = false(nInitialLinks,1);

currentScoreWithCluster = zeros(nInitialLinks,1);
opportunityWithCluster = zeros(nInitialLinks,1);
gapWithCluster = zeros(nInitialLinks,1);
switchWithCluster = false(nInitialLinks,1);

currentScoreNoCluster = zeros(nInitialLinks,1);
opportunityNoCluster = zeros(nInitialLinks,1);
gapNoCluster = zeros(nInitialLinks,1);
switchNoCluster = false(nInitialLinks,1);

modeWithCluster = strings(nInitialLinks,1);
modeNoCluster = strings(nInitialLinks,1);

bestCandidateWithCluster = strings(nInitialLinks,1);
bestCandidateNoCluster = strings(nInitialLinks,1);

bestCandidateSameCluster_WithCluster = false(nInitialLinks,1);
bestCandidateSameCluster_NoCluster = false(nInitialLinks,1);

row = 0;

%% ------------------------------------------------------------------------
% Inspect every initial relationship
%% ------------------------------------------------------------------------

for i = 1:N

    currentPartners = find(A(i,:));
    totalExporterTrade = sum(W(i,currentPartners));

    for jj = 1:numel(currentPartners)

        j = currentPartners(jj);
        row = row + 1;

        exporter(row) = iso3(i);
        currentImporter(row) = iso3(j);

        phiCurrent = double(cluster(i) == cluster(j));
        currentSameCluster(row) = logical(phiCurrent);

        currentTradeShare = ...
            W(i,j) ./ totalExporterTrade;

        %% ------------------------------------------------------------
        % Current relationship scores
        %% ------------------------------------------------------------

        currentScoreWithCluster(row) = ...
            phiCurrent ...
            - distance(i,j) ...
            + currentTradeShare;

        currentScoreNoCluster(row) = ...
            - distance(i,j) ...
            + currentTradeShare;

        %% ------------------------------------------------------------
        % Feasible alternatives
        %% ------------------------------------------------------------

        feasible = true(1,N);

        feasible(i) = false;
        feasible(A(i,:)) = false;
        feasible(importPotential' <= 0) = false;

        K_i = find(feasible);

        if isempty(K_i)

            opportunityWithCluster(row) = -Inf;
            opportunityNoCluster(row) = -Inf;

            gapWithCluster(row) = -Inf;
            gapNoCluster(row) = -Inf;

            continue;

        end

        %% ------------------------------------------------------------
        % Potential-partner scores
        %% ------------------------------------------------------------

        potentialWithCluster = zeros(1,numel(K_i));
        potentialNoCluster = zeros(1,numel(K_i));

        for kk = 1:numel(K_i)

            k = K_i(kk);

            phiPotential = ...
                double(cluster(i) == cluster(k));

            marketPotential = ...
                importPotential(k);

            potentialWithCluster(kk) = ...
                phiPotential ...
                - distance(i,k) ...
                + marketPotential;

            potentialNoCluster(kk) = ...
                - distance(i,k) ...
                + marketPotential;

        end

        %% ------------------------------------------------------------
        % Local/global sets remain IDENTICAL in both cases
        %% ------------------------------------------------------------

        localMask = ...
            cluster(K_i)' == cluster(i);

        globalMask = ...
            ~localMask;

        %% ------------------------------------------------------------
        % Current model: cluster bonus included
        %% ------------------------------------------------------------

        [VL1, VG1, V1] = relationship_value( ...
            potentialWithCluster, ...
            localMask, ...
            globalMask, ...
            params.eL, ...
            params.eG);

        opportunityWithCluster(row) = V1;

        gapWithCluster(row) = ...
            V1 ...
            - currentScoreWithCluster(row);

        switchWithCluster(row) = ...
            currentScoreWithCluster(row) < V1;

        if VL1 >= VG1
            modeWithCluster(row) = "local";
        else
            modeWithCluster(row) = "global";
        end

        [~, idxBest1] = max(potentialWithCluster);
        kBest1 = K_i(idxBest1);

        bestCandidateWithCluster(row) = iso3(kBest1);

        bestCandidateSameCluster_WithCluster(row) = ...
            cluster(i) == cluster(kBest1);

        %% ------------------------------------------------------------
        % Diagnostic: direct cluster bonus removed
        %% ------------------------------------------------------------

        [VL2, VG2, V2] = relationship_value( ...
            potentialNoCluster, ...
            localMask, ...
            globalMask, ...
            params.eL, ...
            params.eG);

        opportunityNoCluster(row) = V2;

        gapNoCluster(row) = ...
            V2 ...
            - currentScoreNoCluster(row);

        switchNoCluster(row) = ...
            currentScoreNoCluster(row) < V2;

        if VL2 >= VG2
            modeNoCluster(row) = "local";
        else
            modeNoCluster(row) = "global";
        end

        [~, idxBest2] = max(potentialNoCluster);
        kBest2 = K_i(idxBest2);

        bestCandidateNoCluster(row) = iso3(kBest2);

        bestCandidateSameCluster_NoCluster(row) = ...
            cluster(i) == cluster(kBest2);

    end

end

assert(row == nInitialLinks, ...
    "Unexpected number of initial links.");

%% ------------------------------------------------------------------------
% Detailed table
%% ------------------------------------------------------------------------

detailTable = table( ...
    exporter, ...
    currentImporter, ...
    currentSameCluster, ...
    currentScoreWithCluster, ...
    opportunityWithCluster, ...
    gapWithCluster, ...
    switchWithCluster, ...
    modeWithCluster, ...
    bestCandidateWithCluster, ...
    bestCandidateSameCluster_WithCluster, ...
    currentScoreNoCluster, ...
    opportunityNoCluster, ...
    gapNoCluster, ...
    switchNoCluster, ...
    modeNoCluster, ...
    bestCandidateNoCluster, ...
    bestCandidateSameCluster_NoCluster);

detailFile = fullfile( ...
    outputDir, ...
    "cluster_bonus_diagnostic_detail.csv");

writetable(detailTable, detailFile);

%% ------------------------------------------------------------------------
% Summary statistics
%% ------------------------------------------------------------------------

nSwitchWithCluster = ...
    sum(switchWithCluster);

nSwitchNoCluster = ...
    sum(switchNoCluster);

switchShareWithCluster = ...
    mean(switchWithCluster);

switchShareNoCluster = ...
    mean(switchNoCluster);

localOpportunityShareWithCluster = ...
    mean(modeWithCluster == "local");

localOpportunityShareNoCluster = ...
    mean(modeNoCluster == "local");

bestCandidateSameClusterShareWithCluster = ...
    mean(bestCandidateSameCluster_WithCluster);

bestCandidateSameClusterShareNoCluster = ...
    mean(bestCandidateSameCluster_NoCluster);

summaryTable = table( ...
    commodityName, ...
    nInitialLinks, ...
    nSwitchWithCluster, ...
    switchShareWithCluster, ...
    nSwitchNoCluster, ...
    switchShareNoCluster, ...
    mean(gapWithCluster), ...
    mean(gapNoCluster), ...
    localOpportunityShareWithCluster, ...
    localOpportunityShareNoCluster, ...
    bestCandidateSameClusterShareWithCluster, ...
    bestCandidateSameClusterShareNoCluster, ...
    'VariableNames', { ...
        'commodity', ...
        'nInitialLinks', ...
        'nSwitch_WithClusterBonus', ...
        'switchShare_WithClusterBonus', ...
        'nSwitch_NoClusterBonus', ...
        'switchShare_NoClusterBonus', ...
        'meanOpportunityGap_WithClusterBonus', ...
        'meanOpportunityGap_NoClusterBonus', ...
        'localOpportunityShare_WithClusterBonus', ...
        'localOpportunityShare_NoClusterBonus', ...
        'bestCandidateSameClusterShare_WithClusterBonus', ...
        'bestCandidateSameClusterShare_NoClusterBonus'});

summaryFile = fullfile( ...
    outputDir, ...
    "cluster_bonus_diagnostic_summary.csv");

writetable(summaryTable, summaryFile);

save( ...
    fullfile(outputDir, "cluster_bonus_diagnostic.mat"), ...
    "detailTable", ...
    "summaryTable", ...
    "params", ...
    "commodityIndex", ...
    "commodityName", ...
    "-v7.3");

%% ------------------------------------------------------------------------
% Console output
%% ------------------------------------------------------------------------

fprintf("\n");
fprintf("============================================================\n");
fprintf(" Cluster-bonus diagnostic\n");
fprintf("============================================================\n\n");

disp(summaryTable);

fprintf("\nFirst-period predicted switching:\n");

fprintf( ...
    "  Current model, cluster bonus ON:  %d/%d (%.2f%%)\n", ...
    nSwitchWithCluster, ...
    nInitialLinks, ...
    100*switchShareWithCluster);

fprintf( ...
    "  Direct cluster bonus OFF:         %d/%d (%.2f%%)\n\n", ...
    nSwitchNoCluster, ...
    nInitialLinks, ...
    100*switchShareNoCluster);

fprintf("Mean opportunity gap V-S:\n");

fprintf( ...
    "  Cluster bonus ON:  %+8.4f\n", ...
    mean(gapWithCluster));

fprintf( ...
    "  Cluster bonus OFF: %+8.4f\n\n", ...
    mean(gapNoCluster));

fprintf("Local/global opportunity choice:\n");

fprintf( ...
    "  Local share, bonus ON:  %.2f%%\n", ...
    100*localOpportunityShareWithCluster);

fprintf( ...
    "  Local share, bonus OFF: %.2f%%\n\n", ...
    100*localOpportunityShareNoCluster);

fprintf("Best raw candidate in same cluster:\n");

fprintf( ...
    "  Bonus ON:  %.2f%%\n", ...
    100*bestCandidateSameClusterShareWithCluster);

fprintf( ...
    "  Bonus OFF: %.2f%%\n\n", ...
    100*bestCandidateSameClusterShareNoCluster);

fprintf("Saved to:\n  %s\n", outputDir);
