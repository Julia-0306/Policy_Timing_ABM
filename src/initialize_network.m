function state = initialize_network(data)
% INITIALIZE_NETWORK
% Creates the stylized international trade network at t = 1.
%
% The network topology is synthetic. Empirical/semi-empirical information
% enters through geography, regulator identities, and deforestation-risk
% intensity.
%
% -------------------------------------------------------------------------
% STRUCTURAL INITIALIZATION ASSUMPTIONS
% -------------------------------------------------------------------------
%
% 1. Number of agents:
%
%       N = 30
%
% 2. Commodity layers:
%
%       C = 4
%       palm oil, soy, timber, paper
%
% 3. Trade communities:
%
%       K = 5
%
% 4. Initial partners:
%
%       Each exporter has exactly 5 outgoing partners per commodity layer
%       whenever at least 5 feasible destinations exist.
%
%       Initial partner formation follows the same basic structural logic
%       that later makes trade relationships attractive:
%
%           S_init_ij = Phi_ij - d_ij
%
%       where:
%
%           Phi_ij = 1 if i and j belong to the same trade community
%                    0 otherwise
%
%           d_ij   = normalized bilateral geographic distance in [0,1]
%
%       Higher-scoring destinations are more likely to be selected.
%       Selection remains stochastic and is performed without replacement.
%
%       Import potential is NOT used at initialization because it is an
%       endogenous characteristic of the weighted network and therefore
%       cannot be calculated before the initial network exists.
%
% 5. Initial trade weights:
%
%       W_ij^{c,1} is drawn uniformly from [2,8] for active links.
%
%       These initial relationships are interpreted as already-established
%       trade relationships.
%
% 6. Regulatory exposure guarantee:
%
%       Each regulatory jurisdiction (EU, UK, US) is guaranteed at least
%       eight incoming links per commodity layer at t = 1.
%
%       The EU is treated as a regulatory GROUP: a link to any EU member
%       counts toward EU exposure. UK and US each contain one country in
%       the current regulator data.
%
%       If a jurisdiction has fewer than eight incoming links, existing
%       exporter links are reassigned one-for-one.
%
%       The reassignment follows the same initialization attractiveness
%       logic based on community membership and distance.
%
%       Exporter out-degree and initial total trade volume are preserved.
%
% -------------------------------------------------------------------------
% IMPORTANT IMPLEMENTATION NOTE
% -------------------------------------------------------------------------
%
% Initial network generation and subsequent behavioural adaptation are
% distinct stages, but they now share the same basic structural logic:
%
%       community advantage
%       geographic distance
%
% After N(1) has been created, the dynamic model additionally observes
% endogenous importer market potential, current trade importance,
% switching costs, and policy exposure.
%
% Thus initialization is economically consistent with subsequent partner
% evaluation without assuming that the initial network is already optimal.
%
% -------------------------------------------------------------------------
% COMMODITY PARTICIPATION
% -------------------------------------------------------------------------
%
% Commodity-participation logic is NOT added here.
%
% The current implementation initializes all N countries in every commodity
% layer.
%
% -------------------------------------------------------------------------
% TRADE-ADJUSTMENT STATE
% -------------------------------------------------------------------------
%
% Relationships present at t = 1 are established relationships and are not
% in adjustment.
%
% Replacement relationships formed during the simulation can subsequently
% enter the adjustment process.
%
% State arrays:
%
%       isAdjusting
%       adjustmentAge
%       adjustmentStartWeight
%       adjustmentDestinationWeight
%
% All four are initialized to zero/false.


N = data.N;
C = data.C;


assert( ...
    N == 30, ...
    "Current model initialization expects 30 countries.");


%% ------------------------------------------------------------------------
% Fixed structural assumptions
%% ------------------------------------------------------------------------

K = 5;

maxPartners = 5;

weightMin = 2;
weightMax = 8;

minRegulatorIncoming = 8;


assert( ...
    size(data.distance,1) == N && ...
    size(data.distance,2) == N, ...
    "data.distance must be an N-by-N matrix.");


%% ------------------------------------------------------------------------
% Assign balanced synthetic trade communities
%% ------------------------------------------------------------------------
%
% Communities are fixed structural attributes.
%
% Assignment is independent of geographic location.
%
% With N = 30 and K = 5, each community contains six countries.

baseCommunity = ...
    repelem( ...
        (1:K)', ...
        ceil(N / K));


baseCommunity = ...
    baseCommunity(1:N);


perm = ...
    randperm(N);


