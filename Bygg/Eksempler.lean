import Bygg.Regler

/-!
# Two sample buildings

`house` is a detached house in an A 3 block of PlanID 79112 that meets all eight rules. `extended` is the same house
with a larger footprint and one bedroom built lower: it fails two named rules and meets the other six. Both are made
up; no real address is meant.

`decide` proves each statement by computing: Lean evaluates the rule on the numbers to `true` or `false`, and the
kernel checks the computation. A wrong number makes the build fail.
-/

namespace Bygg

def house : Building where
  name := "Enebolig, kvartal 19a"
  plot := { block := "19a", landUse := .housing, netArea := 800 }
  use := .dwelling
  detached := true
  storeys := 2
  eaves := 6400
  roof := .gable
  pitch := 30
  footprint := 260 -- 32.5 % of 800 m²
  garage := 36
  rooms := [
    { name := "stue", use := .permanent, height := 2500 },
    { name := "kjøkken", use := .permanent, height := 2400 },
    { name := "soverom 1", use := .permanent, height := 2400 },
    { name := "soverom 2", use := .permanent, height := 2400 },
    { name := "bad", use := .other, height := 2300 },
    { name := "bod", use := .other, height := 2200 }]
  stairs := [
    { name := "trapp til 2. etasje", internal := true, straight := true,
      width := 900, headroom := 2100, tread := 260, railing := 900 }]
  balconies := [
    { name := "balkong mot vest", drop := 3200, railing := 1000 },
    { name := "terrasse", drop := 600, railing := 0 }] -- under 3,0 m: no set railing height
  facades := [
    { boundary := "nord", distance := 4500, projection := 0, eaves := 6400 },
    { boundary := "øst", distance := 4200, projection := 600, eaves := 6400 },
    { boundary := "vest", distance := 5000, projection := 1500, eaves := 6400 }] -- balcony: needs 4,5 m

/-- The same house, extended: 300 m² footprint on 800 m² (37.5 %), and the second bedroom at 2,35 m. `{ house with
... }` copies `house` and changes only the fields named. -/
def extended : Building :=
  { house with
    name := "Enebolig, kvartal 19a, utvidet"
    footprint := 300
    rooms := [
      { name := "stue", use := .permanent, height := 2500 },
      { name := "kjøkken", use := .permanent, height := 2400 },
      { name := "soverom 1", use := .permanent, height := 2400 },
      { name := "soverom 2", use := .permanent, height := 2350 },
      { name := "bad", use := .other, height := 2300 },
      { name := "bod", use := .other, height := 2200 }] }

/-- The house meets every rule. -/
theorem house_meetsAll : meetsAll house := by decide

/-- The extended house breaks PlanID 79112 § 18: 100 × 300 > 35 × 800. -/
theorem extended_fails_coverage : ¬ coverage extended := by decide

/-- The extended house breaks TEK17 § 12-7 andre ledd bokstav a: soverom 2 is under 2,4 m. -/
theorem extended_fails_roomHeight : ¬ roomHeight extended := by decide

/-- It meets the other six. -/
theorem extended_meets_rest :
    stair extended ∧ railing extended ∧ boundaryDistance extended ∧
    landUse extended ∧ heightAndStoreys extended ∧ roof extended := by decide

#eval report house
#eval report extended

#print axioms house_meetsAll
#print axioms extended_fails_coverage
#print axioms extended_fails_roomHeight
#print axioms extended_meets_rest
#print axioms requiredDistance_low

end Bygg
