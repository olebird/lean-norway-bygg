#!/bin/sh
# Checks the whole path from input/ to proofs:
#   1. Bygg/Generated/ is what tools/gen_lean.py makes from input/ (nothing edited by hand, nothing stale);
#   2. lake build proves every expectation in input/buildings/;
#   3. a wrong expectation (house.toml claiming it breaks the stair rule) makes the build fail;
#   4. a mistyped key (eave_mm for eaves_mm) is refused by the generator.
set -e
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

python3 tools/gen_lean.py --out "$tmp/gen" >/dev/null
diff -r "$tmp/gen" Bygg/Generated || { echo "FAIL 1: Bygg/Generated is not what input/ makes; run tools/gen_lean.py"; exit 1; }
echo "ok 1: generated Lean is current"

lake build >/dev/null || { echo "FAIL 2: lake build"; exit 1; }
echo "ok 2: lake build proves every expectation"

mkdir "$tmp/repo"
cp -R Bygg input tools lakefile.toml lean-toolchain lake-manifest.json "$tmp/repo/"
sed -i.bak 's/^breaks = \[\]/breaks = ["stair"]/' "$tmp/repo/input/buildings/house.toml"
(cd "$tmp/repo" && python3 tools/gen_lean.py >/dev/null)
if (cd "$tmp/repo" && lake build >/dev/null 2>&1); then echo "FAIL 3: Lean accepted a wrong expectation"; exit 1; fi
echo "ok 3: a wrong expectation fails the build"

sed -i.bak 's/^eaves_mm/eave_mm/' "$tmp/repo/input/buildings/house.toml"
if (cd "$tmp/repo" && python3 tools/gen_lean.py >/dev/null 2>&1); then echo "FAIL 4: a mistyped key was accepted"; exit 1; fi
echo "ok 4: a mistyped key is refused"
