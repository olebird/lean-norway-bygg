/-!
# A building, a local plan, and the rules a building must meet

A building is plain numbers: lengths in mm, areas in whole m², angles in whole degrees. A local plan is the set of limits
it sets. Every rule is a `Prop` that Lean decides by computing.

This file is written by hand and is the same for every kommune:

* the national rules, from TEK17 (byggteknisk forskrift, `forskrift/2017-06-19-840`,
  https://lovdata.no/forskrift/2017-06-19-840) and plan- og bygningsloven (`lov/2008-06-27-71`) § 29-4
  (https://lovdata.no/lov/2008-06-27-71/§29-4), each quoted word for word;
* the plan rules as templates: "the building keeps within the plan's eaves height", whatever that height is.

The numbers for a particular plan and a particular building are not here. They are written in `input/plans/*.toml` and
`input/buildings/*.toml` and turned into Lean (`Bygg/Generated/`) by `tools/gen_lean.py`.

The reading of each rule into Lean is AI-made (AI-checked, not checked by a person). Lean checks that a building's
numbers meet the rules as written here; it does not check that these rules say what the law says.
-/

namespace Bygg

/-! ## The building -/

/-- What a room is for (TEK17 § 12-7 andre ledd): a room for "varig opphold" (living room, bedroom, kitchen) or not
(bathroom, storeroom, hall). -/
inductive RoomUse where
  | permanent | other
  deriving DecidableEq, Repr

/-- A room in a dwelling (boenhet). `height` is the room height over the room's main part; TEK17 § 12-7 andre ledd
bokstav d lets parts of a room be lower. -/
structure Room where
  name : String
  use : RoomUse
  height : Nat -- mm
  deriving Repr

/-- A stair. `internal`: inside one dwelling ("internt i en boenhet"). `straight`: "med rette løp". `tread` is the
inntrinn in the walking line ("i ganglinjen"); `headroom` is the fri høyde; `railing` the height of the rekkverk over
the tread. -/
structure Stair where
  name : String
  internal : Bool
  straight : Bool
  width : Nat -- mm
  headroom : Nat -- mm
  tread : Nat -- mm
  railing : Nat -- mm
  deriving Repr

/-- A balcony or terrace: the drop to the ground or the level below ("nivåforskjell") and the height of its rekkverk. -/
structure Balcony where
  name : String
  drop : Nat -- mm
  railing : Nat -- mm
  deriving Repr

/-- One facade facing a neighbour boundary (nabogrense), measured as TEK17 kapittel 6 says:
* `distance`: the shortest horizontal distance from the facade (fasadeliv) to the boundary (§ 6-3);
* `projection`: how far the furthest part sticking out of the facade (balcony, bay) reaches beyond it (§ 6-3);
* `eaves`: the average gesimshøyde of this facade (§ 6-2 tredje ledd). -/
structure Facade where
  boundary : String
  distance : Nat -- mm
  projection : Nat -- mm
  eaves : Nat -- mm
  deriving Repr

/-- What the building is used for. -/
inductive BuildingUse where
  | dwelling | office | other
  deriving DecidableEq, Repr

/-- Roof shape: saltak, valmtak, flatt tak, pulttak. -/
inductive Roof where
  | gable | hipped | flat | mono
  deriving DecidableEq, Repr

/-- A plot (tomt): its label (block, gnr/bnr) and its net area (nettoareal) in whole m². -/
structure Plot where
  label : String
  netArea : Nat -- m²
  deriving Repr

/-- A building project on one plot. Heights are measured from the finished terrain's average level (TEK17 § 6-2):
`eaves` is the highest gesimshøyde, `ridge` the mønehøyde. `footprint` is the house's bebygd areal (BYA, TEK17 § 5-2,
NS 3940) without the garage, `garage` the garage's. -/
structure Building where
  name : String
  plot : Plot
  use : BuildingUse
  detached : Bool -- frittliggende
  storeys : Nat -- etasjeantall, TEK17 § 6-1
  eaves : Nat -- mm
  ridge : Nat -- mm
  roof : Roof
  pitch : Nat -- degrees
  footprint : Nat -- m² BYA
  garage : Nat -- m² BYA
  rooms : List Room
  stairs : List Stair
  balconies : List Balcony
  facades : List Facade
  deriving Repr

/-! ## The local plan

A plan, or one area of it, is the limits it sets. `none` means the plan sets no such limit, so nothing is checked.
The words each limit comes from are in the generated plan's docstring. -/

/-- The limits a local plan (kommuneplan or reguleringsplan, or one area of it) sets for a building:
* `uses`: what the area may be used for (its arealformål);
* `detachedOnly`: buildings must be frittliggende;
* `maxStoreys`, `maxEaves`, `maxRidge`: etasjer, gesimshøyde and mønehøyde (mm);
* `roofs`, `pitch`: the roof shapes allowed and the roof angle, from and to (degrees);
* `maxCoverage`: prosent bebygd areal (%-BYA, TEK17 § 5-3); `garageInCoverage`: whether the garage counts in it;
* `maxGarage`: the garage's largest BYA (m²). -/
structure Plan where
  id : String
  uses : List BuildingUse
  detachedOnly : Bool
  maxStoreys : Option Nat
  maxEaves : Option Nat
  maxRidge : Option Nat
  roofs : Option (List Roof)
  pitch : Option (Nat × Nat)
  maxCoverage : Option Nat
  garageInCoverage : Bool
  maxGarage : Option Nat
  deriving Repr

/-! ## The rules

Each rule is an `abbrev`, so Lean sees through it to the comparisons of numbers inside, finds a `Decidable` instance
for them, and `decide` can compute whether a building meets the rule. `∀ x ∈ list, ...` is decidable because a list
is finite, and `∀ m ∈ limit, ...` because a limit (`Option`) is either one number or none. -/

/-- TEK17 § 12-7 andre ledd bokstav a and b:

> For romhøyde i boenheter gjelder følgende:
> a) Rom for varig opphold skal ha høyde minimum 2,4 m.
> b) Rom som ikke er for varig opphold skal ha høyde minimum 2,2 m.

