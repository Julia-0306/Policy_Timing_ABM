# ODD Model Description: Adaptive Trade-Network Model of Environmental Policy Timing

## 1. Purpose and patterns

### Purpose

The model is a stylized adaptive trade-network agent-based model
designed to isolate how the **timing of importer-side environmental
regulation** changes trade-network adjustment and environmental
outcomes.

The central mechanism is that exporters continuously evaluate their
existing trade relationships against alternative import markets.
Environmental regulation changes the attractiveness of regulated
importers, causing exporters to adapt their trade relationships. Because
these adaptations change the network configuration on which later policy
interventions operate, different regulatory sequences can generate
different transition paths even when eventual regulatory coverage is
identical.

The model is therefore intended as a **mechanism-exploration model**,
not as a forecast of country-level trade.

### Main question

How does the timing and coordination of otherwise comparable
importer-side environmental regulation affect:

-   trade-network restructuring;
-   exporter switching behaviour;
-   trade volumes; and
-   embodied deforestation-risk exposure?

### Patterns / model behaviour of interest

The model is evaluated primarily through internally generated
comparative patterns across scenarios rather than by reproducing a
single historical trade network. Key patterns include:

-   endogenous network adaptation in the absence of regulation;
-   additional network restructuring after regulatory shocks;
-   persistence of existing trade relationships because adjustment is
    costly;
-   upward, unchanged, or downward trade-volume adjustment following the
    formation of replacement relationships;
-   different network trajectories under different policy schedules; and
-   differences in aggregate embodied deforestation-risk exposure across
    policy schedules.

The principal comparison holds the behavioural model fixed while
changing the timing of regulation.

------------------------------------------------------------------------

## 2. Entities, state variables and scales

### 2.1 Entities

The model contains **30 country agents**. Each node has a fixed model ID,
ISO3 code, and country identity.

All countries can act as both exporters and importers. Roles are
relationship-specific: in a directed link $i\rightarrow j$, country $i$ is
the exporter and country $j$ is the importer.

Self-trade is excluded.

The **EU, UK and US** are designated as potential regulators. The EU is
represented by its constituent country nodes, which act collectively as a
regulatory group, whereas the UK and US are individual country nodes. These
nodes otherwise follow the same behavioural rules as all other countries.
Regulator identity is fixed, while regulatory exposure depends on the
scenario and simulation period.

### 2.2 Commodity layers

Trade is represented in four separate commodity layers:

1.  palm oil;
2.  soy;
3.  timber; and
4.  paper.

All 30 countries are present in every commodity layer.

One model period represents **one year**.

The simulation runs for **20 periods**.

### 2.3 Node attributes

#### Fixed throughout the simulation

-   **Country identity**
-   **Trade group:** one of five synthetic Groups
-   **Geographic location**
-   **Regulator identity:** EU, UK, US, or non-regulator
-   **Commodity-specific deforestation intensity**

Bilateral distance is derived from country locations and remains fixed.

#### Recalculated or state-dependent

-   **Import-market potential**, where applicable, is calculated from
    the current model/network state rather than treated as a permanently
    fixed country characteristic.

### 2.4 Link attributes

A directed link represents an exporter--importer trade relationship in a
specific commodity layer.

Link-level information includes:

-   exporter $i$;
-   importer $j$;
-   commodity;
-   active/inactive relationship status;
-   current trade volume;
-   same-group status, derived from fixed trade Groups;
-   bilateral distance, derived from node locations;
-   regulatory exposure;
-   trade-volume adjustment status;
-   relationship age;
-   initial replacement volume; and
-   destination volume.

### 2.5 Network state

The time-varying model state is

```math
\mathcal{S}_t
=
\left\{
\left(A^{c,t},W^{c,t}\right)_{c\in C},
\mathcal{J}_t,
\boldsymbol{\rho}^{t}
\right\},
```

