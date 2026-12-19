#!/usr/bin/env bash
# Fails if any res:// path referenced from scripts, scenes, JSON manifests or project
# settings is missing. Paths containing "does_not_exist" are deliberate negative-test inputs.
set -u
missing=0
refs=$(grep -rhoE 'res://[A-Za-z0-9_./-]+' --include='*.gd' --include='*.tscn' --include='*.tres' --include='*.json' --include='project.godot' --exclude-dir=.godot --exclude-dir=.git --exclude-dir=build . | grep -v 'does_not_exist' | sort -u)
for r in $refs; do
  p="${r#res://}"
  if [ -e "$p" ]; then echo "ok      $r"; else echo "MISSING $r"; missing=1; fi
done
exit $missing
