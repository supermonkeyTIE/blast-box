#!/usr/bin/env bash
# Runs the headless suite as independent parallel shards.
# Usage: GODOT=/path/to/godot_console.exe tests/run_tests.sh
cd "$(dirname "$0")/.." || exit 1
: "${GODOT:=godot}"
# macOS has no timeout either; perl's alarm kills the exec'd process the same way.
command -v timeout >/dev/null || timeout() { perl -e 'alarm shift; exec @ARGV or exit 127' "$@"; }
out=$(mktemp -d)
cores=$(nproc 2>/dev/null || sysctl -n hw.ncpu)  # macOS has no nproc
jobs_max=$(( cores / 2 )); [ "$jobs_max" -lt 1 ] && jobs_max=1; [ "$jobs_max" -gt 8 ] && jobs_max=8

shard() { # name, args...
	local name=$1; shift
	while [ "$(jobs -rp | wc -l)" -ge "$jobs_max" ]; do sleep 0.2; done
	( SECONDS=0
	  timeout 60 "$GODOT" --headless --path . --fixed-fps 60 res://tests/test_runner.tscn -- --shard="$name" "$@" \
		>"$out/$name.log" 2>&1
	  echo "exit $? in ${SECONDS}s" >>"$out/$name.log" ) &
}

# Preflight: a parse error would leave every shard idling until its timeout.
timeout 20 "$GODOT" --headless --path . --fixed-fps 60 res://tests/test_runner.tscn -- --shard=preflight --only=none >"$out/preflight" 2>&1
if [ $? -ne 0 ] || grep -qE 'SCRIPT ERROR|Parse Error' "$out/preflight"; then
	grep -E -A2 'SCRIPT ERROR|Parse Error' "$out/preflight" | head -30
	echo "FAILED (preflight)"; rm -r "$out"; exit 1
fi

for i in 0 1 2 3 4 5 6 7 8 9; do shard "layout$i" --only=_test_all_layouts_climbable --layouts=$i; done
for map in skyway abyss; do
	own=10,11; [ $map = abyss ] && own=12,13
	n=0
	for set in 0,1,2 3,4 5,6 $own; do
		n=$((n + 1)); shard "layouts_${map}$n" --only=_test_all_layouts_climbable --map=$map --layouts=$set
	done
done
for s in 100 102 104 106; do shard "climb$s" --only=_test_climb --seeds=$s,$((s + 1)); done
for map in cryo scrapyard skyway abyss; do
	for s in 100 104; do
		shard "${map}_base$s" --only=_test_climb --map=$map --seeds=$s,$((s + 1)),$((s + 2)),$((s + 3))
		shard "${map}_maxed$s" --only=_test_climb --map=$map --maxed --seeds=$s,$((s + 1)),$((s + 2)),$((s + 3))
	done
done
shard meta --only=_test_skins_and_audio,_test_save_data,_test_menu_to_game_over_flow,_test_revive,_test_upgrades_apply,_test_maps_differ
shard pass3 --only=_test_shop_catalog,_test_map_pages,_test_trails,_test_skyway_wind,_test_abyss_water
shard tutorial --only=_test_start_grace,_test_tutorial_flow,_test_tutorial_saving,_test_tutorial_layout,_test_shop_focus_labels
shard core --only=_test_models,_test_boot,_test_recoil_and_shell_limit,_test_ledge_refill,_test_bumper,_test_crate,_test_fan,_test_slowmo,_test_mouse_and_touch,_test_coins,_test_game_over_and_retry,_test_sdk_guard
wait

fail=0
for log in "$out"/*.log; do
	echo "== $(basename "$log" .log)"; grep -v -e '^Godot Engine' -e '^$' "$log"
	grep -q '^exit 0 ' "$log" || fail=1
	grep -qE 'SCRIPT ERROR|Parse Error|^ERROR|^WARNING' "$log" && fail=1
done
median() { grep -hoE 'run [0-9]+: [0-9]+' "$out"/$1*.log | awk '{print $3}' | sort -n | sed -n 5p; }
need() { # label, log prefix, minimum median height
	local m; m=$(median "$2"); echo "median $1: ${m:-none} m (needs > $3)"
	[ "${m:-0}" -gt "$3" ] || fail=1
}
need "foundry, no upgrades" climb 60
need "cryo, no upgrades" cryo_base 30
need "cryo, maxed" cryo_maxed 75
need "scrapyard, no upgrades" scrapyard_base 30
need "scrapyard, maxed" scrapyard_maxed 75
need "skyway, no upgrades" skyway_base 30
need "skyway, maxed" skyway_maxed 75
need "abyss, no upgrades" abyss_base 30
need "abyss, maxed" abyss_maxed 75
rm -r "$out"
[ $fail = 0 ] && echo "ALL PASSED" || echo "FAILED"
exit $fail