where $A^{c,t}$ and $W^{c,t}$ contain active relationships and realised
trade volumes, $\mathcal{J}_t$ contains the age and destination volume of
replacement relationships still undergoing trade-volume adjustment, and
$\boldsymbol{\rho}^{t}$ records the exogenous regulatory conditions active
in period $t$. Market Potential is recalculated from $W^{c,t}$ and therefore
need not be stored separately. Fixed identities, Groups, distances, and
deforestation intensities are inputs rather than state variables.

```math
\mathcal{J}_t
=
\left\{
\left(i,j,c,a_{ij}^{c,t},W_{ij}^{c,*}\right):
i\rightarrow j\text{ is undergoing trade-volume adjustment at }t
\right\}.
```

### 2.6 Fixed versus changing quantities

  -----------------------------------------------------------------------------
  Element           Initialization /     Fixed or changing?   Update over time
                    initial value                             
  ----------------- -------------------- -------------------- -----------------
  Number of         30                   Fixed                No change
  countries                                                   

  Country identity  Assigned at setup    Fixed                No change

  Group             One of 5 synthetic   Fixed                No change
                    Groups                                     

  Geographic        Loaded at setup      Fixed                No change
  location                                                    

  Bilateral         Derived from         Fixed                No change
  distance          locations                                 

  Deforestation     Commodity-specific   Fixed                No change
  intensity         input                                     

  Regulator         EU/UK/US designated  Fixed                No change
  identity                                                    

  Active trade      5 outgoing partners  Changing             Links may be
  links             per country and                           replaced
                    commodity at                              
                    initialization                            

  Trade volume      Random value between Changing             Changes after
                    2 and 8 on initial                        replacement and
                    links                                     during adjustment

  Relationship      Initial              Changing             New replacement
  status            relationships                             links may enter
                    established                               adjustment

  Relationship age  Initial links are    Changing             Increases
                    not adjusting                             annually for
                                                              surviving
                                                              adjusting links

  Import-market     Calculated from      Changing             Recalculated
  potential         model state                               during simulation

  Regulatory        Zero in Baseline     Scenario-dependent   Changes when a
  exposure                                                    regulator becomes
                                                              active

  Policy penalty    Benchmark parameter  Fixed within a run   Does not change
  (p)                                                         within a run

  Softmax           Benchmark parameter  Fixed within a run   Does not change
  sensitivity                                                 within a run
  ($\beta$)                                                   

  Local/global      Benchmark parameters Fixed within a run   Do not change
  switching costs                                             within a run

  Adjustment horizon 5 years in benchmark Fixed within a run  Does not change
                                                              within a run
  -----------------------------------------------------------------------------

------------------------------------------------------------------------

## 3. Process overview and scheduling

### 3.1 Initialization and first network

Initialization creates the starting network. Initialization
itself is conceptually prior to the first behavioural simulation period.

The initialization procedure:

1.  creates 30 country agents;
2.  assigns fixed country attributes;
3.  creates the four commodity layers;
4.  assigns each exporter five outgoing partners per commodity using
    Group membership and geographic distance;
5.  assigns initial trade volumes;
6.  treats all initial relationships as established and not adjusting;
7.  ensures minimum incoming exposure of the designated regulators; and
8.  stores the resulting state as the initial network.

### 3.2 Annual simulation sequence

Starting from $N(t)$, each annual simulation period follows this
sequence:

1.  **Network at $t$ and Market Potential.** Begin from the current network
    and calculate Market Potential from current trade volumes.
2.  **Partner evaluation.** Evaluate every current relationship against its
    feasible alternatives. Active regulation enters as an additional
    exogenous condition.
3.  **Stay or switch.** Retain the current relationship or decide to switch.
4.  **Adjustment mode and partner selection.** If switching, select the local
    or global candidate pool and choose a new importer using the Softmax rule.
5.  **Relationship replacement.** Collect all decisions and apply one-for-one
    replacements synchronously.
