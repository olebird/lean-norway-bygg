"""Turn the plans and buildings in input/ into Lean.

    python3 tools/gen_lean.py            # input/ -> Bygg/Generated/
    lake build                           # Lean checks every building against its plan

Reads input/plans/*.toml (the limits a local plan sets, each with its bestemmelse and words) and
input/buildings/*.toml (a building's numbers, the plan area its plot lies in, and the rules it is expected to break).
Writes Bygg/Generated/Plans.lean, Buildings.lean and Checks.lean. Checks.lean states, for each building, that it breaks
exactly the rules listed under [expect] and meets the others; `lake build` fails if that is not so.

Every key is checked: an unknown or missing key is an error, so a typo cannot silently drop a limit.
"""

import argparse
import json
import pathlib
import re
import sys
import tomllib

ROOT = pathlib.Path(__file__).resolve().parent.parent

# The rules in Bygg/Regler.lean, in order, and whether each takes the plan. Keep in step with `meetsAll`.
RULES = [("roomHeight", False), ("stair", False), ("railing", False), ("boundaryDistance", False),
         ("planUse", True), ("planShape", True), ("planRoof", True), ("planCoverage", True)]

USES = {"dwelling", "office", "other"}
ROOFS = {"gable", "hipped", "flat", "mono"}
ROOM_USES = {"permanent", "other"}


class InputError(Exception):
    pass


def nat(v, where):
    if isinstance(v, bool) or not isinstance(v, int) or v < 0:
        raise InputError(f"{where}: expected a whole number ≥ 0, got {v!r}")
    return str(v)


def boolean(v, where):
    if not isinstance(v, bool):
        raise InputError(f"{where}: expected true or false, got {v!r}")
    return "true" if v else "false"


def text(v, where):
    if not isinstance(v, str) or re.search(r"[\x00-\x1f]", v):
        raise InputError(f"{where}: expected one line of text, got {v!r}")
    return v


def string(v, where):
    return json.dumps(text(v, where), ensure_ascii=False)


def enum(choices):
    def conv(v, where):
        if v not in choices:
            raise InputError(f"{where}: expected one of {sorted(choices)}, got {v!r}")
        return "." + v
    return conv


def listof(conv):
    def go(v, where):
        if not isinstance(v, list):
            raise InputError(f"{where}: expected a list, got {v!r}")
        return "[" + ", ".join(conv(x, f"{where}[{i}]") for i, x in enumerate(v)) + "]"
    return go


def pitch(v, where):
    if not isinstance(v, list) or len(v) != 2:
        raise InputError(f"{where}: expected [from, to], got {v!r}")
    return f"({nat(v[0], where)}, {nat(v[1], where)})"


def keys(d, required, optional, where):
    if not isinstance(d, dict):
        raise InputError(f"{where}: expected a table, got {d!r}")
    unknown = set(d) - set(required) - set(optional)
    missing = set(required) - set(d)
    if unknown:
        raise InputError(f"{where}: unknown key(s) {sorted(unknown)}")
    if missing:
        raise InputError(f"{where}: missing key(s) {sorted(missing)}")


def ident(stem, where):
    name = stem.replace("-", "_")
    if not re.fullmatch(r"[a-z][a-z0-9_]*", name):
        raise InputError(f"{where}: file name must be lower case letters, digits and dashes")
    return name


def doc(s, where):
    if "/-" in s or "-/" in s:
        raise InputError(f"{where}: '/-' or '-/' would end the Lean comment")
    return s


# --- plans -------------------------------------------------------------------------------------------------------

PLAN_META_REQUIRED = ["id", "name", "kommune", "source", "read_by"]
PLAN_META_OPTIONAL = ["planid", "adopted", "last_changed"]

# key -> (Lean field, value converter, Lean value when the plan leaves it out, whether it is wrapped in `some`)
PLAN_LIMITS = {
    "uses": ("uses", listof(enum(USES)), None, False),
    "detached_only": ("detachedOnly", boolean, "false", False),
    "max_storeys": ("maxStoreys", nat, "none", True),
    "max_eaves_mm": ("maxEaves", nat, "none", True),
    "max_ridge_mm": ("maxRidge", nat, "none", True),
    "roofs": ("roofs", listof(enum(ROOFS)), "none", True),
    "pitch_deg": ("pitch", pitch, "none", True),
    "max_coverage_pct": ("maxCoverage", nat, "none", True),
    "garage_in_coverage": ("garageInCoverage", boolean, "true", False),
    "max_garage_m2": ("maxGarage", nat, "none", True),
}


