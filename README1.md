# 7-Segment Timer and Scoreboard (Tema 07 HMI)

Tugas Besar ACK3DAB3 Aplikasi Sistem Digital. Satu **core portabel** (`src/`) yang dipakai **tanpa diubah** di FPGA (lewat wrapper di `fpga/`) dan di alur ASIC LibreLane (`librelane/`).

Fitur: timer game MM:SS hitung mundur (preset 00:30, 05:00, 10:00, 15:00), skor HOME dan AWAY 00–99 (tambah/kurang, saturasi), start/pause, reset game, waktu habis → display berkedip + buzzer, display 4 digit multiplexing (tampilan timer atau skor).

## Tim Penyusun (Kelompok 11)

| Nama | NIM | Peran |
| --- | --- | --- |
| Ramanda Nur Hidayat | 101032580006 | RTL Designer |
| Alvino Fernodien Tanra | 101032480011 | Verification Engineer |
| M. Ilman Nafian Alvalery | 101032300250 | Physical Designer |

## Ringkasan hasil

| Tahap | Hasil |
| --- | --- |
| Lint Verilator `-Wall` | 0 warning |
| Simulasi (Verilator 5.032) | 10/10 skenario PASS, 28.108 siklus, 0 mismatch |
| Coverage FSM | 4/4 state, 8/8 transisi |
| FPGA ECP5 LFE5U-25F (software) | 244 LUT4, 112 flip-flop, 24 IO, Fmax 163,83 MHz |
| LibreLane sky130A, 50 MHz | DRC 0, LVS bersih, antenna 0 |
| Timing (9 corner) | setup slack terburuk +11,59 ns, hold slack terburuk +0,104 ns |
| Layout | die 135,7 × 146,42 µm, 853 sel standar, utilisasi 53% |

## Struktur repositori

| Folder | Isi | Target |
| --- | --- | --- |
| `src/` | RTL core SystemVerilog (9 file, tanpa kode vendor) | W11–12 |
| `tb/` | Testbench self-checking, golden model Python, vektor uji, log, waveform `.vcd` | W12 |
| `fpga/` | Wrapper + constraint Basys 3 (Vivado) dan DE10-Lite (Quartus), `oss/` uji FPGA software (Yosys + nextpnr), `demo/` foto/video | W12 |
| `librelane/` | `config.json`, `results/` berisi GDS, `metrics.json`, laporan Yosys/STA/OpenROAD | W13 |
| `docs/` | Laporan akhir, slide, analisis log, tabel FPGA vs ASIC | W14–16 |
| `scripts/` | `extract_metrics.py` (angka dari run LibreLane), `collect_results.sh` (salin hasil run ke `librelane/results/`) | W13 |

## 1. Simulasi dan verifikasi (Verification engineer)

Butuh: Python 3 dan Verilator ≥ 5.

```bash
pip install verilator          # cara cepat memasang Verilator (atau lewat apt)
make vectors                    # golden model Python -> tb/vectors/all.vec
make lint VERILATOR=verilator   # lint -Wall, harus tanpa warning
make sim  VERILATOR=verilator   # simulasi + PASS/FAIL + coverage FSM + tb/waves/*.vcd
gtkwave tb/waves/tb_scoreboard_core.vcd   # lihat waveform untuk laporan
```

Kalau memasang Verilator lewat pip, perintahnya `verilator-cli`: `make sim VERILATOR=verilator-cli`.

Hasil yang diharapkan di akhir log: `TEST PASSED`, 10 skenario PASS, 4 state dan 8 transisi FSM tercakup. Log ada di `tb/logs/`.

Cara kerja: `tb/golden/sb_model.py` adalah model referensi yang ditulis dari spesifikasi (cycle-accurate). `gen_vectors.py` menjalankan stimulus ke model dan menyimpan input + output harapan per siklus. `tb/tb_scoreboard_core.sv` memutar vektor itu ke RTL dan membandingkan `seg, dp, an, buzzer, run_led` serta state FSM setiap siklus. Di simulasi, waktu dipercepat: 1 ms = 4 siklus, 1 detik = 40 siklus.

## 2. Uji FPGA (RTL designer)

### Tanpa papan: Yosys + nextpnr (Lattice ECP5)
Implementasi software untuk mendapatkan resource dan Fmax tanpa papan fisik.