community = ...
    zeros(N,1);


community(perm) = ...
    baseCommunity;


%% ------------------------------------------------------------------------
% Same-community indicator Phi
%% ------------------------------------------------------------------------

Phi = ...
    double( ...
        community == community');


%% ------------------------------------------------------------------------
% Initialize adjacency and trade weights
%% ------------------------------------------------------------------------
%
% Initial partner attractiveness:
%
%       S_init_ij = Phi_ij - d_ij
%
% Initial partners are sampled probabilistically without replacement.
%
% This means:
%
%   - same-community partners are more likely;
%   - geographically closer partners are more likely;
%   - cross-community and distant links remain possible;
%   - the initial network is not deterministically optimized.

A = ...
    false(N,N,C);


W = ...
    zeros(N,N,C);


for c = 1:C


    for i = 1:N


        %% -------------------------------------------------------------
        % Feasible destinations
        %% -------------------------------------------------------------

        candidates = ...
            setdiff( ...
                1:N, ...
                i);


        nPartners = ...
            min( ...
                maxPartners, ...
                numel(candidates));


        %% -------------------------------------------------------------
        % Initialization attractiveness
        %% -------------------------------------------------------------

        initializationScores = ...
            Phi(i,candidates) ...
            - data.distance(i,candidates);


        %% -------------------------------------------------------------
        % Probabilistic partner selection
        %% -------------------------------------------------------------

        selected = ...
            weighted_sample_without_replacement( ...
                candidates, ...
                initializationScores, ...
                nPartners);


        %% -------------------------------------------------------------
        % Create links
        %% -------------------------------------------------------------

        A(i,selected,c) = ...
            true;


        %% -------------------------------------------------------------
        % Assign initial established trade volumes
        %% -------------------------------------------------------------

        W(i,selected,c) = ...
            weightMin ...
            + (weightMax - weightMin) ...
            .* rand(1,nPartners);


    end


end


%% ------------------------------------------------------------------------
% Regulator information
%% ------------------------------------------------------------------------

if isfield(data, "regulator_group")


    regulatorGroup = ...
        string( ...
            data.regulator_group(:));


elseif isfield(data, "is_regulator")


    error([ ...
        "data.is_regulator exists but data.regulator_group is missing. " ...
        "The exposure guarantee requires regulator_group labels EU/UK/US." ...
    ]);


else


    error([ ...
        "Regulator information is missing from data. Expected field " ...
        "data.regulator_group." ...
    ]);


end


jurisdictions = ...
    ["EU","UK","US"];


%% ------------------------------------------------------------------------
% Enforce minimum policy exposure
%% ------------------------------------------------------------------------
%
% Each regulatory jurisdiction must have at least eight incoming links in
% every commodity layer.
%
% If ordinary initialization does not generate enough exposure:
%
%   1. identify feasible exporter -> regulator links;
%   2. evaluate them using the same initialization score:
%
%          Phi_ik - d_ik
%
%   3. probabilistically select an economically plausible reassignment;
%   4. remove the least-attractive removable relationship of that exporter;
%   5. transfer its trade weight to the new regulator link.
%
% This preserves:
%
%   - exporter out-degree;
%   - total initial exporter trade volume;
%   - minimum exposure of regulator groups already secured.


for c = 1:C


    for g = 1:numel(jurisdictions)


        jurisdiction = ...
            jurisdictions(g);


        regulatorNodes = ...
            find( ...
                regulatorGroup == jurisdiction);


        assert( ...
            ~isempty(regulatorNodes), ...
            "No nodes found for regulatory jurisdiction '%s'.", ...
            jurisdiction);


        currentExposure = ...
            count_group_incoming_links( ...
                A(:,:,c), ...
                regulatorNodes);


        while currentExposure < minRegulatorIncoming


            %% ---------------------------------------------------------
            % Construct feasible exporter -> regulator pairs
            %% ---------------------------------------------------------

            feasibleExporters = [];
            feasibleTargets = [];
            feasibleScores = [];


            for i = 1:N


                %% Exporter must currently have relationships

                if ~any(A(i,:,c))

                    continue;

                end


                %% Exporter already linked to jurisdiction

                if any(A(i,regulatorNodes,c))

                    continue;

                end


                %% Possible regulator destinations, excluding self

                validTargets = ...
                    regulatorNodes( ...
                        regulatorNodes ~= i);


                if isempty(validTargets)

                    continue;

                end


                %% -----------------------------------------------------
                % Check whether exporter has a safely removable link
                %% -----------------------------------------------------

                currentPartners = ...
                    find(A(i,:,c));


                removable = ...
                    false(size(currentPartners));


                for r = 1:numel(currentPartners)


                    oldPartner = ...
                        currentPartners(r);


                    oldGroup = ...
                        regulatorGroup(oldPartner);


                    %% Protect regulator groups already at minimum exposure

                    if any(oldGroup == jurisdictions)


                        oldGroupNodes = ...
                            find( ...
                                regulatorGroup == oldGroup);


                        oldGroupExposure = ...
                            count_group_incoming_links( ...
                                A(:,:,c), ...
                                oldGroupNodes);


                        if oldGroupExposure <= minRegulatorIncoming

                            removable(r) = false;

                            continue;

                        end


                    end


                    removable(r) = true;


                end


                if ~any(removable)

                    continue;

                end


                %% -----------------------------------------------------
                % Add feasible exporter-target pairs
                %% -----------------------------------------------------

                for tt = 1:numel(validTargets)


                    target = ...
                        validTargets(tt);


                    pairScore = ...
                        Phi(i,target) ...
                        - data.distance(i,target);


                    feasibleExporters(end+1) = i; %#ok<AGROW>

                    feasibleTargets(end+1) = target; %#ok<AGROW>

                    feasibleScores(end+1) = pairScore; %#ok<AGROW>


                end


            end


            %% ---------------------------------------------------------
            % Verify that exposure can be enforced
            %% ---------------------------------------------------------

            if isempty(feasibleExporters)


                error([ ...
                    "Unable to enforce minimum incoming exposure for %s " ...
                    "in commodity layer %d while preserving exporter " ...
                    "out-degree and other regulatory exposure guarantees." ...
                ], ...
                    jurisdiction, ...
                    c);


            end


            %% ---------------------------------------------------------
            % Select economically plausible exporter-target pair
            %% ---------------------------------------------------------

            pairIndex = ...
                weighted_sample_without_replacement( ...
                    1:numel(feasibleExporters), ...
                    feasibleScores, ...
                    1);


            i = ...
                feasibleExporters(pairIndex);


            target = ...
                feasibleTargets(pairIndex);


            %% ---------------------------------------------------------
            % Find removable existing relationships
            %% ---------------------------------------------------------

            currentPartners = ...
                find(A(i,:,c));


            removable = ...
                false(size(currentPartners));


            for r = 1:numel(currentPartners)


                oldPartner = ...
                    currentPartners(r);


                oldGroup = ...
                    regulatorGroup(oldPartner);


                if any(oldGroup == jurisdictions)


                    oldGroupNodes = ...
                        find( ...
                            regulatorGroup == oldGroup);


                    oldGroupExposure = ...
                        count_group_incoming_links( ...
                            A(:,:,c), ...
                            oldGroupNodes);


                    if oldGroupExposure <= minRegulatorIncoming

                        removable(r) = false;

                        continue;

                    end


                end


                removable(r) = true;


            end


            removablePartners = ...
                currentPartners(removable);


            if isempty(removablePartners)


                error( ...
                    "Selected exporter has no safely removable relationship.");


            end


            %% ---------------------------------------------------------
            % Remove least-attractive existing relationship
            %% ---------------------------------------------------------
            %
            % Use the same initialization score:
            %
            %       Phi_ij - d_ij

            existingScores = ...
                Phi(i,removablePartners) ...
                - data.distance(i,removablePartners);


            [~, worstIndex] = ...
                min(existingScores);


            oldPartner = ...
                removablePartners(worstIndex);


            %% ---------------------------------------------------------
            % Preserve existing trade weight
            %% ---------------------------------------------------------

            oldWeight = ...
                W(i,oldPartner,c);


            %% ---------------------------------------------------------
            % One-for-one reassignment
            %% ---------------------------------------------------------

            A(i,oldPartner,c) = ...
                false;


            W(i,oldPartner,c) = ...
                0;


            A(i,target,c) = ...
                true;


            W(i,target,c) = ...
                oldWeight;


            %% ---------------------------------------------------------
            % Recalculate regulatory exposure
            %% ---------------------------------------------------------

            currentExposure = ...
                count_group_incoming_links( ...
                    A(:,:,c), ...
                    regulatorNodes);


        end


    end


end


%% ------------------------------------------------------------------------
% Verify initialization constraints
%% ------------------------------------------------------------------------

for c = 1:C


    %% No self-links

    assert( ...
        ~any(diag(A(:,:,c))), ...
        "Self-link detected in commodity layer %d.", ...
        c);


    %% Every exporter retains exactly five outgoing relationships

    outDegree = ...
        sum( ...
            A(:,:,c), ...
            2);


    expectedPartners = ...
        min( ...
            maxPartners, ...
            N - 1);


    assert( ...
        all(outDegree == expectedPartners), ...
        "Initial out-degree constraint violated in commodity layer %d.", ...
        c);


    %% Regulatory exposure guarantees

    for g = 1:numel(jurisdictions)


        regulatorNodes = ...
            find( ...
                regulatorGroup == jurisdictions(g));


        exposure = ...
            count_group_incoming_links( ...
                A(:,:,c), ...
                regulatorNodes);


        assert( ...
            exposure >= minRegulatorIncoming, ...
            "Exposure guarantee failed for %s in commodity layer %d.", ...
            jurisdictions(g), ...
            c);


    end


end


%% ------------------------------------------------------------------------
% Adjustment-state arrays
%% ------------------------------------------------------------------------
%
% All relationships present at t = 1 are established.
%
% They therefore begin outside the adjustment process.

isAdjusting = ...
    false(N,N,C);


adjustmentAge = ...
    zeros(N,N,C);


adjustmentStartWeight = ...
    zeros(N,N,C);


adjustmentDestinationWeight = ...
    zeros(N,N,C);


%% ------------------------------------------------------------------------
% State
%% ------------------------------------------------------------------------

state.A = ...
    A;


state.W = ...
    W;


state.community = ...
    community;


state.Phi = ...
    Phi;


state.distance = ...
    data.distance;


state.delta = ...
    data.delta;


state.iso3 = ...
    data.iso3;


state.country_name = ...
    data.country_name;


state.commodity_names = ...
    data.commodity_names;


%% Adjustment state

state.isAdjusting = ...
    isAdjusting;


state.adjustmentAge = ...
    adjustmentAge;


state.adjustmentStartWeight = ...
    adjustmentStartWeight;


state.adjustmentDestinationWeight = ...
    adjustmentDestinationWeight;


end


%% =========================================================================
% LOCAL FUNCTIONS
%% =========================================================================


function selected = weighted_sample_without_replacement( ...
    candidates, ...
    scores, ...
    nSelect)
% WEIGHTED_SAMPLE_WITHOUT_REPLACEMENT
%
% Selects destinations probabilistically without replacement.
%
% Higher initialization scores imply higher selection probabilities.
%
% Probabilities at each draw are proportional to:
%
%       exp(score)
%
% No additional choice-sensitivity parameter is introduced at
% initialization.
%
% This preserves stochastic initial networks while making economically
% attractive relationships more likely.


candidates = ...
    candidates(:)';


scores = ...
    scores(:)';


assert( ...
    numel(candidates) == numel(scores), ...
    "Candidates and scores must have the same length.");


nSelect = ...
    min( ...
        nSelect, ...
        numel(candidates));


selected = ...
    zeros(1,nSelect);


remainingCandidates = ...
    candidates;


remainingScores = ...
    scores;


for s = 1:nSelect


    %% Numerical stabilization

    stabilizedScores = ...
        remainingScores ...
        - max(remainingScores);


    weights = ...
        exp(stabilizedScores);


    totalWeight = ...
        sum(weights);


    %% Defensive fallback

    if ...
        ~isfinite(totalWeight) || ...
        totalWeight <= 0


        probabilities = ...
            ones(size(weights)) ...
            ./ numel(weights);


    else


        probabilities = ...
            weights ...
            ./ totalWeight;


    end


    %% Random draw

    cumulative = ...
        cumsum(probabilities);


    u = ...
        rand;


    idx = ...
        find( ...
            u <= cumulative, ...
            1, ...
            "first");


    if isempty(idx)

        idx = ...
            numel(remainingCandidates);

    end


    selected(s) = ...
        remainingCandidates(idx);


    %% Remove selected candidate

    remainingCandidates(idx) = [];
    remainingScores(idx) = [];


end


end


function nIncoming = count_group_incoming_links( ...
    Ac, ...
    groupNodes)
% COUNT_GROUP_INCOMING_LINKS
%
% Counts directed links whose destination belongs to the specified
% regulatory jurisdiction.
%
% Ac is the N-by-N adjacency matrix for one commodity layer.


nIncoming = ...
    nnz( ...
        Ac(:,groupNodes));


end