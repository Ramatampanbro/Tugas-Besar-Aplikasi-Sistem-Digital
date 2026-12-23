#!/usr/bin/env python3
"""
gen_vectors.py : membangkitkan vektor uji untuk tb_scoreboard_core.sv.

Stimulus (urutan tekan tombol, saklar, tunggu) dijalankan ke golden model
sb_model.py; setiap siklus clock ditulis satu baris:

    <input hex 2 digit> <output harapan hex 4 digit> <state harapan 0..3>

    input  = {btn_start, btn_home, btn_away, btn_reset, sw_dec, sw_view, len_sel[1:0]}
    output = {seg[6:0], dp, an[3:0], buzzer, run_led}

Baris khusus:  "@ <nama skenario>"  awal skenario
               "R"                  reset hardware (rst_n = 0 selama 2 siklus)
               "# ..."              komentar

Parameter waktu harus sama dengan parameter DUT di testbench.
Pemakaian:  python3 tb/golden/gen_vectors.py [--seed 7] [--random-ops 400]
"""
import argparse
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sb_model import ScoreboardModel, STATE_NAME  # noqa: E402

# parameter DUT dalam simulasi (dipercepat): 1 ms = 4 siklus, 1 detik = 10 ms
SCAN_DIV, MS_PER_SEC, DB_SAMPLES = 4, 10, 3
MS = SCAN_DIV                       # siklus per ms
SEC = SCAN_DIV * MS_PER_SEC         # siklus per detik


class Stim:
    def __init__(self, out):
        self.out = out
        self.m = ScoreboardModel(SCAN_DIV, MS_PER_SEC, DB_SAMPLES)
        self.inp = dict(start=0, home=0, away=0, reset=0, dec=0, view=0, len=0)
        self.cycles = 0

    # ---------- primitif ----------
    def scenario(self, name):
        self.out.append(f"@ {name}")

    def hw_reset(self):
        self.out.append("R")
        self.m.reset()
        self.inp = dict(start=0, home=0, away=0, reset=0, dec=0, view=0, len=0)

    def comment(self, text):
        self.out.append(f"# {text}")

    def cycle(self, n=1):
        for _ in range(n):
            i = self.inp
            vin = (i["start"] << 7 | i["home"] << 6 | i["away"] << 5 | i["reset"] << 4 |
                   i["dec"] << 3 | i["view"] << 2 | i["len"])
            seg, dp, an, buz, run = self.m.step(dict(i))
            vexp = seg << 7 | dp << 6 | an << 2 | buz << 1 | run
            self.out.append(f"{vin:02x} {vexp:04x} {self.m.state}")
            self.cycles += 1

    # ---------- aksi pengguna ----------
    def press(self, btn, hold_ms=DB_SAMPLES + 2, release_ms=DB_SAMPLES + 2):
        self.inp[btn] = 1
        self.cycle(hold_ms * MS)
        self.inp[btn] = 0
        self.cycle(release_ms * MS)

    def bouncy_press(self, btn, rng):
        """Tekan dengan pantulan di awal dan akhir: harus terhitung sekali."""
        for _ in range(3):
            self.inp[btn] = 1
            self.cycle(rng.randint(1, MS - 1))
            self.inp[btn] = 0
            self.cycle(rng.randint(1, MS - 1))
        self.inp[btn] = 1
        self.cycle((DB_SAMPLES + 2) * MS)
        for _ in range(3):
            self.inp[btn] = 0
            self.cycle(rng.randint(1, MS - 1))
            self.inp[btn] = 1
            self.cycle(rng.randint(1, MS - 1))
        self.inp[btn] = 0
        self.cycle((DB_SAMPLES + 2) * MS)

    def glitch(self, btn, rng):
        """Pulsa sangat pendek (< 1 ms): harus diabaikan debouncer."""
        self.inp[btn] = 1
        self.cycle(rng.randint(1, MS - 1))
        self.inp[btn] = 0
        self.cycle(2 * MS)

    def set(self, **kw):
        self.inp.update(kw)
        self.cycle(4 * MS)          # tunggu sinkronisasi + beberapa scan

    def wait_sec(self, s):
        self.cycle(int(s * SEC))

    def state(self):
        return STATE_NAME[self.m.state]


