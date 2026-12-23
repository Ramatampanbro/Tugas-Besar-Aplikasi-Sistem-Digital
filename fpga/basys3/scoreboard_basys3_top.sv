// -----------------------------------------------------------------------------
// scoreboard_basys3_top.sv : wrapper FPGA untuk Digilent Basys 3 (Artix-7)
// SEMUA hal khusus papan ada di sini: clock 100 MHz, power-on reset,
// polaritas aktif-rendah display, dan pemetaan tombol/saklar.
// Core (src/) tidak diubah sama sekali.
//
//   btnC = start/pause   btnL = poin HOME   btnR = poin AWAY
//   btnD = reset game    btnU = reset sistem
//   sw0  = tampilan (0 timer, 1 skor)       sw1 = mode kurang (koreksi skor)
//   sw3:sw2 = durasi: 00=00:30 01=05:00 10=10:00 11=15:00
//   led0 = timer berjalan, led1 = buzzer, led2 = mode kurang aktif
//   JA1  = output buzzer aktif (opsional, modul buzzer 3.3 V)
// -----------------------------------------------------------------------------
module scoreboard_basys3_top (
  input  logic       clk,            // 100 MHz, pin W5
  input  logic       btnC, btnU, btnL, btnR, btnD,
  input  logic [3:0] sw,
  output logic [6:0] seg,            // aktif rendah
  output logic       dp,             // aktif rendah
  output logic [3:0] an,             // aktif rendah
  output logic [2:0] led,
  output logic       ja1             // buzzer
);
  // power-on reset: nilai awal register (didukung Vivado & Quartus, khusus FPGA,
  // karena itu hanya ada di wrapper, tidak di core)
  /* verilator lint_off PROCASSINIT */
  /* verilator lint_off SYNCASYNCNET */
  // power-on reset + btnU; reset dilepas sinkron setelah 15 siklus
  logic [3:0] por_cnt = 4'd0;
  logic       rst_n;
  always_ff @(posedge clk) begin
    if (btnU)            por_cnt <= 4'd0;
    else if (!(&por_cnt)) por_cnt <= por_cnt + 4'd1;
  end
  assign rst_n = &por_cnt;
  /* verilator lint_on SYNCASYNCNET */
  /* verilator lint_on PROCASSINIT */

  logic [6:0] c_seg;
  logic       c_dp, c_buz, c_run;
  logic [3:0] c_an;

  scoreboard_core #(
    .SCAN_DIV  (100_000),            // 100 MHz -> 1 ms
    .MS_PER_SEC(1000),
    .DB_SAMPLES(8)
  ) u_core (
    .clk      (clk),
    .rst_n    (rst_n),
    .btn_start(btnC),
    .btn_home (btnL),
    .btn_away (btnR),
    .btn_reset(btnD),
    .sw_dec   (sw[1]),
    .sw_view  (sw[0]),
    .len_sel  (sw[3:2]),
    .seg      (c_seg),
    .dp       (c_dp),
    .an       (c_an),
    .buzzer   (c_buz),
    .run_led  (c_run)
  );

  // Basys 3: segmen dan anoda aktif rendah
  assign seg = ~c_seg;
  assign dp  = ~c_dp;
  assign an  = ~c_an;
  assign led = {sw[1], c_buz, c_run};
  assign ja1 = c_buz;
endmodule
