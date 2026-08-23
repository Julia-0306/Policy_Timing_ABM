%% VALIDATE_TRADE_VOLUME_ADJUSTMENT
% Unit-style diagnostic for the new market-potential / trade-volume
% adjustment mechanism.
%
% Tests:
%   higher new market potential -> higher destination volume
%   equal market potential      -> unchanged destination volume
%   lower new market potential  -> lower destination volume
%   exact destination volume reached after five surviving annual adjustment steps
%
% This script does NOT modify the benchmark model.

clear;
clc;

%% Paths
scriptDir = fileparts(mfilename("fullpath"));
projectRoot = fileparts(fileparts(scriptDir));
addpath(fullfile(projectRoot, "src"));

%% Synthetic state
N = 5;
C = 1;

state = struct();

state.A = false(N,N,C);
state.W = zeros(N,N,C);

state.A(1,2,1) = true;
state.W(1,2,1) = 10;

state.A(2,3,1) = true;
state.W(2,3,1) = 10;

state.A(3,4,1) = true;
state.W(3,4,1) = 10;

state.isAdjusting = false(N,N,C);
state.adjustmentAge = zeros(N,N,C);
state.adjustmentStartWeight = zeros(N,N,C);
state.adjustmentDestinationWeight = zeros(N,N,C);

%% Switching decisions

switchDecisions = struct( ...
    "i", {}, ...
    "oldPartner", {}, ...
    "newPartner", {}, ...
    "commodity", {}, ...
    "oldMarketPotential", {}, ...
    "newMarketPotential", {});

% Higher potential
switchDecisions(1).i = 1;
switchDecisions(1).oldPartner = 2;
switchDecisions(1).newPartner = 3;
switchDecisions(1).commodity = 1;
switchDecisions(1).oldMarketPotential = 0.30;
switchDecisions(1).newMarketPotential = 0.80;

% Equal potential
switchDecisions(2).i = 2;
switchDecisions(2).oldPartner = 3;
switchDecisions(2).newPartner = 4;
switchDecisions(2).commodity = 1;
switchDecisions(2).oldMarketPotential = 0.50;
switchDecisions(2).newMarketPotential = 0.50;

% Lower potential
switchDecisions(3).i = 3;
switchDecisions(3).oldPartner = 4;
switchDecisions(3).newPartner = 5;
switchDecisions(3).commodity = 1;
switchDecisions(3).oldMarketPotential = 0.80;
switchDecisions(3).newMarketPotential = 0.30;

%% Expected destination volumes

oldVolume = 10;

expectedDestinationHigher = oldVolume * (1 + 0.80 - 0.30);
expectedDestinationEqual  = oldVolume * (1 + 0.50 - 0.50);
expectedDestinationLower  = oldVolume * (1 + 0.30 - 0.80);

assert(abs(expectedDestinationHigher - 15) < 1e-12);
assert(abs(expectedDestinationEqual  - 10) < 1e-12);
assert(abs(expectedDestinationLower  -  5) < 1e-12);

%% Apply replacement

state = update_network(state, switchDecisions);

%% Initial volume must be preserved

assert(abs(state.W(1,3,1) - 10) < 1e-12, ...
    "Higher-potential replacement did not start at old realized volume.");

assert(abs(state.W(2,4,1) - 10) < 1e-12, ...
    "Equal-potential replacement did not start at old realized volume.");

assert(abs(state.W(3,5,1) - 10) < 1e-12, ...
    "Lower-potential replacement did not start at old realized volume.");

%% Destination-volume direction

destinationHigher = state.adjustmentDestinationWeight(1,3,1);
destinationEqual  = state.adjustmentDestinationWeight(2,4,1);
destinationLower  = state.adjustmentDestinationWeight(3,5,1);

assert(destinationHigher > oldVolume, ...
    "Higher new market potential must imply a higher destination volume.");

assert(abs(destinationEqual - oldVolume) < 1e-12, ...
    "Equal market potential must imply an unchanged destination volume.");

assert(destinationLower < oldVolume, ...
    "Lower new market potential must imply a lower destination volume.");

