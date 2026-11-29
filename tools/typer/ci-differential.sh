#!/usr/bin/env bash
# The T1a planner differential on an EPHEMERAL runner (the instrument; SwiftPM runs manifests and plugins here, which is
# why this never runs in the product and never on a tree in place). Clones the pinned pool, then for every package:
# plan (candor's evaluator vs `swift package dump-package`) and store (candor's zero-execution compile vs `swift build`,
# same lock), plus the seed fixtures, plus subset coverage over EVERY manifest file read (pool variants and checkouts).
#
# usage: tools/typer/ci-differential.sh <candor-swift binary> <umbrella checkout> <work dir> [pkg,pkg,...]
set -uo pipefail
BIN="$1"; UMB="$2"; WORK="$3"; ONLY="${4:-}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p "$WORK/pool" "$WORK/out"
python3 -I "$HERE/plan_diff.py" --selftest || exit 2
python3 -I "$HERE/store_diff.py" --selftest --reader-dir "$UMB/bin" || exit 2
grep -v '^#' "$HERE/pool.tsv" | while IFS=$'\t' read -r name url commit; do
  [ -n "$ONLY" ] && ! printf ',%s,' "$ONLY" | grep -q ",$name," && continue
  d="$WORK/pool/$name"
  [ -d "$d/.git" ] || git clone --quiet --filter=blob:none --no-checkout "$url" "$d" || { echo "clone failed: $name"; continue; }
  git -C "$d" -c advice.detachedHead=false checkout --quiet "$commit" || echo "checkout failed: $name"
done
# the seed fixtures are a second pool
cp -R "$HERE/../../Tests/Fixtures/TyperSeeds" "$WORK/seeds"
python3 -I "$HERE/differential.py" --candor "$BIN" --pool "$WORK/pool" --out "$WORK/out/pool" --reader-dir "$UMB/bin" --jobs 3 ${ONLY:+$(echo "$ONLY" | tr ',' ' ')}
python3 -I "$HERE/differential.py" --candor "$BIN" --pool "$WORK/seeds" --out "$WORK/out/seeds" --reader-dir "$UMB/bin" --jobs 3 \
  cond-canimport traits sdk-shadow system-library resources p1-macro unsafe-plugin-flag batch-witness
# subset coverage over every manifest file (each Package@swift-* variant evaluated on its own)
python3 -I "$HERE/coverage.py" --candor "$BIN" "$WORK/pool" "$WORK/out/pool" > "$WORK/out/coverage.txt"
cat "$WORK/out/coverage.txt" | tail -5
# every store difference explained, or named UNEXPLAINED (report: the store half does not gate)
python3 -I "$HERE/classify_misses.py" "$WORK/out/pool" > "$WORK/out/misses.txt"; cat "$WORK/out/misses.txt" | head -40
# The plan half gates: an IN-SUBSET plan that differs from dump-package is an evaluator that approximated.
if grep -q $'\tDIFFER\t' "$WORK/out/pool/SUMMARY.tsv"; then echo "::error::an in-subset plan differs from dump-package"; exit 1; fi
exit 0
