# lean-norway-bygg: checking a building project in Lean

Can Lean check a building project against Norwegian building rules, the way
[lean-norway-law](https://github.com/olebird/lean-norway-law) checks references between Norwegian laws? This pilot is
a small working example. You describe a local plan and a building in plain text files. A tool turns them into Lean.
Lean then proves, rule by rule, either that the building meets each rule or that it breaks it.

**The rules were turned into Lean by AI. The checks were run by AI. No person has checked any of it.**

## How it works

```mermaid
flowchart LR
  P["input/plans/*.toml<br/>a local plan's limits,<br/>each with its § and words"] --> G["tools/gen_lean.py<br/>checks every key"]
  B["input/buildings/*.toml<br/>a building's numbers,<br/>its plan, the expected result"] --> G
  G --> L["Bygg/Generated/*.lean<br/>Plans, Buildings, Checks"]
  R["Bygg/Regler.lean<br/>TEK17 and pbl rules,<br/>plan rule templates"] --> K
  L --> K["lake build<br/>decide, rule by rule"]
  K --> Y["proof: meets the rule"]
  K --> N["proof: breaks the rule"]
```

| Path | What it is | Who writes it |
|---|---|---|
| `input/plans/*.toml` | One local plan, or one area of it: the limits it sets, each with its bestemmelse and words | you, once per plan |
| `input/buildings/*.toml` | One building project: its numbers, the plan area its plot lies in, and the rules you expect it to break | you, once per project |
| `tools/gen_lean.py` | Turns the `.toml` files into Lean. It refuses unknown and missing keys, so a typo cannot drop a limit | – |
| `Bygg/Regler.lean` | The rules, the same in every kommune: TEK17 and pbl § 29-4 quoted word for word, plus templates for plan limits | written by hand |
| `Bygg/Generated/` | `Plans.lean`, `Buildings.lean`, `Checks.lean`: the generated Lean. Never edit these | the tool |
| `tools/check.sh` | Tests the whole path from input to proofs | – |

The split follows the law. National rules (TEK17, pbl) are the same everywhere, so they are written once in Lean.
Local plans differ in every kommune and every area, so they are data. A plan is only its numbers, and the plan rules
in `Regler.lean` are templates such as "the building keeps within the plan's eaves height, whatever that height is".

## Run it

```bash
python3 tools/gen_lean.py
```

```bash
lake build
```

```bash
sh tools/check.sh
```

You need Python 3.11 or later and Lean 4.35 (through [elan](https://github.com/leanprover/elan)). The build takes a few
seconds.

## Add a local plan

1. Copy `input/plans/sandnes-79112-a3.toml` to a new file. The file name becomes the plan's name in Lean
   (`oslo-s-4220-b1.toml` becomes `Plans.oslo_s_4220_b1`), so use lower-case letters, digits and dashes.
2. Fill in where the plan comes from: `id` (a short label for the report), `name`, `kommune`, `source` (a link to the
   bestemmelser) and `read_by` (who read the plan into the file). `planid`, `adopted` and `last_changed` are optional.
3. Write one table per limit the plan sets. Each table has the `value`, the bestemmelse it comes from (`ref`), its words
   copied exactly (`quote`), and an optional `note` for anything you had to interpret:

   ```toml
   [max_eaves_mm]
   value = 7000
   ref = "§ 17 b"
   quote = "med maksimal høyde fra ferdig terreng til gesims 7 m."
   ```

4. Leave out every limit the plan does not set. Lean then checks nothing for it, and the generated docstring says
   "the plan sets no such limit".

| Key | Meaning | If left out |
|---|---|---|
| `uses` | Arealformål: what the area may be used for: `dwelling`, `office`, `other` | required |
| `detached_only` | Buildings must be frittliggende | `false` |
| `max_storeys` | Most etasjer (counted as TEK17 § 6-1 says) | no limit |
| `max_eaves_mm` | Highest gesimshøyde, in mm (measured as TEK17 § 6-2 says) | no limit |
| `max_ridge_mm` | Highest mønehøyde, in mm | no limit |
| `roofs` | Roof shapes allowed: `gable` (saltak), `hipped` (valmtak), `flat`, `mono` (pulttak) | any |
| `pitch_deg` | Roof angle allowed, `[from, to]` in degrees | any |
| `max_coverage_pct` | Most prosent bebygd areal (%-BYA, TEK17 § 5-3) | no limit |
| `garage_in_coverage` | Whether the garage counts in %-BYA | `true`, as TEK17 § 5-2 counts every building |
| `max_garage_m2` | Largest garage, in m² BYA | no limit |

A plan that sets something not in this list needs a new field in `Plan` and a rule in `Regler.lean`. A plan with
several areas (B1, B2, …) is one file per area.

## Add a building

1. Copy `input/buildings/house.toml` to a new file. The file name becomes the building's name in Lean.
2. Set `plan` to the file name of the plan area the plot lies in. That comes from the plan map (plankart), not from
   the building.
3. Fill in the numbers. Lengths are in mm, areas in whole m² and angles in degrees. Heights are measured from the
   finished terrain's average level (TEK17 § 6-2). The comments in `house.toml` say what each key means.
   - `rooms`: every room, with its use: `permanent` (varig opphold) or `other`.
   - `stairs`: each stair. Is it `internal` to one dwelling? Is it `straight`? Give its width, headroom, tread
     (inntrinn) and railing height.
   - `balconies`: each balcony, with the drop below it and its railing height.
   - `facades`: one per facade facing a nabogrense: its distance to the boundary, how far its furthest part sticks out,
     and the facade's average gesimshøyde.
4. Under `[expect]`, list the rules you expect the building to break. Use `breaks = []` if you expect it to meet them
   all.

Then run `python3 tools/gen_lean.py` and `lake build`. Lean proves that the building breaks exactly the rules listed
and meets every other one. If you expected wrongly, the build fails and names the rule. The `#eval` table in the
build output shows every rule's result either way, so a first run with `breaks = []` tells you what to expect.

## The eight rules

| Rule (name for `breaks`) | Source | What it requires |
|---|---|---|
| `roomHeight` | TEK17 § 12-7 andre ledd a, b | A room for varig opphold is at least 2,4 m high. Other rooms are at least 2,2 m. |
| `stair` | TEK17 § 12-14 første ledd d, h, i | Inntrinn ≥ 0,25 m. The width and fri høyde depend on whether the stair is straight and internal to one dwelling. |
| `railing` | TEK17 § 12-15 andre–fjerde ledd | Stair rekkverk ≥ 0,9 m. Balcony rekkverk ≥ 1,0 m, or ≥ 1,2 m above a 10 m drop. No set height for a drop under 3 m. |
| `boundaryDistance` | pbl § 29-4 andre ledd, TEK17 § 6-2 (3), § 6-3 | Each facade keeps at least half its average gesimshøyde from the nabogrense, never under 4 m. Add any part that sticks out more than 1 m. |
| `planUse` | the plan's arealformål | The building's use is one the plan allows. |
| `planShape` | the plan | Frittliggende if required. Etasjer, gesimshøyde and mønehøyde within the plan's limits. |
| `planRoof` | the plan | A roof shape the plan allows, at an angle within its range. |
| `planCoverage` | the plan, TEK17 §§ 5-2, 5-3 | %-BYA within the plan's limit, counting the garage if the plan says so. Garage within its size limit. |

`Bygg/Regler.lean` gives the full quote for each national rule and states what it leaves out. Each plan's words are in
its generated docstring, in `Bygg/Generated/Plans.lean`.

## The sample plan and buildings

**The plan** is Reguleringsplan for Sandnes sentrum, Sandnes kommune, **PlanID 79112** (kommune 1108, originally 1102).
It was adopted 07.07.1982 and last changed 18.11.2021. The file uses section A 3 Boliger, §§ 16–18. The bestemmelser
are on Sandnes kommune's planinnsyn:
<https://prod01.elementscloud.no/publikum/Documents/ShowDocument/110e4f13-902c-4fdf-bd49-854934933dda/611067/1063029>

**The buildings** are made up; no real address is meant. Both stand in block 19a, which § 16 lists whole.

- `house`: 260 m² BYA on 800 m², 2 etasjer, gesims 6,4 m, saltak at 30°. Its west balcony sticks out 1,5 m, so that
  facade must keep 4,5 m from the boundary instead of 4 m. Expected to break nothing.
- `extended`: the same house with a 300 m² footprint (37,5 %) and one bedroom built at 2,35 m. Expected to break
  `roomHeight` and `planCoverage`.

## Results

The output of `lake build`, pasted unchanged:

```
✔ [2/6] Built Bygg.Regler (2.6s)
✔ [3/6] Built Bygg.Generated.Plans (236ms)
✔ [4/6] Built Bygg.Generated.Buildings (246ms)
ℹ [5/6] Built Bygg.Generated.Checks (217ms)
info: Bygg/Generated/Checks.lean:14:0: [("TEK17 § 12-7 (2) romhøyde", false),
 ("TEK17 § 12-14 (1) d, h, i trapp", true),
 ("TEK17 § 12-15 (2)–(4) rekkverk", true),
 ("pbl § 29-4 (2), TEK17 §§ 6-2, 6-3 avstand til nabogrense", true),
 ("PlanID 79112 A 3: arealformål", true),
 ("PlanID 79112 A 3: frittliggende, etasjer, gesims, møne", true),
 ("PlanID 79112 A 3: takform, takvinkel", true),
 ("PlanID 79112 A 3: %-BYA, garasje", false)]
info: Bygg/Generated/Checks.lean:28:0: 'Bygg.Checks.extended_breaks_roomHeight' does not depend on any axioms
info: Bygg/Generated/Checks.lean:29:0: 'Bygg.Checks.extended_breaks_planCoverage' depends on axioms: [propext]
info: Bygg/Generated/Checks.lean:30:0: 'Bygg.Checks.extended_meetsRest' depends on axioms: [propext]
info: Bygg/Generated/Checks.lean:34:0: [("TEK17 § 12-7 (2) romhøyde", true),
 ("TEK17 § 12-14 (1) d, h, i trapp", true),
 ("TEK17 § 12-15 (2)–(4) rekkverk", true),
 ("pbl § 29-4 (2), TEK17 §§ 6-2, 6-3 avstand til nabogrense", true),
 ("PlanID 79112 A 3: arealformål", true),
 ("PlanID 79112 A 3: frittliggende, etasjer, gesims, møne", true),
 ("PlanID 79112 A 3: takform, takvinkel", true),
 ("PlanID 79112 A 3: %-BYA, garasje", true)]
info: Bygg/Generated/Checks.lean:38:0: 'Bygg.Checks.house_meetsAll' depends on axioms: [propext]
Build completed successfully (6 jobs).
```

The first table is `extended`, the second `house`. The theorems behind them, in `Bygg/Generated/Checks.lean`:

```lean
theorem house_meetsAll : meetsAll Plans.sandnes_79112_a3 Buildings.house := by decide
theorem extended_breaks_roomHeight : ¬ roomHeight Buildings.extended := by decide
theorem extended_breaks_planCoverage : ¬ planCoverage Plans.sandnes_79112_a3 Buildings.extended := by decide
theorem extended_meetsRest : stair Buildings.extended ∧ railing Buildings.extended ∧ … := by decide
```

The proofs use no `sorry` (an unproved gap) and no `native_decide` (trusting compiled code). The only axiom is
`propext`, one of the standard axioms of Lean's logic. It comes from the Lean library's procedure for "every limit the
plan sets", which is what lets a plan leave a limit out. `#print axioms` lists what each proof rests on.

### Checks run (AI-checked, not checked by a person)

1. `sh tools/check.sh` passes all four of its checks:
   - the generated Lean is exactly what the input files produce;
   - `lake build` proves every expectation;
   - a wrong expectation (`house` "breaks" `stair`) makes the build fail, with "decide proved that the proposition …
     is false";
   - a mistyped key (`eave_mm`) is refused by the generator.
2. `Bygg/` contains no `sorry` and no `native_decide`.
3. Every quoted passage was compared by script with its source, and all were found word for word. That covers the 14
   parts quoted in `Bygg/Regler.lean`, checked against TEK17 and pbl in Lovdata's open data, and the 9 quotes in the
   plan file, checked against the plan PDF above.

## What Lean checks, and what it does not

**Lean checks** that a building's numbers meet the rules as they are written in Lean. Two things follow:

- A broken rule cannot slip through. If `house` broke any rule, `house_meetsAll` would not build.
- A wrong claim of a failure fails too. Lean will not accept "this house breaks § 18" for a house that does not.

The proof is a computation the kernel repeats, so nobody has to trust the program that produced it.

**Lean does not check** two things:

- **That the Lean rules say what the law says.** Reading a § into a `Prop` was done by AI and has not been checked by
  a person.
- **That the input files match the real plan and building.** The generator checks that every key is known, present
  and of the right type. It cannot check that 7000 is the right number.

The places where the reading is an interpretation:

- **"Grunnflate" is read as BYA.** The 1982 plan writes "grunnflate" (§ 18). It is read as bebygd areal under TEK17
  § 5-2, so the 35 % becomes a %-BYA limit (TEK17 § 5-3). The ratio is compared exactly. § 5-3 rounds %-BYA to whole
  numbers when it is written down, and the comparison does not.
- **A 3 sets no mønehøyde.** The A 3 Boliger section sets a gesims height (§ 17 b) and a roof angle (§ 17 d) but no
  mønehøyde. The limit "gesims til møne ≤ 5 m" belongs to the sentrum blocks (A 1), so the plan file leaves
  `max_ridge_mm` out.
- **The plan map decides which plan applies.** § 16 lists the boliger blocks, three of them only in part ("del av 7c,
  11c, 17b"). A building's `plan` key is an input taken from the plan map, not something Lean derives.
- **No discretion or dispensation.** The kommune may approve a building closer to the boundary: with the neighbour's
  consent or for a small detached building (pbl § 29-4 tredje ledd), or down to 2,5 m (PlanID 79112 § 19). Lean
  checks only the default rule. That is why neither sample building fails on distance: a failure there would only
  mean "needs a decision by the kommune".
- **Parts of each § are left out.** The rules cover dwellings only. They leave out TEK17 § 12-14 andre ledd (stairs
  serving more than one dwelling), universell utforming, and § 12-7 bokstav c (small houses). Room height is taken
  over the main part of the room (§ 12-7 bokstav d).
- **The stair width rule has a second reading.** TEK17 § 12-14 bokstav i says a stair that is not straight is 0,10 m
  wider than "kravet i bokstav h". For a stair inside one dwelling, this adds the 0,10 m to the internal 0,80 m. Read
  the other way, it would be added to 0,90 m.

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

TEK17 is also not the only set of rules. A full version would add SAK10 (whether a project needs a søknad at all; its
exemptions in § 4-1 are measurable), the kommuneplan's arealdel, and other laws that apply to particular sites, such
as building limits along roads in veglova.

## From hand-written files to real data

The `.toml` files are written by hand here. They are the stand-in for what extractors would produce:

- **Plans, from the plan register.** A reguleringsplan in Norway's digital plan format (SOSI, or GML under the same
  product specification) carries each area's arealformål and utnytting (type and number, such as %-BYA 35) as coded
  attributes. Heights and byggegrenser are included where the plan sets them. An extractor would write one
  `input/plans/` file per area. An older plan like 79112 has its numbers only in the text, so it must be read once,
  by hand or by AI, with the words quoted as here.
- **Buildings, from the BIM model.** An IFC file holds the rooms with their heights, the stairs, the railings, and
  the building's base quantities (`IfcSpace`, `IfcStair`, `IfcRailing`; `FootPrintArea` and `EavesHeight` in
  `Qto_BuildingBaseQuantities`). An extractor would write one `input/buildings/` file per project.
- **Geometry stays outside Lean.** The plot boundary comes from the matrikkel, the facade lines from the model. The
  shortest distance between them (TEK17 § 6-3) is a geometric computation. The extractor would compute it and write
  `distance_mm`, and Lean would check the rules on it. The extractor then becomes part of what must be trusted, the
  same way lean-norway-law's parser is trusted for the structure of the laws.

The format stays the same at any scale. One file per plan area, one file per building, and one `decide` per rule.

## The Lean ideas used

- **`structure`**: a record with named fields. `Building` has fields such as `eaves : Nat` and `rooms : List Room`.
  `Plan` has fields such as `maxEaves : Option Nat`. The generated files write values with `where`, and `b.eaves`
  reads a field.
- **`inductive`** with plain constructors: a type with a fixed list of values, like an enum. `Roof` is one of
  `gable`, `hipped`, `flat` or `mono`. `deriving DecidableEq` lets Lean compare two of them.
- **`Option`**: a value that may be missing. `maxEaves := some 7000` is a limit and `maxRidge := none` is no limit.
  `∀ h ∈ p.maxEaves, b.eaves ≤ h` reads "for every limit the plan sets": it holds trivially when there is none.
- **`Nat`**: the natural numbers 0, 1, 2, …. Subtraction stops at 0, so `p - 1000` is 0 whenever `p ≤ 1000`. In
  `requiredDistance` this is exactly the "more than 1,0 m" of TEK17 § 6-3.
- **`Prop`, a proposition**: a statement that may be true or false, such as `b.eaves ≤ 7000`. A rule is a function
  from a building (and a plan) to a proposition. `∧` is "and", `¬` is "not", `→` is "if … then", and
  `∀ r ∈ b.rooms, …` is "for every room".
- **`Decidable`**: a proposition is decidable if Lean has a procedure that computes whether it is true. Comparisons
  of numbers are decidable. So is "and" or "not" of decidable propositions, and "for every element of a list" or "of
  an `Option`". Each rule is declared with `abbrev`, which lets Lean see through the name to the comparisons inside
  and find this procedure automatically.
- **`decide`**: a tactic that proves a decidable proposition by running the procedure. If the result is `true`, the
  proposition is proved, and the kernel (Lean's small trusted core) re-runs the computation to confirm. If the result
  is `false`, the build stops with an error. `¬ planCoverage …` is proved the same way, because the procedure for
  `¬ P` returns `true` when `P` is false. lean-norway-law uses the same style: every reference between Norwegian laws
  that resolves (`Ref.ok`) and every confirmed miss (`Miss.ok`) is proved with `decide +kernel`.
- **A theorem for every building**: `decide` checks one building at a time. `requiredDistance_low` in `Regler.lean` is
  proved for *every* facade at once. It says that if the average gesims is at most 8 m and nothing sticks out more
  than 1 m, the required distance is exactly 4 m. The tactic `omega` proves arithmetic facts about whole numbers for
  all values.
- **Generated Lean**: Lean files are text, so a program can write them. Python does the reading and checks the input,
  and Lean does the proving. A mistake in the Python could give Lean wrong numbers, or state a weaker theorem than
  intended (for example, by leaving a rule out of `RULES` in `gen_lean.py`, which must list the rules in `meetsAll`).
  It cannot make Lean accept a false theorem.
- **`#eval` and `#print axioms`**: `#eval report …` runs a function during the build and prints the result (the
  tables above). `#print axioms` lists what a proof rests on.

## Sources and licence

- TEK17 (`forskrift/2017-06-19-840`, <https://lovdata.no/forskrift/2017-06-19-840>) and plan- og bygningsloven
  (`lov/2008-06-27-71`, <https://lovdata.no/lov/2008-06-27-71>), quoted from Lovdata's open data, available under
  NLOD 2.0.
- Reguleringsplan for Sandnes sentrum, PlanID 79112, Sandnes kommune (link above).
- This repository is released under CC0 1.0 (see `LICENSE`).