assert(abs(destinationHigher - expectedDestinationHigher) < 1e-12);
assert(abs(destinationEqual  - expectedDestinationEqual)  < 1e-12);
assert(abs(destinationLower  - expectedDestinationLower)  < 1e-12);

%% Adjustment flags

assert(state.isAdjusting(1,3,1), ...
    "Higher-potential relationship should be adjusting.");

assert(~state.isAdjusting(2,4,1), ...
    "Equal-potential relationship should not require adjustment.");

assert(state.isAdjusting(3,5,1), ...
    "Lower-potential relationship should be adjusting.");

%% Newly created links remain age zero during formation transition

H = 5;

state = update_trade_volume_adjustment( ...
    state, ...
    switchDecisions, ...
    H);

assert(state.adjustmentAge(1,3,1) == 0);
assert(state.adjustmentAge(3,5,1) == 0);

assert(abs(state.W(1,3,1) - 10) < 1e-12);
assert(abs(state.W(3,5,1) - 10) < 1e-12);

%% Five-year adjustment path

emptyNewLinks = struct( ...
    "i", {}, ...
    "oldPartner", {}, ...
    "newPartner", {}, ...
    "commodity", {});

year = (0:5)';

higherPath = zeros(6,1);
equalPath  = zeros(6,1);
lowerPath  = zeros(6,1);

higherPath(1) = state.W(1,3,1);
equalPath(1)  = state.W(2,4,1);
lowerPath(1)  = state.W(3,5,1);

for a = 1:5

    state = update_trade_volume_adjustment( ...
        state, ...
        emptyNewLinks, ...
        H);

    higherPath(a+1) = state.W(1,3,1);
    equalPath(a+1)  = state.W(2,4,1);
    lowerPath(a+1)  = state.W(3,5,1);

end

expectedHigherPath = [10;11;12;13;14;15];
expectedEqualPath  = [10;10;10;10;10;10];
expectedLowerPath  = [10;9;8;7;6;5];

assert(max(abs(higherPath - expectedHigherPath)) < 1e-12, ...
    "Higher-potential path is incorrect.");

assert(max(abs(equalPath - expectedEqualPath)) < 1e-12, ...
    "Equal-potential path is incorrect.");

assert(max(abs(lowerPath - expectedLowerPath)) < 1e-12, ...
    "Lower-potential path is incorrect.");

%% Exact destination volume after five surviving years

assert(abs(state.W(1,3,1) - expectedDestinationHigher) < 1e-12);
assert(abs(state.W(2,4,1) - expectedDestinationEqual)  < 1e-12);
assert(abs(state.W(3,5,1) - expectedDestinationLower)  < 1e-12);

assert(~state.isAdjusting(1,3,1), ...
    "Higher-potential relationship should stop adjusting at destination volume.");

assert(~state.isAdjusting(3,5,1), ...
    "Lower-potential relationship should stop adjusting at destination volume.");

%% Output

resultsTable = table( ...
    year, ...
    higherPath, ...
    equalPath, ...
    lowerPath, ...
    'VariableNames', { ...
        'relationshipAge', ...
        'higherPotentialVolume', ...
        'equalPotentialVolume', ...
        'lowerPotentialVolume'});

fprintf("\n");
fprintf("============================================================\n");
fprintf(" Trade-volume adjustment validation\n");
fprintf("============================================================\n\n");

disp(resultsTable);

fprintf("Expected destination volumes:\n");
fprintf("  Higher potential: %.2f\n", expectedDestinationHigher);
fprintf("  Equal potential:  %.2f\n", expectedDestinationEqual);
fprintf("  Lower potential:  %.2f\n\n", expectedDestinationLower);

fprintf("ALL TESTS PASSED.\n\n");

fprintf("Confirmed:\n");
fprintf("  1. Replacement initially preserves realized trade volume.\n");
fprintf("  2. Higher market potential produces a higher destination volume.\n");
fprintf("  3. Equal market potential leaves the destination volume unchanged.\n");
fprintf("  4. Lower market potential produces a lower destination volume.\n");
fprintf("  5. Adjustment is linear.\n");
fprintf("  6. Exact destination volume is reached after five surviving years.\n");
