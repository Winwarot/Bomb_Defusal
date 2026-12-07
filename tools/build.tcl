# Vivado batch build: vivado -mode batch -source tools/build.tcl  (run from the repo root)
# Produces build/bomb_defusal.bit plus timing and utilisation reports.
set part xc7a100tcsg324-1
file mkdir build

read_verilog [glob src/*.v src/core/*.v src/input/*.v src/puzzles/*.v src/output/*.v]
read_xdc constraints/nexys_a7.xdc

synth_design -top top -part $part -include_dirs src/output
opt_design
place_design
route_design

report_timing_summary -file build/timing_summary.rpt
report_utilization    -file build/utilization.rpt
write_bitstream -force build/bomb_defusal.bit
puts "Bitstream: build/bomb_defusal.bit"
