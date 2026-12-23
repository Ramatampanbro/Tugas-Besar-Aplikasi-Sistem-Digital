#!/usr/bin/env bash
# collect_results.sh : salin hasil penting dari run LibreLane terbaru ke librelane/results/
# (folder runs/ tidak di-commit karena besar). Jalankan dari folder repo:
#   bash scripts/collect_results.sh            -> run terbaru
#   bash scripts/collect_results.sh RUN_xxx    -> run tertentu
set -euo pipefail
cd "$(dirname "$0")/.."
RUNS=librelane/runs
RUN=${1:-$(ls -1t "$RUNS" | head -1)}
SRC="$RUNS/$RUN"
DST=librelane/results
[ -d "$SRC" ] || { echo "run tidak ditemukan: $SRC"; exit 1; }
mkdir -p "$DST/reports"
echo "Run: $RUN"
cp -v "$SRC"/final/gds/*.gds              "$DST/" 2>/dev/null || echo "  (GDS tidak ditemukan)"
cp -v "$SRC"/final/metrics.json            "$DST/" 2>/dev/null || echo "  (metrics.json tidak ditemukan)"
cp -v "$SRC"/final/metrics.csv             "$DST/" 2>/dev/null || true
cp -v "$SRC"/resolved.json                 "$DST/" 2>/dev/null || true
# laporan Yosys, STA, OpenROAD (nama folder tahap berbeda antar versi, jadi dicari)
find "$SRC" -type f \( -path "*yosys-synthesis*" -name "*.rpt" \
                    -o -path "*stapostpnr*"     -name "*.rpt" \
                    -o -path "*openroad*"       -name "*power*.rpt" \
                    -o -name "*drc*.rpt" -o -name "*lvs*.rpt" -o -name "*antenna*.rpt" \) \
  | while read -r f; do
      rel=${f#"$SRC"/}; out="$DST/reports/${rel//\//__}"
      cp "$f" "$out"; echo "  $rel"
    done
echo "Selesai. Hasil di $DST/"
