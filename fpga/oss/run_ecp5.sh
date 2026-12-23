#!/usr/bin/env bash
# run_ecp5.sh : implementasi FPGA secara software (tanpa papan)
# Yosys (sintesis) + nextpnr (place & route + timing) untuk Lattice ECP5 LFE5U-25F.
# Core src/ dipakai apa adanya. Butuh: pip install yowasp-yosys yowasp-nextpnr-ecp5
# Jalankan dari folder repo:  bash fpga/oss/run_ecp5.sh
set -euo pipefail
cd "$(dirname "$0")"
FREQ=${FREQ:-50}                      # target clock (MHz)

yowasp-yosys -q -l yosys.log \
  -p "synth_ecp5 -top scoreboard_core -json sb.json; tee -o stat.txt stat" \
  ../../src/*.sv
yowasp-nextpnr-ecp5 --25k --package CABGA256 --json sb.json --freq "$FREQ" \
  > pnr.log 2>&1

echo "== Resource (nextpnr) =="
grep -E "TRELLIS_COMB|TRELLIS_FF|TRELLIS_IO" pnr.log | grep "/" | tail -3
echo "== Timing =="
grep "Max frequency" pnr.log | tail -1
echo "Laporan lengkap: fpga/oss/stat.txt, fpga/oss/pnr.log"
