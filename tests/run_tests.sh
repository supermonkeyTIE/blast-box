#!/usr/bin/env bash
# Runs the headless suite as independent parallel shards.
# Usage: GODOT=/path/to/godot_console.exe tests/run_tests.sh
cd "$(dirname "$0")/.." || exit 1
: "${GODOT:=godot}"
out=$(mktemp -d)
jobs_max=$(( $(nproc) / 2 )); [ "$jobs_max" -lt 1 ] && jobs_max=1; [ "$jobs_max" -gt 8 ] && jobs_max=8

shard() { # name, args...
	local name=$1; shift
	while [ "$(jobs -rp | wc -l)" -ge "$jobs_max" ]; do sleep 0.2; done
	( SECONDS=0
	  timeout 170 "$GODOT" --headless --path . --fixed-fps 60 res://tests/test_runner.tscn -- --shard="$name" "$@" \
		>"$out/$name.log" 2>&1
	  echo "exit $? in ${SECONDS}s" >>"$out/$name.log" ) &
}

for i in 0 1 2 3 4 5 6; do shard "layout$i" --only=_test_all_layouts_climbable --layouts=$i; done
for s in 100 102 104 106; do shard "climb$s" --only=_test_climb --seeds=$s,$((s + 1)); done
shard core --only=_test_models,_test_boot,_test_recoil_and_shell_limit,_test_ledge_refill,_test_bumper,_test_crate,_test_fan,_test_slowmo,_test_mouse_and_touch,_test_coins,_test_game_over_and_retry,_test_sdk_guard
wait

fail=0
for log in "$out"/*.log; do
	echo "== $(basename "$log" .log)"; grep -v -e '^Godot Engine' -e '^$' "$log"
	grep -q '^exit 0 ' "$log" || fail=1
	grep -qE 'SCRIPT ERROR|Parse Error|^ERROR|^WARNING' "$log" && fail=1
done
median=$(grep -hoE 'run [0-9]+: [0-9]+' "$out"/climb*.log | awk '{print $3}' | sort -n | sed -n 5p)
echo "median climb: ${median:-none} m (needs > 60)"
[ "${median:-0}" -gt 60 ] || fail=1
rm -r "$out"
[ $fail = 0 ] && echo "ALL PASSED" || echo "FAILED"
exit $fail