6.  **Initial volume and destination volume.** Assign the displaced volume to
    the new link and calculate its Market-Potential-based destination volume.
7.  **Trade-volume adjustment.** Advance surviving replacement relationships
    along their adjustment paths.
8.  **Outcomes and network at $t+1$.** Calculate outcomes and store the
    updated network.

Thus:

**Network at $t$ → Partner evaluation → stay/switch → partner selection
→ relationship replacement → trade-volume adjustment → outcomes and
network at $t+1$**

### 3.3 Agent activation

The model does **not** randomly select two countries each period and
then determine whether they trade.

Instead, the simulation starts from an existing directed trade network.
Existing exporter--importer relationships are evaluated against
available replacement partners. Network change therefore occurs through
Partner evaluation and the replacement of existing relationships.

### 3.4 Synchronous updating

Replacement decisions are **synchronous**.

All stay/switch and partner-selection decisions are based on the current
network $N(t)$. The network is not modified immediately after each
individual exporter decision. Once decisions have been collected,
replacements are applied to produce $N(t+1)$.

This prevents the arbitrary order in which agents are processed within a
period from directly determining the decisions of later agents in that
same period.

### 3.5 Baseline dynamics

In the Baseline scenario, no regulatory penalty is active.

The network can nevertheless evolve because exporters continue to
compare existing relationships with alternatives. Baseline network
change therefore arises solely from endogenous exporter adaptation.

Regulation is not required for adaptation to occur.

------------------------------------------------------------------------

## 4. Design concepts

### 4.1 Basic principles

The model combines ideas from adaptive trade networks,
relationship-specific trade frictions, spatial and Group structure, and
importer-side environmental regulation.

Its central behavioural premise is that exporters can redirect trade
relationships when alternative destinations become more attractive.
Existing network structure matters because current relationships,
available alternatives, and previous replacement decisions shape future
opportunities.

### 4.2 Emergence

The following system-level outcomes emerge from repeated exporter-level
decisions:

-   network topology;
-   patterns of partner switching;
-   local versus global adjustment;
-   trade-volume trajectories;
-   aggregate network fitness; and
-   aggregate embodied deforestation-risk exposure.

No aggregate network trajectory is imposed directly.

### 4.3 Adaptation

Exporters adapt by comparing the value of existing relationships with
the value of available alternatives.

If retaining the current relationship is at least as attractive as
switching, the relationship is retained. If the alternative opportunity
value is higher, the exporter switches and selects a replacement
importer.

Adaptation occurs both with and without regulation. Regulation modifies
the incentives faced by exporters; it does not create the adaptation
mechanism itself.

### 4.4 Objectives

Exporter behaviour is represented through relationship scores rather
than through a full profit-maximization problem.

Relationship attractiveness reflects:

-   trade-group membership;
-   geographic distance;
-   current trade importance or expected market potential;
-   switching frictions; and
-   regulatory exposure when regulation is active.

The model therefore represents bounded, stylized partner choice rather
than a structural model of firm or national welfare maximization.

### 4.5 Learning

Agents do not learn behavioural parameters or estimate new decision
rules from past experience.

There is therefore **no explicit learning mechanism** in the benchmark
model.

### 4.6 Prediction

Agents do not forecast the future regulatory path or solve a
forward-looking dynamic optimization problem.

Potential partners are evaluated using information available in the
current period.

### 4.7 Sensing

Exporters use information represented in the model about:

-   their current relationships;
-   available candidate importers;
-   Group membership;
-   bilateral distance;
-   market potential;
-   relationship characteristics; and
-   current regulatory exposure.

Agents do not possess information outside the variables explicitly
represented in the model.

### 4.8 Interaction

Countries interact through directed trade relationships.

Exporter decisions affect other countries by creating or dissolving incoming
trade links and changing trade volumes. These changes alter the network
configuration and Market Potential inherited by subsequent periods. Market
Potential is an endogenous global variable generated by the current trade
distribution and fed back into subsequent Partner evaluation and destination
volumes. Regulation is instead an exogenous global condition determined by
the policy scenario.