Bokstav c (small detached houses up to 30 m² BRA, fritidsbolig: 2,2 m) and the third ledd (bruksendring) are not
modelled. -/
abbrev roomHeight (b : Building) : Prop :=
  ∀ r ∈ b.rooms, r.height ≥ (match r.use with | .permanent => 2400 | .other => 2200)

/-- TEK17 § 12-14 første ledd bokstav d, h and i:

> d) Inntrinn i ganglinjen skal være minimum 0,25 m. […]
> h) Trapper med rette løp skal ha bredde på trappeløpet på minimum 0,90 m og fri høyde minimum 2,1 m. Trapper med
> rette løp internt i en boenhet skal ha bredde på trappeløpet på minimum 0,80 m og fri høyde på minimum 2,0 m.
> i) Trapper som ikke har rette løp, skal ha bredde på trappeløpet som er minimum 0,10 m bredere enn kravet i bokstav h.

Interpretation: for a stair inside one dwelling that is not straight, "kravet i bokstav h" is read as the internal
width, 0,80 m + 0,10 m; the other reading is 0,90 m + 0,10 m. As written, bokstav h sets a fri høyde only for
straight stairs, so a stair that is not straight has none here. The second ledd (hovedtrapper serving more than one
dwelling) and the third (universell utforming) are not modelled. -/
abbrev stair (b : Building) : Prop :=
  ∀ s ∈ b.stairs,
    s.tread ≥ 250 ∧
    s.width ≥ (if s.internal then 800 else 900) + (if s.straight then 0 else 100) ∧
    (s.straight → s.headroom ≥ (if s.internal then 2000 else 2100))

/-- TEK17 § 12-15 andre, tredje and fjerde ledd:

> (2) Rekkverk i trapper og ramper skal ha høyde minimum 0,9 m over gulv eller trinn. […]
> (3) Balkonger, terrasser, tribuner, passasjer og lignende skal ha rekkverk med høyde
> a) minimum 1,2 m der nivåforskjellen er mer enn 10,0 m
> b) minimum 1,0 m der nivåforskjellen er inntil 10,0 m.
> (4) Nivåforskjeller til terrenget eller underliggende plan som er mindre enn 3,0 m kan sikres på annen forsvarlig
> måte enn med rekkverk.

So a balcony less than 3,0 m up needs no rekkverk of a set height. -/
abbrev railing (b : Building) : Prop :=
  (∀ s ∈ b.stairs, s.railing ≥ 900) ∧
  (∀ p ∈ b.balconies, p.drop ≥ 3000 → p.railing ≥ (if p.drop > 10000 then 1200 else 1000))

/-- The distance a facade must keep from the boundary, in mm: half its average gesimshøyde (rounded up), but not
under 4 m, plus how far a projecting part reaches beyond 1,0 m. `p - 1000` is 0 when `p ≤ 1000`: subtraction on
`Nat` stops at 0, which is just what "mer enn 1,0 m" needs. -/
def requiredDistance (f : Facade) : Nat :=
  max 4000 ((f.eaves + 1) / 2) + (f.projection - 1000)

/-- Plan- og bygningsloven § 29-4 andre ledd, with TEK17 § 6-2 tredje ledd and § 6-3:

