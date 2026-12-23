// -----------------------------------------------------------------------------
// scoreboard_core.sv : 7-Segment Timer and Scoreboard (Tema 07 HMI)
// Core portabel: tanpa PLL, tanpa primitive vendor, tanpa pemetaan pin.
// RTL yang sama dipakai di FPGA (lewat wrapper) dan di LibreLane (ASIC).
//
// Fungsi:
//   - Timer game MM:SS hitung mundur, preset 00:30 / 05:00 / 10:00 / 15:00
//   - Skor HOME dan AWAY 00..99, tambah / kurang (koreksi), saturasi
//   - Start/pause, reset game, waktu habis -> display berkedip + buzzer
//   - Display 4 digit multiplexing, pilih tampilan timer atau skor
//
// Parameter default untuk clk 50 MHz (target ASIC):
//   SCAN_DIV = 50_000 -> ms_tick 1 kHz; MS_PER_SEC = 1000; DB_SAMPLES = 8 (8 ms)
// -----------------------------------------------------------------------------
module scoreboard_core #(
  parameter int SCAN_DIV   = 50_000, // siklus clk per 1 ms
  parameter int MS_PER_SEC = 1000,   // ms_tick per detik
  parameter int DB_SAMPLES = 8       // sampel debounce (ms)
) (
  input  logic       clk,
  input  logic       rst_n,          // reset asinkron aktif rendah
  // input pengguna (aktif tinggi, asinkron, boleh bouncing)
  input  logic       btn_start,      // start / pause
  input  logic       btn_home,       // poin tim HOME
  input  logic       btn_away,       // poin tim AWAY
  input  logic       btn_reset,      // reset game
  input  logic       sw_dec,         // 1 = tombol poin mengurangi skor
  input  logic       sw_view,        // 0 = tampil timer, 1 = tampil skor
  input  logic [1:0] len_sel,        // durasi game
  // output (aktif tinggi)
  output logic [6:0] seg,            // segmen a..g
  output logic       dp,             // titik desimal
  output logic [3:0] an,             // enable digit
  output logic       buzzer,         // bunyi saat waktu habis (berkedip 1 Hz)
  output logic       run_led         // timer sedang berjalan
);
  // ---------------- sinkronisasi input ----------------
  logic       s_start, s_home, s_away, s_reset, s_dec, s_view;
  logic [1:0] s_len;

  sb_sync2 #(.W(8)) u_sync (
    .clk, .rst_n,
    .d ({btn_start, btn_home, btn_away, btn_reset, sw_dec, sw_view, len_sel}),
    .q ({s_start,   s_home,   s_away,   s_reset,   s_dec,  s_view,  s_len})
  );

  // ---------------- pulsa 1 ms (dipakai bersama) ----------------
  logic ms_tick;
  sb_strobe #(.DIV(SCAN_DIV)) u_strobe (.clk, .rst_n, .tick(ms_tick));

  // ---------------- debounce + deteksi tekan ----------------
  logic p_start, p_home, p_away, p_reset;
  sb_debounce #(.SAMPLES(DB_SAMPLES)) u_db_start (.clk, .rst_n, .sample(ms_tick), .din(s_start), .press(p_start));
  sb_debounce #(.SAMPLES(DB_SAMPLES)) u_db_home  (.clk, .rst_n, .sample(ms_tick), .din(s_home),  .press(p_home));
  sb_debounce #(.SAMPLES(DB_SAMPLES)) u_db_away  (.clk, .rst_n, .sample(ms_tick), .din(s_away),  .press(p_away));
  sb_debounce #(.SAMPLES(DB_SAMPLES)) u_db_reset (.clk, .rst_n, .sample(ms_tick), .din(s_reset), .press(p_reset));

  // ---------------- control path ----------------
  logic load_time, count_en, tick_en, tick_clr, score_en, blink_mode;
  logic time_zero;

  sb_fsm u_fsm (
    .clk, .rst_n,
    .p_start, .p_reset, .time_zero,
    .load_time, .count_en, .tick_en, .tick_clr,
    .score_en, .blink_mode, .run_led
  );

  // ---------------- datapath ----------------
  logic sec_tick, blink_on;
  sb_tick #(.MS_PER_SEC(MS_PER_SEC)) u_tick (
    .clk, .rst_n, .ms_tick, .en(tick_en), .clr(tick_clr),
    .sec_tick, .blink_on
  );

  logic [3:0] m_t, m_o, s_t, s_o;
  sb_timer u_timer (
    .clk, .rst_n,
    .load(load_time), .dec(sec_tick && count_en), .len_sel(s_len),
    .m_t, .m_o, .s_t, .s_o, .zero(time_zero)
  );

  logic [3:0] h_t, h_o, a_t, a_o;
  sb_score u_home (
    .clk, .rst_n, .clr(p_reset),
    .inc(p_home && score_en && !s_dec), .dec(p_home && score_en && s_dec),
    .tens(h_t), .ones(h_o)
  );
  sb_score u_away (
    .clk, .rst_n, .clr(p_reset),
    .inc(p_away && score_en && !s_dec), .dec(p_away && score_en && s_dec),
    .tens(a_t), .ones(a_o)
  );

  // ---------------- tampilan ----------------
  sb_display u_disp (
    .clk, .rst_n, .scan(ms_tick), .view(s_view),
    .blank(blink_mode && !blink_on),
    .t3(m_t), .t2(m_o), .t1(s_t), .t0(s_o),
    .c3(h_t), .c2(h_o), .c1(a_t), .c0(a_o),
    .seg, .dp, .an
  );

  assign buzzer = blink_mode && blink_on;
endmodule
