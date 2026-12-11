# lean-norway-bygg: checking a building project in Lean

Can Lean check a reguleringsplan or a building project the way
[lean-norway-law](https://github.com/olebird/lean-norway-law) checks references between Norwegian laws? This pilot is
a small working example. It describes a building as plain numbers and states eight measurable rules as Lean
propositions. Lean then proves that one sample house meets all eight and that a second one breaks two named rules.

```
lake build
```

The build takes about a second. It needs Lean 4.35 and nothing else.

- [`Bygg/Regler.lean`](Bygg/Regler.lean) holds the building model and the eight rules. Each rule quotes its source word for word.
- [`Bygg/Eksempler.lean`](Bygg/Eksempler.lean) holds the two sample buildings and the proofs.

**The rules were turned into Lean by AI. The checks below were run by AI. No person has checked any of it.**

## Sources

- **TEK17**: byggteknisk forskrift, `forskrift/2017-06-19-840`, <https://lovdata.no/forskrift/2017-06-19-840>. The
  quotes come from Lovdata's open data, the same text lean-norway-law reads.
- **Plan- og bygningsloven (pbl) § 29-4**: `lov/2008-06-27-71`, <https://lovdata.no/lov/2008-06-27-71/§29-4>.
- **Reguleringsplan for Sandnes sentrum**: Sandnes kommune, **PlanID 79112** (kommune 1108, originally 1102).
  Vedtatt 07.07.1982, last changed 18.11.2021. The pilot uses section A 3 Boliger, §§ 16–18. The reguleringsbestemmelser
  are on Sandnes kommune's planinnsyn:
  <https://prod01.elementscloud.no/publikum/Documents/ShowDocument/110e4f13-902c-4fdf-bd49-854934933dda/611067/1063029>

## The eight rules

| Lean name | Source | What it requires |
|---|---|---|
| `roomHeight` | TEK17 § 12-7 andre ledd a, b | A room for varig opphold is at least 2,4 m high. Other rooms are at least 2,2 m. |
| `stair` | TEK17 § 12-14 første ledd d, h, i | Inntrinn ≥ 0,25 m. The width and fri høyde depend on whether the stair is straight and internal to one dwelling. |
| `railing` | TEK17 § 12-15 andre–fjerde ledd | Stair rekkverk ≥ 0,9 m. Balcony rekkverk ≥ 1,0 m, or ≥ 1,2 m above a 10 m drop. No set height for a drop under 3 m. |
| `boundaryDistance` | pbl § 29-4 andre ledd, TEK17 § 6-2 (3), § 6-3 | Each facade keeps at least half its average gesimshøyde from the nabogrense, never under 4 m. Add any part that sticks out more than 1 m. |
| `landUse` | PlanID 79112 § 16 | The plot lies in an A 3 boliger block, and the building is a dwelling. |
| `heightAndStoreys` | PlanID 79112 § 17 b | Detached, at most 2 etasjer, gesims at most 7 m above the finished terrain. |
| `roof` | PlanID 79112 § 17 d | Saltak or valmtak, takvinkel 15–45°. |
| `coverage` | PlanID 79112 § 18 | Grunnflate at most 35 % of the tomt's nettoareal. The garage comes on top, up to 40 m². |

Lengths are in mm and areas in whole m². Each docstring in `Bygg/Regler.lean` gives the full quote and states what the rule
leaves out.

## Results

`house` is a detached house in block 19a (made up; the block is one § 16 lists whole): 260 m² BYA on 800 m², 2 etasjer, gesims 6,4 m, saltak at 30°. It has a
balcony that sticks out 1,5 m on the west facade, so that facade must keep 4,5 m from the boundary instead of 4 m.
`extended` is the same house with a 300 m² footprint (37,5 %) and one bedroom built at 2,35 m.

The theorems, all proved by `decide`:

```lean
theorem house_meetsAll : meetsAll house := by decide
theorem extended_fails_coverage : ¬ coverage extended := by decide       -- PlanID 79112 § 18
theorem extended_fails_roomHeight : ¬ roomHeight extended := by decide   -- TEK17 § 12-7 (2) a
theorem extended_meets_rest :
    stair extended ∧ railing extended ∧ boundaryDistance extended ∧
    landUse extended ∧ heightAndStoreys extended ∧ roof extended := by decide
```

The output of `lake build`, pasted unchanged:

```
✔ [2/4] Built Bygg.Regler (3.1s)
ℹ [3/4] Built Bygg.Eksempler (247ms)
info: Bygg/Eksempler.lean:73:0: [("TEK17 § 12-7 (2) romhøyde", true),
 ("TEK17 § 12-14 (1) d, h, i trapp", true),
 ("TEK17 § 12-15 (2)–(4) rekkverk", true),
 ("pbl § 29-4 (2), TEK17 §§ 6-2, 6-3 avstand til nabogrense", true),
 ("PlanID 79112 § 16 arealformål boliger", true),
 ("PlanID 79112 § 17 b etasjer og gesimshøyde", true),
 ("PlanID 79112 § 17 d takform og takvinkel", true),
 ("PlanID 79112 § 18 utnyttelse (%-BYA), garasje", true)]
info: Bygg/Eksempler.lean:74:0: [("TEK17 § 12-7 (2) romhøyde", false),
 ("TEK17 § 12-14 (1) d, h, i trapp", true),
 ("TEK17 § 12-15 (2)–(4) rekkverk", true),
 ("pbl § 29-4 (2), TEK17 §§ 6-2, 6-3 avstand til nabogrense", true),
 ("PlanID 79112 § 16 arealformål boliger", true),
 ("PlanID 79112 § 17 b etasjer og gesimshøyde", true),
 ("PlanID 79112 § 17 d takform og takvinkel", true),
 ("PlanID 79112 § 18 utnyttelse (%-BYA), garasje", false)]
info: Bygg/Eksempler.lean:76:0: 'Bygg.house_meetsAll' does not depend on any axioms
info: Bygg/Eksempler.lean:77:0: 'Bygg.extended_fails_coverage' does not depend on any axioms
info: Bygg/Eksempler.lean:78:0: 'Bygg.extended_fails_roomHeight' does not depend on any axioms
info: Bygg/Eksempler.lean:79:0: 'Bygg.extended_meets_rest' does not depend on any axioms
info: Bygg/Eksempler.lean:80:0: 'Bygg.requiredDistance_low' depends on axioms: [propext, Quot.sound]
Build completed successfully (4 jobs).
```

"Does not depend on any axioms" means each `decide` proof is pure computation that the kernel checked. No `sorry`
(an unproved gap), no `native_decide` (trusting compiled code), no extra assumptions. The last theorem is a general
one, proved with `omega`. It uses `propext` and `Quot.sound`, two standard axioms of Lean's logic.

### Checks run (AI-checked, not checked by a person)

1. `lake build` passes, with the output above.
2. Four wrong claims fail the build with "decide proved that the proposition … is false":
   - `meetsAll extended`
   - a west facade at 4,4 m with its 1,5 m balcony
   - a 9 m eaves facade at 4,4 m (it needs 4,5 m)
   - a 1,0 m rekkverk on a balcony 10,5 m up
3. `Bygg/` contains no `sorry` and no `native_decide`.
4. Every quoted passage in `Bygg/Regler.lean` (18 parts) was compared by script with the source texts: TEK17 and pbl from
   Lovdata's open data, and the plan from the PDF above. All 18 are found word for word.

## What Lean checks, and what it does not

**Lean checks** that a building's numbers meet the rules as they are written in Lean. Two things follow:

- A broken rule cannot slip through. If `house` broke any of the eight rules, `house_meetsAll` would not build.
- A wrong failure claim fails too. Lean will not accept "this house breaks § 18" for a house that does not.

The proof is a computation the kernel repeats, so nobody has to trust the program that produced it.

**Lean does not check** that the Lean rules say what the law says. That step, reading a § into a `Prop`, was done by
AI and has not been checked by a person. The places where it is an interpretation are listed here, and the docstrings
mark them as well:

- **"Grunnflate" is read as BYA.** The 1982 plan writes "grunnflate" (§ 18). The pilot reads it as bebygd areal under
  TEK17 § 5-2, so the 35 % becomes a %-BYA limit (TEK17 § 5-3). The ratio is compared exactly. § 5-3 rounds %-BYA to
  whole numbers when it is written down, and the comparison does not.
- **A 3 sets no mønehøyde.** The A 3 Boliger section sets a gesims height (§ 17 b) and a roof angle (§ 17 d) but no
  mønehøyde. The limit "gesims til møne ≤ 5 m" belongs to the sentrum blocks (A 1), so it is not used here.
- **The plan map decides land use.** § 16 lists the boliger blocks, three of them only in part ("del av 7c, 11c,
  17b"). Which plot is in A 3 comes from the plan map, and it is an input (`Plot.landUse`), not something Lean derives.
- **No discretion or dispensation.** The kommune may approve a building closer to the boundary: with the neighbour's
  consent or for a small detached building (pbl § 29-4 tredje ledd), or down to 2,5 m (PlanID 79112 § 19). Lean
  checks only the default rule. That is why neither sample building fails on distance: a failure there would only
  mean "needs a decision by the kommune".
- **Parts of each § are left out.** The rules cover dwellings only. They leave out TEK17 § 12-14 andre ledd (stairs
  serving more than one dwelling), universell utforming, and § 12-7 bokstav c (small houses). Room height is taken
  over the main part of the room (§ 12-7 bokstav d).
- **The stair width rule has a second reading.** TEK17 § 12-14 bokstav i says a stair that is not straight is 0,10 m
  wider than "kravet i bokstav h". For a stair inside one dwelling, the pilot adds the 0,10 m to the internal
  0,80 m. Read the other way, it would be added to 0,90 m.

## What cannot be covered this way

Much of TEK17 is functional. It states a goal, not a number:

- "Rom og annet oppholdsareal skal ha utforming, romhøyde og størrelse tilpasset sin funksjon." (§ 12-7 første ledd)
- "Trapper skal være lette og sikre å gå i." (§ 12-14 første ledd)
- "Termisk inneklima i rom for varig opphold skal tilrettelegges ut fra hensynet til helse og tilfredsstillende
  komfort ved forutsatt bruk." (§ 13-4 første ledd)

Words like "tilfredsstillende", "sikre", "tilpasset" and "nødvendig" have no truth value that Lean can compute. The
figures that make them concrete sit in DiBK's veiledning to TEK17, as preaksepterte ytelser. The veiledning is
guidance, not law: a builder may meet the requirement another way and document it. Lean could check the veiledning's
figures as a separate layer, labelled as such. Meeting them shows that the preaccepted solution is used, not that
the law is met.

Rules that leave a choice to the kommune can only be modelled as the default, or with the decision given as an
input. Examples are "etter bygningsrådets skjønn" and the dispensations in pbl kapittel 19.

## How real data would feed it

Today the numbers in `Bygg/Eksempler.lean` are typed in. In practice they would come from two sources:

- **The building, from IFC.** A BIM model exported as IFC holds the rooms with their heights, the stairs, the
  railings with their heights, and the building's base quantities (`IfcSpace`, `IfcStair`, `IfcRailing`;
  `FootPrintArea` and `EavesHeight` in `Qto_BuildingBaseQuantities`). An extractor would write one `Building` value
  per project.
- **The plan, from the plan register.** A reguleringsplan in Norway's digital plan format (SOSI, or GML under the same
  product specification) carries each area's arealformål and utnytting (type and number, such as %-BYA 35) as coded
  attributes, along with byggegrenser and heights where the plan sets them. Those codes map directly to inputs such as
  `Plot.landUse` and the 35 in `coverage`. A 1982 plan like 79112 has its numbers only in the text, so they must be
  read once by hand or by AI. A newer plan has many of them as data.