def plan_lean(path):
    where = f"input/plans/{path.name}"
    d = tomllib.loads(path.read_text())
    keys(d, PLAN_META_REQUIRED + ["uses"], PLAN_META_OPTIONAL + list(PLAN_LIMITS), where)
    name = ident(path.stem, where)
    head = [f"{text(d['name'], where)}. Kommune {text(d['kommune'], where)}."]
    for k, label in [("planid", "PlanID"), ("adopted", "Adopted"), ("last_changed", "Last changed")]:
        if k in d:
            head.append(f"{label} {text(d[k], where)}.")
    lines = [" ".join(head), "", f"Source: {text(d['source'], where)}", "",
             f"Read into Lean by: {text(d['read_by'], where)}. Generated from `{where}`.", ""]
    fields = [f"  id := {string(d['id'], where + ' id')}"]
    for key, (field, conv, absent, some) in PLAN_LIMITS.items():
        if key in d:
            w = f"{where} [{key}]"
            lim = d[key]
            keys(lim, ["value", "ref", "quote"], ["note"], w)
            value = conv(lim["value"], w + " value")
            value = f"some {value}" if some else value
            lines += [f"* `{field} := {value}`, {doc(text(lim['ref'], w), w)}:", "",
                      f"  > {doc(text(lim['quote'], w), w)}", ""]
            if "note" in lim:
                lines += [f"  Note: {doc(text(lim['note'], w), w)}", ""]
        else:
            value = absent
            lines += [f"* `{field} := {value}`: the plan sets no such limit.", ""]
        fields.append(f"  {field} := {value}")
    body = "\n".join(lines).rstrip()
    return f"/-- {body} -/\ndef {name} : Plan where\n" + "\n".join(fields) + "\n"


# --- buildings ---------------------------------------------------------------------------------------------------

def record(spec):
    """A converter for one table (a room, a stair, ...): TOML key -> (Lean field, converter)."""
    def go(v, where):
        keys(v, list(spec), [], where)
        return "{ " + ", ".join(f"{field} := {conv(v[k], f'{where}.{k}')}" for k, (field, conv) in spec.items()) + " }"
    return go


def lines_of(conv):
    def go(v, where):
        if not isinstance(v, list):
            raise InputError(f"{where}: expected a list, got {v!r}")
        if not v:
            return "[]"
        return "[\n" + ",\n".join("    " + conv(x, f"{where}[{i}]") for i, x in enumerate(v)) + "]"
    return go


BUILDING = {
    "name": ("name", string),
    "plot": ("plot", record({"label": ("label", string), "net_area_m2": ("netArea", nat)})),
    "use": ("use", enum(USES)),
    "detached": ("detached", boolean),
    "storeys": ("storeys", nat),
    "eaves_mm": ("eaves", nat),
    "ridge_mm": ("ridge", nat),
    "roof": ("roof", enum(ROOFS)),
    "pitch_deg": ("pitch", nat),
    "footprint_m2": ("footprint", nat),
    "garage_m2": ("garage", nat),
    "rooms": ("rooms", lines_of(record({"name": ("name", string), "use": ("use", enum(ROOM_USES)),
                                          "height_mm": ("height", nat)}))),
    "stairs": ("stairs", lines_of(record({"name": ("name", string), "internal": ("internal", boolean),
                                            "straight": ("straight", boolean), "width_mm": ("width", nat),
                                            "headroom_mm": ("headroom", nat), "tread_mm": ("tread", nat),
                                            "railing_mm": ("railing", nat)}))),
    "balconies": ("balconies", lines_of(record({"name": ("name", string), "drop_mm": ("drop", nat),
                                                  "railing_mm": ("railing", nat)}))),
    "facades": ("facades", lines_of(record({"boundary": ("boundary", string), "distance_mm": ("distance", nat),
                                              "projection_mm": ("projection", nat), "eaves_mm": ("eaves", nat)}))),
}