def build(seed, random_ops):
    out = []
    s = Stim(out)
    rng = random.Random(seed)

    # 1 -------------------------------------------------------------
    s.scenario("01_reset_idle_preview")
    s.hw_reset()
    s.cycle(2 * MS)
    for ln in (0, 1, 2, 3, 0):
        s.set(len=ln)
        s.cycle(2 * MS)
    s.set(view=1)
    s.set(view=0)

    # 2 -------------------------------------------------------------
    s.scenario("02_start_pause_resume_reset")
    s.hw_reset()
    s.set(len=0)                      # 00:30
    s.press("start")                  # IDLE -> RUN
    s.wait_sec(3)
    s.press("start")                  # RUN -> PAUSE
    s.wait_sec(2)                     # waktu harus diam
    s.press("start")                  # PAUSE -> RUN
    s.wait_sec(2.5)
    s.press("reset")                  # RUN -> IDLE
    s.wait_sec(1)

    # 3 -------------------------------------------------------------
    s.scenario("03_pause_then_reset")
    s.hw_reset()
    s.set(len=1)                      # 05:00
    s.press("start")
    s.wait_sec(1.5)
    s.press("start")                  # RUN -> PAUSE
    s.wait_sec(1)
    s.press("reset")                  # PAUSE -> IDLE
    s.wait_sec(1)

    # 4 -------------------------------------------------------------
    s.scenario("04_score_up_down")
    s.hw_reset()
    s.set(view=1)
    for _ in range(3):
        s.press("home")
    for _ in range(2):
        s.press("away")
    s.set(dec=1)
    s.press("home")                   # 03 -> 02
    for _ in range(3):
        s.press("away")               # 02 -> 00, saturasi di 00
    s.set(dec=0)
    s.press("away")

    # 5 -------------------------------------------------------------
    s.scenario("05_score_saturation_99")
    s.hw_reset()
    s.set(view=1)
    for _ in range(101):
        s.press("home", hold_ms=DB_SAMPLES + 1, release_ms=DB_SAMPLES + 1)
    s.cycle(4 * MS)

    # 6 -------------------------------------------------------------
    s.scenario("06_time_up_blink_buzzer_lock")
    s.hw_reset()
    s.set(len=0)
    s.press("home")
    s.press("start")
    s.wait_sec(31)                    # 00:30 habis -> TIMEUP
    s.press("home")                   # diabaikan: skor terkunci
    s.press("start")                  # diabaikan di TIMEUP
    s.set(view=1)
    s.wait_sec(1.5)
    s.press("reset")                  # TIMEUP -> IDLE
    s.wait_sec(1)

    # 7 -------------------------------------------------------------
    s.scenario("07_reset_in_idle_clears_score")
    s.hw_reset()
    s.set(view=1)
    s.press("home")
    s.press("away")
    s.press("away")
    s.press("reset")                  # IDLE -> IDLE, skor 00-00
    s.cycle(4 * MS)

    # 8 -------------------------------------------------------------
    s.scenario("08_debounce_glitch_and_bounce")
    s.hw_reset()
    s.set(view=1)
    for _ in range(6):
        s.glitch(rng.choice(["home", "away", "start", "reset"]), rng)
    s.bouncy_press("home", rng)       # tepat +1
    s.bouncy_press("away", rng)       # tepat +1
    s.bouncy_press("start", rng)      # tepat satu kali start
    s.wait_sec(1)

    # 9 -------------------------------------------------------------
    s.scenario("09_bcd_borrow_minutes")
    s.hw_reset()
    s.set(len=2)                      # 10:00 -> 09:59 (pinjam puluhan menit)
    s.press("start")
    s.wait_sec(2)
    s.press("reset")
    s.set(len=1)                      # 05:00 -> lewati batas menit
    s.press("start")
    s.wait_sec(62)
    s.press("start")
    s.wait_sec(0.5)

    # 10 ------------------------------------------------------------
    s.scenario("10_random_ops")
    s.hw_reset()
    for _ in range(random_ops):
        op = rng.choices(
            ["start", "home", "away", "reset", "dec", "view", "len", "wait", "glitch"],
            weights=[3, 4, 4, 1, 1, 2, 1, 3, 1])[0]
        if op in ("start", "home", "away", "reset"):
            s.press(op, hold_ms=rng.randint(DB_SAMPLES + 1, DB_SAMPLES + 6),
                    release_ms=rng.randint(DB_SAMPLES + 1, DB_SAMPLES + 6))
        elif op == "dec":
            s.set(dec=1 - s.inp["dec"])
        elif op == "view":
            s.set(view=1 - s.inp["view"])
        elif op == "len":
            s.set(len=rng.randint(0, 3))
        elif op == "wait":
            s.cycle(rng.randint(1, 3 * SEC))
        else:
            s.glitch(rng.choice(["home", "away", "start", "reset"]), rng)
    # paksa ke TIMEUP agar random juga melewati waktu habis
    s.press("reset")
    s.set(len=0)
    s.press("start")
    s.wait_sec(31)
    s.press("reset")
    return out, s.cycles


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--random-ops", type=int, default=400)
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "vectors", "all.vec"))
    a = ap.parse_args()
    lines, cycles = build(a.seed, a.random_ops)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, "w") as f:
        f.write(f"# scoreboard_core vectors seed={a.seed} SCAN_DIV={SCAN_DIV} "
                f"MS_PER_SEC={MS_PER_SEC} DB_SAMPLES={DB_SAMPLES}\n")
        f.write("\n".join(lines) + "\n")
    print(f"wrote {a.out}: {cycles} cycles, {sum(1 for l in lines if l.startswith('@'))} scenarios")


if __name__ == "__main__":
    main()
