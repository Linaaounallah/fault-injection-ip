#!/usr/bin/env bash
# Simulate the FIJ IP with GHDL (VHDL-2008). Usage: sim/run_ghdl.sh [-gNAME=VALUE ...]
# Exit code 0 if the testbench prints "RESULTAT : PASS".
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/sim/work"
mkdir -p "$WORK" && cd "$WORK" && rm -f work-obj08.cf
OPTS=(--std=08 -frelaxed --workdir="$WORK")
FILES=(
  "$ROOT/framework/rtl/tp_pkg.vhd"
  "$ROOT/framework/rtl/tp_axil_core.vhd"
  "$ROOT/framework/rtl/tp_axis_reg.vhd"
  "$ROOT/framework/tb/tp_axil_bfm_pkg.vhd"
  "$ROOT/framework/tb/tp_axis_src_bfm.vhd"
  "$ROOT/framework/tb/tp_axis_sink_bfm.vhd"
  "$ROOT/framework/tb/tp_tpf_monitor.vhd"
  "$ROOT/rtl/tp_10_fij.vhd"
  "$ROOT/tb/tb_tp_10_fij.vhd"
)
ghdl -a "${OPTS[@]}" "${FILES[@]}"
ghdl -e "${OPTS[@]}" tb_tp_10_fij
ghdl -r "${OPTS[@]}" tb_tp_10_fij "$@" --ieee-asserts=disable-at-0 | tee "$WORK/tb_tp_10_fij.log"
grep -q "RESULTAT : PASS" "$WORK/tb_tp_10_fij.log"