This network feedback is central to the policy-timing mechanism: an
earlier intervention can change the network on which a later
intervention operates.

### 4.9 Stochasticity

Stochasticity enters through:

-   stochastic initial partner selection conditional on Group membership and
    geographic distance;
-   random initial trade volumes; and
-   probabilistic partner selection through the Softmax rule in the
    benchmark model.

Simulation results should therefore be evaluated across multiple random
seeds/initial networks rather than from a single realization. The complete
scenario experiment is repeated across 100 independently initialised networks,
and scenario outcomes are summarised across these replications.

### 4.10 Collectives

The five synthetic trade Groups represent persistent structural affinity and
lower within-Group trade frictions.

Groups are assigned during initialization independently of geography and
remain fixed rather than being detected endogenously from the simulated
network.

### 4.11 Observation

Key recorded model outcomes include:

-   number of switches;
-   local and global switches;
-   network fitness;
-   total trade volume; and
-   aggregate embodied deforestation-risk exposure.

Results are compared across policy scenarios and across repeated network
realizations.

------------------------------------------------------------------------

## 5. Initialization

Initialization produces the initial network.

### Step 1: Create agents

-   Create 30 country agents.
-   All countries can act as exporters and importers.
-   Exclude self-trade.

### Step 2: Assign fixed agent attributes

-   Assign each country to one of five synthetic Groups.
-   Assign geographic location/distance information.
-   Assign commodity-specific deforestation intensity.
-   Identify the EU country nodes as a regulatory group and the UK and US as
    individual regulator nodes.

These characteristics remain fixed during the simulation.

### Step 3: Create commodity networks

Create four commodity layers:

-   palm oil;
-   soy;
-   timber; and
-   paper.

All countries are present in every layer.

### Step 4: Create initial trade links

-   Each country receives exactly five outgoing partners in each
    commodity layer.
-   Initial partners are selected without replacement using the same basic
    structural logic as later Partner evaluation: same-Group membership
    increases attractiveness and greater geographic distance reduces it.
-   Market Potential is not used because it can only be calculated after the
    initial weighted network has been formed.
-   Links are directed from exporter to importer.

### Step 5: Assign initial link attributes

-   Each initial link receives a random trade volume between 2 and 8.
-   All initial relationships are treated as established.
-   Initial relationships are therefore not undergoing trade-volume
    adjustment.

### Step 6: Ensure regulator exposure

-   The EU regulatory group, UK node, and US node each receive at least eight
    incoming links in every commodity layer.
-   Existing links are minimally reassigned where necessary using the same
    Group-and-distance logic as the initial partner assignment.
-   Reassignment is one-for-one and preserves both exporter out-degree and
    the initial trade volume of the reassigned relationship.

This exposure condition ensures that a regulatory shock has
relationships on which it can operate.

### Step 7: Store the initial state

The model stores the adjacency and trade-volume matrices, the empty set of
adjusting relationships, and the initial regulatory conditions. Fixed
attributes remain separate from the time-varying state.

The resulting state is $N(1)$.

------------------------------------------------------------------------

## 6. Input data

The model combines synthetic structural features with
empirical/semi-empirical environmental and geographic inputs.

### 6.1 Country information

Country identities and geographic information are loaded from the model
data files.

Geographic information is used to construct bilateral distance.
Bilateral distances are min--max normalised to $[0,1]$ before entering
Partner evaluation.

### 6.2 Groups

Five trade Groups are **synthetic and fixed**.

They represent persistent trade frictions or affinity between groups of
countries and are not intended to reproduce a specific observed
Group partition.

### 6.3 Regulator identities

The EU country nodes are treated collectively as a regulatory group, while
the UK and US are individual regulating importer nodes in the policy
scenarios.

### 6.4 Deforestation intensity

