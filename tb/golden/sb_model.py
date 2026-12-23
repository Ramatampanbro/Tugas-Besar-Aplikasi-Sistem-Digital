"""
sb_model.py : golden model (referensi) untuk scoreboard_core.

Model ini ditulis langsung dari spesifikasi, cycle-accurate: setiap panggilan
step() = satu tepi naik clock. Semua register dihitung dari nilai SEBELUM tepi
(seperti non-blocking assignment), lalu diperbarui bersamaan.

Output yang dibandingkan testbench setiap siklus:
    seg[6:0], dp, an[3:0], buzzer, run_led
"""

IDLE, RUN, PAUSE, TIMEUP = 0, 1, 2, 3
STATE_NAME = {IDLE: "S_IDLE", RUN: "S_RUN", PAUSE: "S_PAUSE", TIMEUP: "S_TIMEUP"}

# pola 7-segment {g,f,e,d,c,b,a}, aktif tinggi
SEG = [0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F]

# preset durasi (menit puluhan, menit satuan, detik puluhan)
PRESET = {0: (0, 0, 3), 1: (0, 5, 0), 2: (1, 0, 0), 3: (1, 5, 0)}


class Debounce:
    def __init__(self, samples):
        self.samples = samples
        self.reset()

    def reset(self):
        self.level = 0
        self.cnt = 0
        self.press = 0

    def next(self, sample, din):
        """Hitung nilai register berikutnya (belum diterapkan)."""
        flip = sample and din != self.level and self.cnt == self.samples - 1
        level, cnt = self.level, self.cnt
        if sample:
            if din == self.level:
                cnt = 0
            elif self.cnt == self.samples - 1:
                level, cnt = din, 0
            else:
                cnt = self.cnt + 1
        return level, cnt, int(flip and din == 1)


class ScoreboardModel:
    def __init__(self, scan_div=50_000, ms_per_sec=1000, db_samples=8):
        self.scan_div = scan_div
        self.ms_per_sec = ms_per_sec
        self.db_samples = db_samples
        self.db = {k: Debounce(db_samples) for k in ("start", "home", "away", "reset")}
        self.reset()

    # ------------------------------------------------------------------
    def reset(self):
        self.sync1 = {k: 0 for k in ("start", "home", "away", "reset", "dec", "view", "len")}
        self.sync2 = dict(self.sync1)
        self.strobe = 0
        for d in self.db.values():
            d.reset()
        self.state = IDLE
        self.sec_cnt = 0
        self.time = [0, 0, 0, 0]            # m_t, m_o, s_t, s_o
        self.home = [0, 0]                  # tens, ones
        self.away = [0, 0]
        self.dsel = 0
        self.seg, self.dp, self.an = 0, 0, 0

    # ---------------- sinyal kombinasional dari register ----------------
    def ms_tick(self):
        return self.strobe == self.scan_div - 1

    def blink_on(self):
        return self.sec_cnt < self.ms_per_sec // 2

    def time_zero(self):
        return self.time == [0, 0, 0, 0]

    def outputs(self):
        buzzer = int(self.state == TIMEUP and self.blink_on())
        run_led = int(self.state == RUN)
        return self.seg, self.dp, self.an, buzzer, run_led

    # ---------------- fungsi bantu datapath ----------------
    @staticmethod
    def _timer_dec(t):
        m_t, m_o, s_t, s_o = t
        if s_o:
            return [m_t, m_o, s_t, s_o - 1]
        if s_t:
            return [m_t, m_o, s_t - 1, 9]
        if m_o:
            return [m_t, m_o - 1, 5, 9]
        return [m_t - 1, 9, 5, 9]

    @staticmethod
    def _score_next(s, clr, inc, dec):
        t, o = s
        if clr:
            return [0, 0]
        if inc and not (t == 9 and o == 9):
            return [t + 1, 0] if o == 9 else [t, o + 1]
        if dec and not (t == 0 and o == 0):
            return [t - 1, 9] if o == 0 else [t, o - 1]
        return [t, o]

    # ---------------- satu tepi clock ----------------
    def step(self, inp):
        """inp: dict start, home, away, reset, dec, view, len (0..3)."""
        ms = self.ms_tick()
        st = self.state
        p = {k: self.db[k].press for k in self.db}

        # FSM (Moore) - sinyal kontrol dari state saat ini
        load_time = st == IDLE
        count_en = st == RUN
        tick_en = st in (RUN, TIMEUP)
        tick_clr = st == IDLE
        score_en = st != TIMEUP
        blink_mode = st == TIMEUP

        # next state
        if p["reset"]:
            st_n = IDLE
        elif st == IDLE:
            st_n = RUN if p["start"] else IDLE
        elif st == RUN:
            st_n = TIMEUP if self.time_zero() else (PAUSE if p["start"] else RUN)
        elif st == PAUSE:
            st_n = RUN if p["start"] else PAUSE
        else:
            st_n = TIMEUP

        # prescaler detik
        sec_last = self.sec_cnt == self.ms_per_sec - 1
        sec_tick = tick_en and ms and sec_last
        if tick_clr:
            sec_n = 0
        elif tick_en and ms:
            sec_n = 0 if sec_last else self.sec_cnt + 1
        else:
            sec_n = self.sec_cnt

        # timer
        if load_time:
            m_t, m_o, s_t = PRESET[self.sync2["len"]]
            time_n = [m_t, m_o, s_t, 0]
        elif sec_tick and count_en and not self.time_zero():
            time_n = self._timer_dec(self.time)
        else:
            time_n = list(self.time)

        # skor
        dec_mode = self.sync2["dec"]
        home_n = self._score_next(self.home, p["reset"],
                                  p["home"] and score_en and not dec_mode,
                                  p["home"] and score_en and dec_mode)
        away_n = self._score_next(self.away, p["reset"],
                                  p["away"] and score_en and not dec_mode,
                                  p["away"] and score_en and dec_mode)

        # display (register output)
        blank = blink_mode and not self.blink_on()
        if self.sync2["view"]:
            digits = [self.away[1], self.away[0], self.home[1], self.home[0]]
        else:
            digits = [self.time[3], self.time[2], self.time[1], self.time[0]]
        nib = digits[self.dsel]
        if blank:
            seg_n, dp_n, an_n = 0, 0, 0
        else:
            seg_n = SEG[nib] if nib <= 9 else 0x40
            dp_n = int(self.dsel == 2)
            an_n = 1 << self.dsel
        dsel_n = (self.dsel + 1) & 3 if ms else self.dsel

        # debounce (memakai input yang sudah sinkron, sync2)
        db_n = {k: self.db[k].next(ms, self.sync2[k]) for k in self.db}

        # strobe 1 ms
        strobe_n = 0 if ms else self.strobe + 1

        # sinkronizer 2 FF
        sync2_n = dict(self.sync1)
        sync1_n = dict(inp)

        # ---------- terapkan semua register bersamaan ----------
        self.state = st_n
        self.sec_cnt = sec_n
        self.time = time_n
        self.home, self.away = home_n, away_n
        self.seg, self.dp, self.an = seg_n, dp_n, an_n
        self.dsel = dsel_n
        for k, (lv, cn, pr) in db_n.items():
            self.db[k].level, self.db[k].cnt, self.db[k].press = lv, cn, pr
        self.strobe = strobe_n
        self.sync1, self.sync2 = sync1_n, sync2_n
        return self.outputs()