```bash
pip install yowasp-yosys yowasp-nextpnr-ecp5   # sekali saja (pakai venv di Ubuntu)
make fpga-oss                                   # hasil: fpga/oss/stat.txt, fpga/oss/pnr.log
```
Nilai Fmax dapat sedikit berbeda antar-run (hasil place & route), jadi pakai angka dari run sendiri.

### Basys 3 (Vivado)
```bash
vivado -mode batch -source fpga/basys3/build.tcl
```
Atau buat proyek GUI: tambahkan semua `src/*.sv` + `fpga/basys3/scoreboard_basys3_top.sv`, constraint `fpga/basys3/basys3.xdc`, part `xc7a35tcpg236-1`. Laporan resource dan timing ada di `fpga/basys3/out/`.

| Kontrol | Fungsi |
| --- | --- |
| btnC | start / pause |
| btnL / btnR | poin HOME / AWAY |
| btnD | reset game |
| btnU | reset sistem |
| sw0 | 0 = tampil timer, 1 = tampil skor |
| sw1 | mode kurang (tombol poin mengurangi skor) |
| sw3:sw2 | durasi 00 = 00:30, 01 = 05:00, 10 = 10:00, 11 = 15:00 |
| led0 / led1 / led2 | timer jalan / buzzer / mode kurang |
| JA1 | buzzer aktif 3.3 V (opsional) |

### DE10-Lite (Quartus Prime Lite)
Buka `fpga/de10lite/scoreboard_de10lite.qpf`, lalu Compile, atau jalankan `quartus_sh --flow compile scoreboard_de10lite` dari folder itu. Program lewat Programmer (USB-Blaster), file `output_files/scoreboard_de10lite.sof`.

| Kontrol | Fungsi |
| --- | --- |
| KEY0 | start / pause |
| KEY1 | tombol poin; SW9 = 0 untuk HOME, SW9 = 1 untuk AWAY |
| SW8 | reset game (naikkan lalu turunkan) |
| SW0, SW1, SW3:SW2 | sama dengan Basys 3 |
| HEX3..HEX0 | display; HEX4, HEX5 padam |
| LEDR0 / LEDR1 / LEDR2 | timer jalan / buzzer / mode kurang |

Fmax: Vivado → `timing_summary.rpt`, Fmax = 1 / (10 ns − WNS). Quartus → TimeQuest "Fmax Summary".

## 3. RTL-to-GDSII dengan LibreLane (Physical designer)

Instal LibreLane mengikuti dokumentasi resmi (Nix disarankan, atau Docker): https://librelane.readthedocs.io

```bash
# di dalam nix-shell LibreLane, dari folder librelane/
librelane --pdk sky130A config.json                       # Sky130
librelane --pdk gf180mcuD config.json                     # opsional: GF180MCU
librelane --pdk ihp-sg13g2 config.json                    # opsional: IHP SG13G2
librelane --pdk sky130A config.json --last-run --flow OpenInKLayout   # buka GDS
# jalur Docker: tambahkan --dockerized setelah kata librelane
```

Setelah run selesai:

```bash
python3 ../scripts/extract_metrics.py runs/<NAMA_RUN>          # tabel ringkas untuk Bab VI
python3 ../scripts/extract_metrics.py runs/<NAMA_RUN> --all    # semua metrik
```

Target signoff: DRC = 0, LVS bersih, antenna bersih, setup dan hold slack ≥ 0 pada 50 MHz (periode 20 ns).

Salin hasil penting dari run terbaru ke `librelane/results/` (folder `runs/` tidak di-commit karena besar):

```bash
make results        # dari folder repo; atau: bash scripts/collect_results.sh RUN_xxx
```

## Checklist minimum (dari PPT)
- [x] Self-checking TB: PASS
- [ ] Demo FPGA pada papan fisik (core sudah bebas kode vendor; resource dan Fmax diukur lewat implementasi software ECP5)
- [x] GDS: DRC 0, LVS bersih
- [x] Timing terpenuhi pada clock target
- [x] Sel, timing, daya, area dianalisis

## Pernyataan penggunaan AI

Dalam pengerjaan proyek ini kami menggunakan asisten AI Claude (Anthropic) untuk membantu menyusun dan meninjau kode RTL SystemVerilog, testbench, dan golden model Python, menyusun perintah dan skrip pengujian di WSL, menafsirkan log alat, serta menyusun dokumentasi. Hasil yang dilaporkan diperoleh dari menjalankan sendiri alat-alat tersebut.