Each country--commodity pair receives a deforestation-intensity measure.

The current calibration uses:

-   Trase supply-chain risk information for palm oil and soy; and
-   FAOSTAT forestry production/forest information for timber and paper.

Raw measures from different sources are normalised within commodity
layers to a common $[0,1]$ scale so that they can enter the stylised
model on a comparable scale.

### 6.5 Model input files

Current model inputs include:

-   `countries.csv`
-   `regulators.csv`
-   `distance_matrix.csv`
-   `deforestation_intensity_v2.csv`
-   `deforestation_intensity_metadata_v2.csv`

------------------------------------------------------------------------

## 7. Submodels

### 7.1 Market potential

For importer $k$ in commodity $c$, total received trade and normalised Market
Potential are

```math
M_k^{c,t}=\sum_i W_{ik}^{c,t},
\qquad
\widehat{w}_k^{c,t}
=
\frac{M_k^{c,t}}{\max_m M_m^{c,t}}.
```

Market Potential is an endogenous global variable calculated from the current
commodity-specific network. It enters potential-partner evaluation and, after
replacement, determines the destination volume of the new relationship.
Exporter decisions change the trade distribution and therefore update Market
Potential in the following period.

### 7.2 Partner score

Current and potential relationships use the same score structure. For a
current relationship,

Same-Group membership is defined by

```math
\phi_{ij}
=
\mathbf{1}\!\left[\kappa(i)=\kappa(j)\right].
```

```math
w_{ij}^{c,t}
=
\frac{W_{ij}^{c,t}}
{\sum_{m:A_{im}^{c,t}=1}W_{im}^{c,t}},
\qquad
S_{ij}^{c,t}
=
\phi_{ij}-d_{ij}+w_{ij}^{c,t}-p\rho_j^t.
```

For each feasible alternative $k\in\mathcal{K}_i^{c,t}$,

```math
\widehat{S}_{ik}^{c,t}
=
\phi_{ik}-d_{ik}+\widehat{w}_k^{c,t}-p\rho_k^t.
```

Thus, current relationships use realised trade importance, whereas potential
relationships use expected Market Potential. Regulation affects both through
the importer-specific penalty when active.

The regulatory indicator satisfies $\rho_j^t\in\{0,1\}$, and the same
benchmark penalty $p=0.50$ applies to every regulated importer. Holding this
penalty constant isolates policy timing from differences in regulatory
stringency.

The Group, distance and trade components enter with equal weight
after normalization.

No additional component-specific weighting parameters are used in the
benchmark specification.

A feasible alternative importer is neither the exporter itself nor an existing
partner of that exporter in the relevant commodity layer. It must have positive
Market Potential and must not already be reserved for another replacement by
the same exporter during the current period. If no feasible replacement exists,
the current relationship is retained.

### 7.3 Stay/switch decision

For an existing relationship, the exporter compares the current
relationship score with the opportunity value of alternatives.

The local and global opportunity values are

```math
V_{i,L}^{c,t}
=
\frac{1}{\beta}
\log\left(
\sum_{k\in\mathcal{L}_i^{c,t}}
\exp\left(\beta\widehat{S}_{ik}^{c,t}\right)
\right)-e_L,
```

```math
V_{i,G}^{c,t}
=
\frac{1}{\beta}
\log\left(
\sum_{k\in\mathcal{G}_i^{c,t}}
\exp\left(\beta\widehat{S}_{ik}^{c,t}\right)
\right)-e_G,
\qquad
V_i^{c,t}=\max\left\{V_{i,L}^{c,t},V_{i,G}^{c,t}\right\}.
```

If either candidate set is empty, its opportunity value is unavailable and the
available set determines the comparison. If both sets are empty, the current
relationship is retained.

-   **Stay** when the current relationship is at least as attractive as
    the alternative opportunity value.
-   **Switch** when the alternative opportunity value is higher.

Ties are resolved in favour of retaining the existing relationship.

