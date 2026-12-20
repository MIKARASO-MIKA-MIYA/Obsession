#!/usr/bin/env bash
# Run deterministic tests in isolated profiles. Live Testnet checks are manual.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2

headless_only=0
if [[ ${1:-} == --headless ]]; then
    headless_only=1
elif [[ $# -ne 0 ]]; then
    echo "Usage: tests/run_all.sh [--headless]" >&2
    exit 2
fi

if [[ $headless_only == 0 && -z ${DISPLAY:-}${WAYLAND_DISPLAY:-} ]]; then
    if command -v xvfb-run >/dev/null; then
        exec xvfb-run -a -s '-screen 0 1600x900x24 -nolisten tcp' bash "$0"
    fi
    echo "The graphical tests require a display or xvfb-run. Use --headless for the headless suite." >&2
    exit 2
fi

log_dir=${ZBW_TEST_LOG_DIR:-}
if [[ -z $log_dir ]]; then
    log_dir=$(mktemp -d) || exit 2
else
    mkdir -p "$log_dir" || exit 2
    log_dir=$(cd "$log_dir" && pwd) || exit 2
    log_dir=$(mktemp -d "$log_dir/run.XXXXXX") || exit 2
fi
echo "Test logs: $log_dir"
unset ZCASH_RPC_PORT ZCASH_RPC_COOKIE_FILE ZCASH_MIN_CONFIRMATIONS ZBW_TEST_RPC_STATUS STAGE061_MODE
export PYTHONDONTWRITEBYTECODE=1
failures=0

run() {
    local name=$1 profile=$2 result=0
    shift 2
    mkdir -p "$log_dir/$profile"/{save,data,config,cache,images} || return 2
    ZBW_TEST_DATA_DIR="$log_dir/$profile/save" XDG_DATA_HOME="$log_dir/$profile/data" \
        XDG_CONFIG_HOME="$log_dir/$profile/config" XDG_CACHE_HOME="$log_dir/$profile/cache" \
        timeout 180 "$@" > "$log_dir/$name.log" 2>&1 || result=$?
    if [[ $result -eq 0 ]] && grep -Eq '^(SCRIPT ERROR:|FAIL )' "$log_dir/$name.log"; then
        result=1
    fi
    if [[ $result -eq 0 ]]; then
        printf 'PASS %s\n' "$name"
    else
        printf 'FAIL %s (exit %s, see %s/%s.log)\n' "$name" "$result" "$log_dir" "$name" >&2
        failures=$((failures + 1))
    fi
    return "$result"
}

godot_headless=(godot --headless --audio-driver Dummy)
godot_display=(godot --audio-driver Dummy --resolution 1280x720)
run import import "${godot_headless[@]}" --import || exit 1

for test in smoke_test intro_test localization_test artist_state_test wallet_offline_test wallet_guard_test wallet_receipt_test final_recovery_test; do
    run "$test" "$test" "${godot_headless[@]}" -s "tests/$test.gd"
done

run wallet_receipt_reload wallet_receipt_test "${godot_headless[@]}" -s tests/wallet_receipt_test.gd -- --reload
run artist_public_privacy public_privacy env ZBW_ARTIST_PHASE=public_privacy \
    "${godot_headless[@]}" -s tests/artist_flow_test.gd

if run stage_06_1 stage_06_1 "${godot_headless[@]}" -s tests/stage_06_1_test.gd; then
    run stage_06_1_restart stage_06_1 env STAGE061_MODE=restart "${godot_headless[@]}" -s tests/stage_06_1_test.gd
fi

run python_unit python_unit python3 -m unittest discover -s tests -p '*test*.py' -v
run wallet_transport wallet_transport python3 tests/wallet_transport_test.py
run computer_payment computer_payment python3 tests/computer_payment_rpc_test.py

if [[ $headless_only == 0 ]]; then
    for phase in functional layout; do
        run "artist_$phase" "$phase" env ZBW_ARTIST_PHASE="$phase" ZBW_ARTIST_RESOLUTION=1280x720 \
            "${godot_display[@]}" -s tests/artist_flow_test.gd
    done
    for test in computer_ui_test visual_check art_visual_probe final_performance; do
        run "$test" "$test" env ZBW_SCREENSHOT_DIR="$log_dir/$test/images" \
            "${godot_display[@]}" -s "tests/$test.gd"
    done
    run art_redesign_test art_redesign_test env ZBW_SCREENSHOT_DIR="$log_dir/art_redesign_test/images" \
        godot --resolution 1280x720 -s tests/art_redesign_test.gd
fi

printf 'Failed runs: %s\n' "$failures"
[[ $failures -eq 0 ]]