- **Geometry stays outside Lean.** The plot's boundary comes from the matrikkel, the facade lines from the model. The
  shortest distance between them (TEK17 § 6-3) is a geometric computation. The simplest split is that the extractor
  computes the distances and Lean checks the rules on them. The extractor then becomes part of what must be trusted,
  the same way lean-norway-law's parser is trusted for the structure of the laws. Lean could check some geometry
  itself, for example with rational coordinates and polygons, but that is a larger project.

The shape stays the same at any scale. Data goes in as a value of `Building`, and one `decide` per rule gives either
a proof that the rule is met or a proof that it is not.

## The Lean ideas used

- **`structure`**: a record with named fields. `Building` has fields such as `eaves : Nat` and
  `rooms : List Room`. You write a value with `where` (see `house`), and `b.eaves` reads a field.
  `{ house with footprint := 300 }` copies `house` and changes one field. That is how `extended` is made.
- **`inductive`** with plain constructors: a type with a fixed list of values, like an enum. `Roof` is one of
  `gable`, `hipped`, `flat` or `mono`. `deriving DecidableEq` lets Lean compare two of them.
- **`Nat`**: the natural numbers 0, 1, 2, …. Subtraction stops at 0, so `p - 1000` is 0 whenever `p ≤ 1000`. In
  `requiredDistance` this is exactly the "more than 1,0 m" of TEK17 § 6-3.
