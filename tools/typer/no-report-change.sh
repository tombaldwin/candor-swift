#!/usr/bin/env bash
# "No report change" proof for a typer lane that adds no report output: the DEFAULT scan of two candor-swift binaries
# (the merge base, built with the umbrella's bin/build-at.sh, and the lane head) over the same trees must give
# byte-identical report files, identical stdout and stderr, and the same exit code.
#
# usage: tools/typer/no-report-change.sh <base-bin> <head-bin> <work-dir> <tree>...
# Exit 0 when every tree is identical; 1 when any differs (each difference is printed).
set -uo pipefail
BASE="$1"; HEAD="$2"; WORK="$3"; shift 3
[ "$(shasum -a 256 "$BASE" | cut -d' ' -f1)" != "$(shasum -a 256 "$HEAD" | cut -d' ' -f1)" ] || { echo "the two arms are the same binary: not a comparison"; exit 3; }
# A tree that does not exist gives the same error on both arms and would read "identical": refuse it (measured: 16 dead
# fixture paths in the T1a join's list read as identical).
for t in "$@"; do [ -e "$t" ] || { echo "no-report-change: tree $t does not exist: not a measurement"; exit 3; }; done
echo "base $BASE sha256 $(shasum -a 256 "$BASE" | cut -d' ' -f1)"
echo "head $HEAD sha256 $(shasum -a 256 "$HEAD" | cut -d' ' -f1)"
rm -rf "${WORK:?}"; mkdir -p "$WORK"
n=0; bad=0
for t in "$@"; do
  n=$((n+1)); k="$WORK/$n"; mkdir -p "$k/base" "$k/head"
  (cd "$k/base" && "$BASE" "$t" --out "$k/base/r" > "$k/base.out" 2> "$k/base.err"; echo $? > "$k/base.rc")
  (cd "$k/head" && "$HEAD" "$t" --out "$k/head/r" > "$k/head.out" 2> "$k/head.err"; echo $? > "$k/head.rc")
  # the report paths embed the --out prefix, which differs only by the arm directory
  sed "s|$k/base|ARM|g" "$k/base.out" > "$k/base.out.n"; sed "s|$k/head|ARM|g" "$k/head.out" > "$k/head.out.n"
  sed "s|$k/base|ARM|g" "$k/base.err" > "$k/base.err.n"; sed "s|$k/head|ARM|g" "$k/head.err" > "$k/head.err.n"
  same=1
  cmp -s "$k/base.rc" "$k/head.rc" || { echo "DIFF exit code: $t ($(cat "$k/base.rc") vs $(cat "$k/head.rc"))"; same=0; }
  cmp -s "$k/base.out.n" "$k/head.out.n" || { echo "DIFF stdout: $t"; same=0; }
  cmp -s "$k/base.err.n" "$k/head.err.n" || { echo "DIFF stderr: $t"; same=0; }
  files_b="$(cd "$k/base" && ls | sort)"; files_h="$(cd "$k/head" && ls | sort)"
  [ "$files_b" = "$files_h" ] || { echo "DIFF report file set: $t"; same=0; }
  for f in $files_b; do cmp -s "$k/base/$f" "$k/head/$f" || { echo "DIFF $f: $t"; same=0; }; done
  [ "$same" = 1 ] && echo "same  $(echo "$files_b" | wc -w | tr -d ' ') report file(s), rc $(cat "$k/base.rc"): $t" || bad=$((bad+1))
done
echo "no-report-change: $((n-bad))/$n trees identical"
[ "$bad" = 0 ]
