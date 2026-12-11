/-!
# A building and the rules it must meet

A pilot: can a building project be checked against Norwegian building rules in Lean? A building here is plain numbers
(lengths in mm, areas in whole m², angles in whole degrees), and every rule is a `Prop` that Lean can decide by
computing. The rules come from three sources, each quoted word for word in the docstring:

* TEK17, byggteknisk forskrift (`forskrift/2017-06-19-840`), https://lovdata.no/forskrift/2017-06-19-840
* plan- og bygningsloven (`lov/2008-06-27-71`) § 29-4, https://lovdata.no/lov/2008-06-27-71/§29-4
* Reguleringsplan for Sandnes sentrum, Sandnes kommune, PlanID 79112 (kommune 1108, originally 1102), vedtatt
  07.07.1982, last changed 18.11.2021, A 3 Boliger §§ 16–18:
  https://prod01.elementscloud.no/publikum/Documents/ShowDocument/110e4f13-902c-4fdf-bd49-854934933dda/611067/1063029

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

/-- The land use the plan map (plankart) of PlanID 79112 gives the plot's block (kvartal), § 2: A 1
sentrumsbebyggelse, A 2 offentlige bygg, A 3 boliger, or anything else. The plan map decides it; it is an input here. -/
inductive LandUse where
  | centre | publicBuildings | housing | other
  deriving DecidableEq, Repr

/-- What the building is used for. -/
inductive BuildingUse where
  | dwelling | office | other
  deriving DecidableEq, Repr

/-- Roof shape. -/
inductive Roof where
  | gable | hipped | flat | mono
  deriving DecidableEq, Repr

/-- A plot (tomt): its block label, the land use the plan gives it, and its net area (nettoareal) in whole m². -/
structure Plot where
  block : String
  landUse : LandUse
  netArea : Nat -- m²
  deriving Repr

/-- A building project on one plot. Heights are measured from the finished terrain's average level (TEK17 § 6-2).
`footprint` is the house's bebygd areal (BYA, TEK17 § 5-2, NS 3940) without the garage, `garage` the garage's. -/
structure Building where
  name : String
  plot : Plot
  use : BuildingUse
  detached : Bool -- frittliggende
  storeys : Nat -- etasjeantall, TEK17 § 6-1
  eaves : Nat -- mm, highest gesimshøyde
  roof : Roof
  pitch : Nat -- degrees
  footprint : Nat -- m² BYA
  garage : Nat -- m² BYA
  rooms : List Room
  stairs : List Stair
  balconies : List Balcony
  facades : List Facade
  deriving Repr

/-! ## The rules

Each rule is an `abbrev`, so Lean sees through it to the comparisons of numbers inside, finds a `Decidable` instance
for them, and `decide` can compute whether a building meets the rule. `∀ x ∈ list, ...` is decidable because a list
is finite. -/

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
straight stairs, so a stair that is not straight has none here. The
second ledd (hovedtrapper serving more than one dwelling) and the third (universell utforming) are not modelled. -/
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

This is the default rule only. Kommunen may approve less: pbl § 29-4 tredje ledd (the neighbour's written consent; a
detached garage or other small building), and PlanID 79112 § 19 (bygningsrådet, down to 2,5 m). Lean models no
discretion. -/
abbrev boundaryDistance (b : Building) : Prop :=
  ∀ f ∈ b.facades, f.distance ≥ requiredDistance f

/-- PlanID 79112 § 16 (A 3 Boliger, Innhold):

> Kvartalene 1a, 1b ,1c ,1d , 1e , 1f , 2a , 2b , 2c , 6a , 6c , 6d , 6e , 6f , 6g , 6h , 6i , 7a , del av 7c ,
> 11a , del av 11c , 17a , del av 17b , 17c , 17d , 17e , 19a , 19b , 19c ,og 19d skal nyttes til boliger.

