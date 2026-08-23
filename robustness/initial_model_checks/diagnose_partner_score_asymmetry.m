%% DIAGNOSE_PARTNER_SCORE_ASYMMETRY
% Investigates whether high first-period switching is driven by using
% different trade-related terms for current and potential relationships.
%
% Actual model:
%   current score   = Phi - distance + current bilateral trade share
%   potential score = Phi - distance + importer market potential
%
% Counterfactual diagnostics:
%   CF1: importer market potential on BOTH sides
%   CF2: no trade-related term on EITHER side
%
% This script does NOT modify the model.

clear; clc;

%% Paths
scriptDir = fileparts(mfilename("fullpath"));
projectRoot = fileparts(fileparts(scriptDir));

addpath(fullfile(projectRoot,"src"));
addpath(fullfile(projectRoot,"scenarios"));

dataDir = fullfile(projectRoot,"data");
outputDir = fullfile(projectRoot,"results","robustness", ...
    "initial_model_checks","partner_score_asymmetry");

if ~exist(outputDir,"dir")
    mkdir(outputDir);
end

%% Setup
rng(42,"twister");
data = load_model_data(dataDir);

params.p = 0.50;
params.eL = 0.10;
params.eG = 0.20;

state = initialize_network(data);

c = 1;
commodityName = string(data.commodity_names(c));

A = state.A(:,:,c);
W = state.W(:,:,c);
community = state.community;
distance = state.distance;
iso3 = string(state.iso3);

N = size(A,1);

%% Importer potential
importerTotal = sum(W,1)';
mx = max(importerTotal);

importPotential = zeros(N,1);
if mx > 0
    importPotential = importerTotal ./ mx;
end

%% Storage
nLinks = nnz(A);

exporter = strings(nLinks,1);
currentImporter = strings(nLinks,1);
bestAlternative = strings(nLinks,1);

currentCommunity = zeros(nLinks,1);
bestAltCommunity = zeros(nLinks,1);
communityGap = zeros(nLinks,1);

currentDistance = zeros(nLinks,1);
bestAltDistance = zeros(nLinks,1);
distanceGap = zeros(nLinks,1);

currentTradeShare = zeros(nLinks,1);
currentImporterPotential = zeros(nLinks,1);
bestAltMarketPotential = zeros(nLinks,1);
tradeTermGap = zeros(nLinks,1);

actualCurrentScore = zeros(nLinks,1);
actualOpportunity = zeros(nLinks,1);
actualGap = zeros(nLinks,1);
actualSwitch = false(nLinks,1);

cf1CurrentScore = zeros(nLinks,1);
cf1Opportunity = zeros(nLinks,1);
cf1Gap = zeros(nLinks,1);
cf1Switch = false(nLinks,1);

cf2CurrentScore = zeros(nLinks,1);
cf2Opportunity = zeros(nLinks,1);
cf2Gap = zeros(nLinks,1);
cf2Switch = false(nLinks,1);

rawBestAltScore = zeros(nLinks,1);
rawScoreGap = zeros(nLinks,1);

row = 0;

