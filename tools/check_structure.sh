#!/usr/bin/env bash
# Verifies that the repository has the expected structure and no committed secrets.
set -u
fail=0
required=(
  project.godot export_presets.cfg icon.svg README.md
  VISUAL_QUALITY_SPEC.md LOCALIZATION_SPEC.md
  scenes/main.tscn
  scripts/main.gd
  scripts/core/gravity_sim.gd scripts/core/track_data.gd scripts/core/save_store.gd scripts/core/locale_manager.gd
  scripts/view/track_view.gd scripts/view/player_view.gd scripts/view/camera_rig.gd
  scripts/ui/hud.gd
  localization/languages.json localization/en.po localization/ru.po
  tests/run_tests.gd tests/run_locale_test.gd tests/run_scene_test.gd tests/route_bot.gd
  tools/check_resources.sh
  .github/workflows/ci.yml
)
for f in "${required[@]}"; do
  if [ -e "$f" ]; then echo "ok      $f"; else echo "MISSING $f"; fail=1; fi
done
secrets=$(find . -path ./.git -prune -o \( -name '*.keystore' -o -name '*.jks' -o -name '*.p12' -o -name 'google-services.json' \) -print)
if [ -n "$secrets" ]; then echo "SECRET FILES COMMITTED:"; echo "$secrets"; fail=1; fi
exit $fail
