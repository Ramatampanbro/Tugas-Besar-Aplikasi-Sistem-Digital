# build.tcl : build non-proyek Vivado untuk Basys 3
# Jalankan dari folder repo:  vivado -mode batch -source fpga/basys3/build.tcl
set part   xc7a35tcpg236-1
set outdir fpga/basys3/out
file mkdir $outdir

read_verilog -sv [glob src/*.sv]
read_verilog -sv fpga/basys3/scoreboard_basys3_top.sv
read_xdc fpga/basys3/basys3.xdc

synth_design -top scoreboard_basys3_top -part $part
opt_design
place_design
route_design

# laporan untuk Bab VI: resource dan timing (Fmax = 1 / (10 ns - WNS))
report_utilization    -file $outdir/utilization.rpt
report_utilization    -hierarchical -file $outdir/utilization_hier.rpt
report_timing_summary -file $outdir/timing_summary.rpt
report_timing -max_paths 5 -file $outdir/critical_paths.rpt
report_power          -file $outdir/power.rpt

write_bitstream -force $outdir/scoreboard_basys3.bit