%% Diagnose every initial link
for i = 1:N

    partners = find(A(i,:));
    exporterTotal = sum(W(i,partners));

    for jj = 1:numel(partners)

        j = partners(jj);
        row = row + 1;

        exporter(row) = iso3(i);
        currentImporter(row) = iso3(j);

        phiJ = double(community(i) == community(j));
        dJ = distance(i,j);
        shareJ = W(i,j) / exporterTotal;
        potentialJ = importPotential(j);

        currentCommunity(row) = phiJ;
        currentDistance(row) = dJ;
        currentTradeShare(row) = shareJ;
        currentImporterPotential(row) = potentialJ;

        actualCurrentScore(row) = phiJ - dJ + shareJ;
        cf1CurrentScore(row) = phiJ - dJ + potentialJ;
        cf2CurrentScore(row) = phiJ - dJ;

        feasible = true(1,N);
        feasible(i) = false;
        feasible(A(i,:)) = false;
        feasible(importPotential' <= 0) = false;

        K = find(feasible);

        if isempty(K)
            actualOpportunity(row) = -Inf;
            cf1Opportunity(row) = -Inf;
            cf2Opportunity(row) = -Inf;
            actualGap(row) = -Inf;
            cf1Gap(row) = -Inf;
            cf2Gap(row) = -Inf;
            continue;
        end

        sActual = zeros(1,numel(K));
        sCF2 = zeros(1,numel(K));

        for kk = 1:numel(K)
            k = K(kk);
            phiK = double(community(i) == community(k));
            dK = distance(i,k);
            potK = importPotential(k);

            sActual(kk) = phiK - dK + potK;
            sCF2(kk) = phiK - dK;
        end

        localMask = community(K)' == community(i);
        globalMask = ~localMask;

        [~,~,Vactual] = relationship_value( ...
            sActual, localMask, globalMask, params.eL, params.eG);

        [~,~,Vcf2] = relationship_value( ...
            sCF2, localMask, globalMask, params.eL, params.eG);

        % CF1 potential side is identical to actual potential side.
        Vcf1 = Vactual;

        actualOpportunity(row) = Vactual;
        cf1Opportunity(row) = Vcf1;
        cf2Opportunity(row) = Vcf2;

        actualGap(row) = Vactual - actualCurrentScore(row);
        cf1Gap(row) = Vcf1 - cf1CurrentScore(row);
        cf2Gap(row) = Vcf2 - cf2CurrentScore(row);

        actualSwitch(row) = actualCurrentScore(row) < Vactual;
        cf1Switch(row) = cf1CurrentScore(row) < Vcf1;
        cf2Switch(row) = cf2CurrentScore(row) < Vcf2;

        [bestRaw,idx] = max(sActual);
        kBest = K(idx);

        bestAlternative(row) = iso3(kBest);
        bestAltCommunity(row) = double(community(i) == community(kBest));
        bestAltDistance(row) = distance(i,kBest);
        bestAltMarketPotential(row) = importPotential(kBest);

        communityGap(row) = bestAltCommunity(row) - currentCommunity(row);
        distanceGap(row) = currentDistance(row) - bestAltDistance(row);
        tradeTermGap(row) = bestAltMarketPotential(row) - currentTradeShare(row);

        rawBestAltScore(row) = bestRaw;
        rawScoreGap(row) = bestRaw - actualCurrentScore(row);
    end
end

assert(row == nLinks,"Unexpected number of links.");

%% Detailed output
detailTable = table( ...
    exporter,currentImporter,bestAlternative, ...
    currentCommunity,bestAltCommunity,communityGap, ...
    currentDistance,bestAltDistance,distanceGap, ...
    currentTradeShare,currentImporterPotential,bestAltMarketPotential,tradeTermGap, ...
    actualCurrentScore,rawBestAltScore,rawScoreGap, ...
    actualOpportunity,actualGap,actualSwitch, ...
    cf1CurrentScore,cf1Opportunity,cf1Gap,cf1Switch, ...
    cf2CurrentScore,cf2Opportunity,cf2Gap,cf2Switch);

writetable(detailTable,fullfile(outputDir,"partner_score_asymmetry_detail.csv"));

%% Summary
summaryTable = table( ...
    commodityName,nLinks, ...
    sum(actualSwitch),mean(actualSwitch), ...
    sum(cf1Switch),mean(cf1Switch), ...
    sum(cf2Switch),mean(cf2Switch), ...
    mean(currentCommunity),mean(bestAltCommunity),mean(communityGap), ...
    mean(currentDistance),mean(bestAltDistance),mean(distanceGap), ...
    mean(currentTradeShare),mean(currentImporterPotential), ...
    mean(bestAltMarketPotential),mean(tradeTermGap), ...
    mean(rawScoreGap),mean(actualGap),mean(cf1Gap),mean(cf2Gap), ...
    'VariableNames',{ ...
    'commodity','nInitialLinks', ...
    'nSwitchActual','switchShareActual', ...
    'nSwitchCF1_MarketPotentialBothSides','switchShareCF1', ...
    'nSwitchCF2_NoTradeTerm','switchShareCF2', ...
    'meanCurrentCommunity','meanBestAltCommunity','meanCommunityAdvantageAlt', ...
    'meanCurrentDistance','meanBestAltDistance','meanDistanceAdvantageAlt', ...
    'meanCurrentTradeShare','meanCurrentImporterPotential', ...
    'meanBestAltMarketPotential','meanTradeTermAdvantageAlt', ...
    'meanRawScoreGap','meanActualOpportunityGap','meanCF1Gap','meanCF2Gap'});

writetable(summaryTable,fullfile(outputDir,"partner_score_asymmetry_summary.csv"));

save(fullfile(outputDir,"partner_score_asymmetry.mat"), ...
    "detailTable","summaryTable","params","commodityName","-v7.3");

%% Console
fprintf("\n============================================================\n");
fprintf(" Partner-score asymmetry diagnostic\n");
fprintf("============================================================\n\n");

disp(summaryTable);

fprintf("\nSwitching rates:\n");
fprintf(" Actual rule:                    %d/%d (%.2f%%)\n", ...
    sum(actualSwitch),nLinks,100*mean(actualSwitch));
fprintf(" CF1 market potential both sides:%d/%d (%.2f%%)\n", ...
    sum(cf1Switch),nLinks,100*mean(cf1Switch));
fprintf(" CF2 no trade term either side:  %d/%d (%.2f%%)\n\n", ...
    sum(cf2Switch),nLinks,100*mean(cf2Switch));

fprintf("Mean alternative advantages:\n");
fprintf(" Community:  %+8.4f\n",mean(communityGap));
fprintf(" Distance:   %+8.4f\n",mean(distanceGap));
fprintf(" Trade term: %+8.4f\n",mean(tradeTermGap));
fprintf(" Raw gap:    %+8.4f\n\n",mean(rawScoreGap));

fprintf("Trade terms:\n");
fprintf(" Current bilateral trade share: %.4f\n",mean(currentTradeShare));
fprintf(" Current importer potential:     %.4f\n",mean(currentImporterPotential));
fprintf(" Best-alt market potential:      %.4f\n",mean(bestAltMarketPotential));

fprintf("\nSaved to:\n  %s\n",outputDir);