def building_lean(path, plans):
    where = f"input/buildings/{path.name}"
    d = tomllib.loads(path.read_text())
    keys(d, list(BUILDING) + ["plan"], ["expect"], where)
    name = ident(path.stem, where)
    if d["plan"] not in plans:
        raise InputError(f"{where}: plan {d['plan']!r} is not a file in input/plans/")
    expect = d.get("expect", {})
    keys(expect, [], ["breaks"], where + " [expect]")
    breaks = expect.get("breaks", [])
    rule_names = [r for r, _ in RULES]
    if not isinstance(breaks, list) or any(b not in rule_names for b in breaks) or len(set(breaks)) != len(breaks):
        raise InputError(f"{where} [expect] breaks: expected distinct rule names from {rule_names}, got {breaks!r}")
    fields = "\n".join(f"  {field} := {conv(d[k], f'{where} {k}')}" for k, (field, conv) in BUILDING.items())
    lean = (f"/-- {doc(text(d['name'], where), where)}. Generated from `{where}`. -/\n"
            f"def {name} : Building where\n{fields}\n")
    return name, ident(d["plan"], where), breaks, lean


# --- output ------------------------------------------------------------------------------------------------------

HEADER = "-- Generated by tools/gen_lean.py from input/. Do not edit: edit the .toml files and run the tool again.\n"


def checks_lean(buildings, plan_ids):
    out = [HEADER, "import Bygg.Generated.Plans\nimport Bygg.Generated.Buildings\n",
           "/-! Every building against the plan its plot lies in. Each theorem is proved by `decide`: Lean computes the",
           "rule on the numbers and the kernel checks the computation. -/\n",
           "namespace Bygg.Checks\nopen Bygg\n"]
    for b, p, breaks in buildings:
        P, B = f"Plans.{p}", f"Buildings.{b}"
        arg = lambda rule, takes_plan: f"{rule} {P} {B}" if takes_plan else f"{rule} {B}"
        out.append(f"/-! ## `{b}` in `{p}` ({plan_ids[p]}) -/\n")
        out.append(f"#eval report {P} {B}\n")
        names = []
        if not breaks:
            names.append(f"{b}_meetsAll")
            out.append(f"theorem {b}_meetsAll : meetsAll {P} {B} := by decide\n")
        else:
            for rule, takes_plan in RULES:
                if rule in breaks:
                    names.append(f"{b}_breaks_{rule}")
                    out.append(f"theorem {b}_breaks_{rule} : ¬ {arg(rule, takes_plan)} := by decide\n")
            rest = [arg(r, t) for r, t in RULES if r not in breaks]
            if rest:
                names.append(f"{b}_meetsRest")
                out.append(f"theorem {b}_meetsRest :\n    " + " ∧\n    ".join(rest) + " := by decide\n")
        out += [f"#print axioms {n}" for n in names]
        out.append("")
    out.append("end Bygg.Checks\n")
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--input", type=pathlib.Path, default=ROOT / "input")
    ap.add_argument("--out", type=pathlib.Path, default=ROOT / "Bygg" / "Generated")
    args = ap.parse_args()
    try:
        plan_files = sorted((args.input / "plans").glob("*.toml"))
        building_files = sorted((args.input / "buildings").glob("*.toml"))
        plans = {f.stem: plan_lean(f) for f in plan_files}
        plan_ids = {ident(f.stem, f.name): tomllib.loads(f.read_text())["id"] for f in plan_files}
        built = [building_lean(f, plans) for f in building_files]
    except (InputError, tomllib.TOMLDecodeError) as e:
        sys.exit(f"error: {e}")
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "Plans.lean").write_text(
        HEADER + "import Bygg.Regler\n\nnamespace Bygg.Plans\nopen Bygg\n\n" + "\n".join(plans.values())
        + "\nend Bygg.Plans\n")
    (args.out / "Buildings.lean").write_text(
        HEADER + "import Bygg.Regler\n\nnamespace Bygg.Buildings\nopen Bygg\n\n"
        + "\n".join(lean for _, _, _, lean in built) + "\nend Bygg.Buildings\n")
    (args.out / "Checks.lean").write_text(checks_lean([(b, p, br) for b, p, br, _ in built], plan_ids))
    print(f"{len(plans)} plan(s), {len(built)} building(s) -> {args.out}")


if __name__ == "__main__":
    main()
