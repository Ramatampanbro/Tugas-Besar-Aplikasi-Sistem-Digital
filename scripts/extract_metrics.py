#!/usr/bin/env python3
"""
extract_metrics.py : ambil angka penting dari run LibreLane untuk Bab VI.

Membaca <run>/final/metrics.json (atau metrics.csv) lalu mencetak tabel
Markdown: sel, area, timing, daya, dimensi, wirelength, DRC, LVS, antenna.
Nama metrik dicari dengan pola, jadi tetap jalan walau versi LibreLane berbeda.

Pemakaian:
    python3 scripts/extract_metrics.py librelane/runs/<NAMA_RUN>
    python3 scripts/extract_metrics.py librelane/runs/<NAMA_RUN> --all   # semua metrik
"""
import csv
import json
import os
import re
import sys

GROUPS = [
    ("Jumlah instance sel", [r"^design__instance__count$"]),
    ("Jumlah sel standar (tanpa fill/tap)", [r"^design__instance__count__stdcell$"]),
    ("Luas sel (um^2)", [r"^design__instance__area$", r"^design__instance__area__stdcell$"]),
    ("Utilisasi core", [r"^design__instance__utilization$"]),
    ("Die bbox (um)", [r"^design__die__bbox$", r"^design__die__area$"]),
    ("Core bbox (um)", [r"^design__core__bbox$", r"^design__core__area$"]),
    ("Setup WNS terburuk (ns)", [r"^timing__setup__ws$"]),
    ("Setup TNS (ns)", [r"^timing__setup__tns$"]),
    ("Hold WNS terburuk (ns)", [r"^timing__hold__ws$"]),
    ("Pelanggaran setup", [r"^timing__setup_vio__count$"]),
    ("Pelanggaran hold", [r"^timing__hold_vio__count$"]),
    ("Daya total (W)", [r"^power__total$"]),
    ("Daya internal (W)", [r"^power__internal__total$"]),
    ("Daya switching (W)", [r"^power__switching__total$"]),
    ("Daya leakage (W)", [r"^power__leakage__total$"]),
    ("Wirelength (um)", [r"^route__wirelength$"]),
    ("DRC Magic", [r"^magic__drc_error__count$"]),
    ("DRC KLayout", [r"^klayout__drc_error__count$"]),
    ("Error LVS", [r"^design__lvs_error__count$"]),
    ("Net pelanggar antenna", [r"^antenna__violating__nets$", r"antenna.*violating.*net"]),
]


def load(run):
    for name in ("metrics.json", "metrics.csv"):
        p = os.path.join(run, "final", name)
        if os.path.exists(p):
            if name.endswith(".json"):
                return json.load(open(p)), p
            with open(p) as f:
                rows = list(csv.reader(f))
            return ({r[0]: r[1] for r in rows if len(r) >= 2}, p)
    sys.exit(f"metrics.json/metrics.csv tidak ditemukan di {run}/final")


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    run = sys.argv[1]
    m, path = load(run)
    print(f"Sumber: {path}\n")
    if "--all" in sys.argv:
        for k in sorted(m):
            print(f"{k} = {m[k]}")
        return
    print("| Besaran | Metrik | Nilai |")
    print("| --- | --- | --- |")
    for label, pats in GROUPS:
        hit = None
        for pat in pats:
            for k in m:
                if re.search(pat, k):
                    hit = k
                    break
            if hit:
                break
        print(f"| {label} | {hit or '-'} | {m.get(hit, 'tidak ada') if hit else 'tidak ada'} |")
    print("\nTip: jalankan dengan --all untuk melihat metrik per corner (nom/min/max).")


if __name__ == "__main__":
    main()
