#!/usr/bin/env bash
# Run every testbench with Icarus Verilog. Usage (from the repo root):
#   bash sim/run_all.sh            # unit tests + system test
#   bash sim/run_all.sh screens    # also render the VGA screens to sim/out/*.ppm (~1.5 min)
set -e
cd "$(dirname "$0")/.."
mkdir -p sim/out

SRC=$(find src -name "*.v" | sort)
run() {  # name, files...
    local name=$1; shift
    iverilog -g2005 -DSIM -I src/output -o sim/out/$name.vvp "$@"
    vvp -n sim/out/$name.vvp | grep -v -E "VCD info|\\\$finish" | tee sim/out/$name.log
}

run tb_picker      sim/tb_picker.v      src/core/scenario_picker.v
run tb_wires       sim/tb_wires.v       src/puzzles/wires.v src/puzzles/wire_rules.v
run tb_button_game sim/tb_button_game.v src/puzzles/button_game.v
run tb_simon       sim/tb_simon.v       src/puzzles/simon.v
run tb_timer       sim/tb_timer.v       src/core/timer.v
run tb_top         sim/tb_top.v         $SRC
run tb_start       sim/tb_start.v       $SRC

if [ "$1" = "screens" ]; then
    run tb_screens sim/tb_screens.v src/output/vga_output.v src/output/screen_drawer.v \
                   src/output/text_rom.v src/output/font_rom.v
fi

echo "---- summary ----"
grep -h -E "PASS|FAIL" sim/out/tb_*.log
