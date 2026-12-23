# Makefile : alur verifikasi scoreboard_core
#   make vectors  -> bangkitkan vektor dari golden model Python
#   make lint     -> Verilator lint (-Wall)
#   make sim      -> simulasi Verilator + cek PASS/FAIL + waveform .vcd
#   make sim-iverilog -> simulasi alternatif dengan Icarus Verilog (iverilog -g2012)
#   make synth    -> sintesis Yosys generik (statistik sel awal)
#   make fpga-oss -> implementasi FPGA software (Yosys + nextpnr, ECP5) : resource + Fmax
#   make results  -> salin GDS, metrics.json, laporan dari run LibreLane terbaru

RTL := src/sb_sync2.sv src/sb_strobe.sv src/sb_debounce.sv src/sb_fsm.sv \
       src/sb_tick.sv src/sb_timer.sv src/sb_score.sv src/sb_display.sv \
       src/scoreboard_core.sv
TB  := tb/tb_scoreboard_core.sv
VEC := tb/vectors/all.vec
VERILATOR ?= verilator
YOSYS ?= yosys
SEED ?= 7

.PHONY: all vectors lint sim sim-iverilog synth synth-hier fpga-oss results clean
all: lint sim

vectors: $(VEC)
$(VEC): tb/golden/sb_model.py tb/golden/gen_vectors.py
	python3 tb/golden/gen_vectors.py --seed $(SEED) --out $(VEC)

lint:
	$(VERILATOR) --lint-only -Wall -sv $(RTL) --top-module scoreboard_core

sim: $(VEC)
	mkdir -p build tb/waves tb/logs
	$(VERILATOR) --binary --timing --trace -sv -Wno-fatal -j 0 --timescale 1ns/1ps \
	  --top-module tb_scoreboard_core -Mdir build/obj_tb $(RTL) $(TB) -o tb_sim
	./build/obj_tb/tb_sim +VEC=$(VEC) +WAVES | tee tb/logs/sim_verilator.log
	@grep -q "TEST PASSED" tb/logs/sim_verilator.log

sim-iverilog: $(VEC)
	mkdir -p build tb/waves tb/logs
	iverilog -g2012 -o build/tb_iv.vvp $(RTL) $(TB)
	vvp build/tb_iv.vvp +VEC=$(VEC) +WAVES | tee tb/logs/sim_iverilog.log

synth:
	mkdir -p build
	$(YOSYS) -q -p "read_verilog -sv $(RTL); synth -top scoreboard_core -flatten; abc -g AND,NAND,OR,NOR,XOR,XNOR,MUX; opt_clean; tee -o build/yosys_generic_stat.txt stat" \
	  > build/yosys_generic.log

synth-hier:
	mkdir -p build
	$(YOSYS) -q -p "read_verilog -sv $(RTL); synth -top scoreboard_core; abc -g AND,NAND,OR,NOR,XOR,XNOR,MUX; opt_clean; tee -o build/yosys_hier_stat.txt stat" \
	  > build/yosys_hier.log

fpga-oss:
	bash fpga/oss/run_ecp5.sh

results:
	bash scripts/collect_results.sh

clean:
	rm -rf build tb/waves/*.vcd