> Hvis ikke annet er bestemt i plan etter kapittel 11 eller 12, skal byggverk ha en avstand fra nabogrense som angitt
> i forskrift eller som minst svarer til byggverkets halve høyde og ikke under 4 meter. (pbl § 29-4 (2))

> Høyde som beskrevet i plan- og bygningsloven § 29-4 annet ledd, er gjennomsnittlig gesimshøyde for fasaden mot
> tilliggende nabogrense. (TEK17 § 6-2 (3))

> Avstanden måles som korteste avstand horisontalt mellom byggverkets fasadeliv og nabobyggverkets fasadeliv eller
> nabogrense. Dersom byggverket har utstikkende bygningsdeler økes avstanden tilsvarende det bygningsdelen stikker mer
> enn 1,0 m ut fra fasadelivet. (TEK17 § 6-3)

This is the default rule only. A plan may set another distance ("Hvis ikke annet er bestemt i plan"), and kommunen may
approve less: pbl § 29-4 tredje ledd (the neighbour's written consent; a detached garage or other small building).
Lean models no discretion. -/
abbrev boundaryDistance (b : Building) : Prop :=
  ∀ f ∈ b.facades, f.distance ≥ requiredDistance f

/-- The plan's arealformål allows the building's use. -/
abbrev planUse (p : Plan) (b : Building) : Prop :=
  b.use ∈ p.uses

/-- The building keeps within the plan's form: frittliggende if required, and its etasjer, gesimshøyde and mønehøyde
at most the plan's (TEK17 §§ 6-1 and 6-2 say how they are counted and measured). -/
abbrev planShape (p : Plan) (b : Building) : Prop :=
  (p.detachedOnly → b.detached = true) ∧
  (∀ n ∈ p.maxStoreys, b.storeys ≤ n) ∧
  (∀ h ∈ p.maxEaves, b.eaves ≤ h) ∧
  (∀ h ∈ p.maxRidge, b.ridge ≤ h)

/-- The roof is one of the shapes the plan allows, at an angle within its range. -/
abbrev planRoof (p : Plan) (b : Building) : Prop :=
  (∀ rs ∈ p.roofs, b.roof ∈ rs) ∧
  (∀ r ∈ p.pitch, r.1 ≤ b.pitch ∧ b.pitch ≤ r.2)

/-- Prosent bebygd areal is at most the plan's (TEK17 § 5-3: "forholdet mellom bebygd areal etter § 5-2 og
tomtearealet"), counting the garage if the plan says so, and the garage is at most the plan's size. The ratio is
compared exactly (`100 × BYA ≤ % × area`), without the rounding to whole numbers that § 5-3 uses for writing %-BYA. -/
abbrev planCoverage (p : Plan) (b : Building) : Prop :=
  (∀ pct ∈ p.maxCoverage,
    100 * (b.footprint + (if p.garageInCoverage then b.garage else 0)) ≤ pct * b.plot.netArea) ∧
  (∀ g ∈ p.maxGarage, b.garage ≤ g)

/-- All eight rules. -/
abbrev meetsAll (p : Plan) (b : Building) : Prop :=
  roomHeight b ∧ stair b ∧ railing b ∧ boundaryDistance b ∧
  planUse p b ∧ planShape p b ∧ planRoof p b ∧ planCoverage p b

/-- Each rule by its source, and whether the building meets it. -/
def report (p : Plan) (b : Building) : List (String × Bool) :=
  [("TEK17 § 12-7 (2) romhøyde", decide (roomHeight b)),
   ("TEK17 § 12-14 (1) d, h, i trapp", decide (stair b)),
   ("TEK17 § 12-15 (2)–(4) rekkverk", decide (railing b)),
   ("pbl § 29-4 (2), TEK17 §§ 6-2, 6-3 avstand til nabogrense", decide (boundaryDistance b)),
   (p.id ++ ": arealformål", decide (planUse p b)),
   (p.id ++ ": frittliggende, etasjer, gesims, møne", decide (planShape p b)),
   (p.id ++ ": takform, takvinkel", decide (planRoof p b)),
   (p.id ++ ": %-BYA, garasje", decide (planCoverage p b))]

/-! ## A theorem about every building

`decide` checks one building. Lean can also prove a rule's consequence for all buildings at once: a facade with no
projection beyond 1,0 m and an average gesimshøyde up to 8 m must keep exactly 4 m. `omega` proves arithmetic facts
about `Nat` for every value of the variables. -/

theorem requiredDistance_low (f : Facade) (h₁ : f.eaves ≤ 8000) (h₂ : f.projection ≤ 1000) :
    requiredDistance f = 4000 := by
  unfold requiredDistance
  omega

end Bygg