Formally, the exporter stays if $S_{ij}^{c,t}\geq V_i^{c,t}$ and switches if
$S_{ij}^{c,t}<V_i^{c,t}$.

No additional persistence threshold is imposed.

### 7.4 Local versus global adjustment

Potential replacement partners are separated into:

-   **local candidates:** countries in the exporter's Group; and
-   **global candidates:** countries outside the exporter's Group.

The model compares the opportunity values of the local and global
candidate sets.

The higher-valued adjustment mode determines the candidate pool used for
partner selection.

```math
\mathcal{C}_i^{c,t}
=
\begin{cases}
\mathcal{L}_i^{c,t}, & V_{i,L}^{c,t}\geq V_{i,G}^{c,t},\\
\mathcal{G}_i^{c,t}, & V_{i,G}^{c,t}>V_{i,L}^{c,t}.
\end{cases}
```

Global adjustment carries a higher switching cost than local adjustment.
The benchmark values are $e_L=0.10$ and $e_G=0.20$.

### 7.5 Partner selection

Within the selected candidate pool, the benchmark model uses a Softmax
choice rule.

Higher-scoring alternatives have a higher probability of being selected,
but the highest-scoring alternative is not chosen with certainty.

The parameter $\beta$ controls choice sensitivity. Its benchmark value is
$\beta=4$.

```math
P_{ik}^{c,t}
=
\frac{\exp\left(\beta\widehat{S}_{ik}^{c,t}\right)}
{\sum_{m\in\mathcal{C}_i^{c,t}}
\exp\left(\beta\widehat{S}_{im}^{c,t}\right)}.
```

### 7.6 Replacement

Switching is implemented as **one-for-one relationship replacement**.

If exporter $i$ replaces importer $j$ with importer $k$:

-   the old link $i\rightarrow j$ is dissolved;
-   the new link $i\rightarrow k$ is created; and
-   the number of outgoing links is preserved.

All replacements decided during a period are applied synchronously.

```math
A_{ij}^{c,t+1}=0,
\qquad
A_{ik}^{c,t+1}=1.
```

### 7.7 Initial volume of replacement relationships

A new relationship initially preserves the realised volume of the relationship
it replaces:

```math
W_{ik}^{c,0}=W_{ij}^{c,t}.
```

Its destination volume depends on the difference between the Market Potential
of the new and replaced importers:

```math
W_{ik}^{c,*}
=
W_{ij}^{c,t}
\left[
1+\left(\widehat{w}_k^{c,t}-\widehat{w}_j^{c,t}\right)
\right].
```

The destination volume is higher, unchanged, or lower when the new importer's
Market Potential is respectively higher than, equal to, or lower than that of
the replaced importer.

Because realised trade volumes are non-negative and
$\widehat{w}_k^{c,t},\widehat{w}_j^{c,t}\in[0,1]$, the multiplicative factor
$1+(\widehat{w}_k^{c,t}-\widehat{w}_j^{c,t})$ lies in $[0,2]$. The destination
volume is therefore non-negative.

### 7.8 Trade-volume adjustment

New replacement relationships enter the new network at **relationship
age zero**.

Relationship age is distinct from simulation time: the simulation can start
at $t=1$, while a relationship created during any $t\rightarrow t+1$
transition starts with age $a=0$.

If a replacement relationship survives, its trade volume adjusts linearly
from its initial volume towards its destination volume:

```math
W_{ik}^{c}(a)
=
W_{ik}^{c,0}
+
\min\left(\frac{a}{H},1\right)
\left(W_{ik}^{c,*}-W_{ik}^{c,0}\right).
```

The benchmark adjustment horizon is $H=5$ years.

A link created in the current transition does not immediately receive an
age-one adjustment increment. If it survives to the next annual
transition, its relationship age increases from 0 to 1. It reaches
$W_{ik}^{c,*}$ after $H$ surviving years.

### 7.9 Regulatory exposure