- **`Prop`, a proposition**: a statement that may be true or false, such as `b.eaves ≤ 7000`. A rule is a function
  from a building to a proposition (`Building → Prop`). `∧` is "and", `∨` is "or", `¬` is "not", `→` is "if … then",
  and `∀ r ∈ b.rooms, …` is "for every room".
- **`Decidable`**: a proposition is decidable if Lean has a procedure that computes whether it is true. Comparisons
  of numbers are decidable. So is "and" or "not" of decidable propositions, and "for every element of a list", since
  a list is finite. Each rule is declared with `abbrev`, which lets Lean see through the name to the comparisons
  inside and find this procedure automatically.
- **`decide`**: a tactic that proves a decidable proposition by running the procedure. If the result is `true`, the
  proposition is proved, and the kernel (Lean's small trusted core) re-runs the computation to confirm. If the result
  is `false`, the build stops with an error. `¬ coverage extended` is proved the same way, because the procedure for
  `¬ P` returns `true` when `P` is false. lean-norway-law uses the same style for references between Norwegian laws: every
  reference that resolves (`Ref.ok`) and every confirmed miss (`Miss.ok`) is proved with `decide +kernel`.
- **A theorem for every building**: `decide` checks one building at a time. `requiredDistance_low` is proved for
  *every* facade at once. It says that if the average gesims is at most 8 m and nothing sticks out more than 1 m, the
  required distance is exactly 4 m. The tactic `omega` proves arithmetic facts about whole numbers for all values.
  Statements like this can show that a rule is consistent or that two rules agree, without any sample building.
- **`#eval` and `#print axioms`**: `#eval report house` runs a function during the build and prints the result (the
  table above). `#print axioms` lists what a proof rests on.