Which block, and which part of 7c, 11c and 17b, is read from the plan map into `Plot.landUse`. The exception for
offices and crafts along Oalsgaten (bygningsrådets skjønn) is not modelled. -/
abbrev landUse (b : Building) : Prop :=
  b.plot.landUse = .housing ∧ b.use = .dwelling

/-- PlanID 79112 § 17 b (A 3 Boliger, Utforming):

> Når ikke annet fremgår av planen eller reguleringsbestemmelsene, skal bebyggelsen være frittliggende i maks. 2
> etasjer, med maksimal høyde fra ferdig terreng til gesims 7 m.

Etasjer are counted as TEK17 § 6-1 says, gesimshøyde measured as TEK17 § 6-2 says. The A 3 section sets no
mønehøyde. -/
abbrev heightAndStoreys (b : Building) : Prop :=
  b.detached = true ∧ b.storeys ≤ 2 ∧ b.eaves ≤ 7000

/-- PlanID 79112 § 17 d (A 3 Boliger, Utforming):

> Nybygg utformes med saltak eller valmtak med takvinkel 15-45°.

The house only; § 17 d lets garages and sheds have other roofs. -/
abbrev roof (b : Building) : Prop :=
  (b.roof = .gable ∨ b.roof = .hipped) ∧ 15 ≤ b.pitch ∧ b.pitch ≤ 45

/-- PlanID 79112 § 18 (A 3 Boliger, Utnyttelse):

> Bebyggelsens grunnflate skal ikke overskride 35 % av tomtens nettoareal.
> Garasje kommer i tillegg, men må ikke overskride 40 m² grunnflate.

The 1982 plan says "grunnflate". It is read here as bebygd areal (TEK17 § 5-2), so the first sentence is a limit on
prosent bebygd areal (TEK17 § 5-3: "forholdet mellom bebygd areal etter § 5-2 og tomtearealet"). That reading is an
interpretation. The ratio is compared exactly (`100 × BYA ≤ 35 × area`), without the rounding to whole numbers that
§ 5-3 uses for writing %-BYA. -/
abbrev coverage (b : Building) : Prop :=
  100 * b.footprint ≤ 35 * b.plot.netArea ∧ b.garage ≤ 40

/-- All eight rules. -/
abbrev meetsAll (b : Building) : Prop :=
  roomHeight b ∧ stair b ∧ railing b ∧ boundaryDistance b ∧
  landUse b ∧ heightAndStoreys b ∧ roof b ∧ coverage b

/-- Each rule by its source, and whether the building meets it. -/
def report (b : Building) : List (String × Bool) :=
  [("TEK17 § 12-7 (2) romhøyde", decide (roomHeight b)),
   ("TEK17 § 12-14 (1) d, h, i trapp", decide (stair b)),
   ("TEK17 § 12-15 (2)–(4) rekkverk", decide (railing b)),
   ("pbl § 29-4 (2), TEK17 §§ 6-2, 6-3 avstand til nabogrense", decide (boundaryDistance b)),
   ("PlanID 79112 § 16 arealformål boliger", decide (landUse b)),
   ("PlanID 79112 § 17 b etasjer og gesimshøyde", decide (heightAndStoreys b)),
   ("PlanID 79112 § 17 d takform og takvinkel", decide (roof b)),
   ("PlanID 79112 § 18 utnyttelse (%-BYA), garasje", decide (coverage b))]

/-! ## A theorem about every building

`decide` checks one building. Lean can also prove a rule's consequence for all buildings at once: a facade with no
projection beyond 1,0 m and an average gesimshøyde up to 8 m must keep exactly 4 m. `omega` proves arithmetic facts
about `Nat` for every value of the variables. -/

theorem requiredDistance_low (f : Facade) (h₁ : f.eaves ≤ 8000) (h₂ : f.projection ≤ 1000) :
    requiredDistance f = 4000 := by
  unfold requiredDistance
  omega

end Bygg