When a regulator is active under a scenario, relationships with that
importer receive a regulatory penalty in exporter evaluation.

The policy therefore changes relative destination attractiveness rather
than directly forcing exporters to dissolve relationships.

Regulation is an exogenous global condition: scenario-specific activation
periods determine $\rho_j^t$, and exporter decisions cannot change them. This
distinguishes regulation from endogenous Market Potential.

### 7.10 Policy scenarios

The benchmark experiment contains five scenarios:

-   **Baseline:** no regulation.
-   **Early mover:** EU regulation begins at $t=6$; the UK and US remain
    unregulated.
-   **Sequential:** the EU regulates at $t=6$, the UK at $t=10$, and the US at
    $t=14$.
-   **Coordinated:** the EU, UK and US regulate simultaneously at $t=6$.
-   **Delayed coordination:** the EU regulates at $t=6$ and the UK and US at
    $t=12$.

The policy-timing experiment changes the regulatory schedule while
keeping the behavioural model and other benchmark parameters fixed.

### 7.11 Environmental outcome

Commodity-specific embodied deforestation-risk exposure is calculated
from trade volume and the exporter's commodity-specific deforestation
intensity.

Aggregate environmental risk is obtained by summing exposure across
active relationships and commodity layers.

```math
R_t
=
\sum_{c\in C}\sum_{i=1}^{N}\sum_{j=1}^{N}
W_{ij}^{c,t}\delta_{ic}.
```

The resulting quantity should be interpreted as a **relative embodied
deforestation-risk exposure measure**, not as a forecast of physical
hectares deforested.

### 7.12 Network fitness

The model also records a network/exporter fitness measure representing
the attractiveness/quality of the realized network configuration.

```math
F_i^{c,t}
=
\sum_{j:A_{ij}^{c,t}=1}w_{ij}^{c,t}S_{ij}^{c,t},
\qquad
F_t
=
\sum_{c\in C}\sum_{i=1}^{N}F_i^{c,t}.
```


------------------------------------------------------------------------

## Appendix A. Mechanism decomposition used for model diagnosis

The benchmark model was additionally decomposed into sequential
mechanisms to clarify the role of each component.

  -----------------------------------------------------------------------
  Order                   Mechanism               Role
  ----------------------- ----------------------- -----------------------
  M0                      Organic network         Minimal dynamic
                          adaptation              network: exporters can
                                                  retain or replace
                                                  relationships without
                                                  regulation, switching
                                                  costs, trade-volume
                                                  adjustment, or
                                                  probabilistic partner
                                                  choice.

  M1                      Probabilistic partner   Adds Softmax partner
                          choice                  selection.

  M2                      Switching frictions     Adds local and global
                                                  switching costs.

  M3                      Trade-volume            Adds gradual adjustment
                          adjustment              of trade volume after
                                                  replacement.

  M4                      Regulation              Adds the regulatory
                                                  penalty for
                                                  policy-exposed
                                                  importers.

  M5                      Policy timing           Holds the regulatory
                                                  mechanism fixed and
                                                  varies the timing of
                                                  EU, UK and US
                                                  implementation.
  -----------------------------------------------------------------------

This decomposition is a diagnostic experiment and should not be confused
with the annual scheduling of the benchmark model.


## Reference

Grimm, V., Railsback, S. F., Vincenot, C. E., Berger, U., Gallagher, C.,
DeAngelis, D. L., Edmonds, B., Ge, J., Giske, J., Groeneveld, J.,
Johnston, A. S. A., Milles, A., Nabe-Nielsen, J., Polhill, J. G.,
Radchuk, V., Rohwäder, M.-S., Stillman, R. A., Thiele, J., & Ayllón, D.
(2020). The ODD protocol for describing agent-based and other simulation
models: A second update to improve clarity, replication, and structural
realism. *Journal of Artificial Societies and Social Simulation, 23*(2),
7. https://doi.org/10.18564/jasss.4259
