// -----------------------------------------------------------------------------
// scoreboard_de10lite_top.sv : wrapper FPGA untuk Terasic DE10-Lite (MAX 10)
// SEMUA hal khusus papan ada di sini. Core (src/) tidak diubah sama sekali.
//
// DE10-Lite punya 6 display statis (bukan multiplexing), aktif rendah.
// Wrapper menangkap (latch) pola segmen tiap digit saat an[i] aktif, lalu
// menahannya di HEX0..HEX3. HEX4..HEX5 dimatikan.
//
// DE10-Lite hanya punya 2 tombol, jadi pemetaannya:
//   KEY0 = start/pause
//   KEY1 = tombol poin; SW9 = 0 -> HOME, SW9 = 1 -> AWAY
//   SW8  = reset game (naikkan lalu turunkan kembali)
//   SW0  = tampilan (0 timer, 1 skor)    SW1 = mode kurang (koreksi skor)
//   SW3:SW2 = durasi: 00=00:30 01=05:00 10=10:00 11=15:00
//   LEDR0 = timer berjalan, LEDR1 = buzzer, LEDR2 = mode kurang aktif
//   GPIO_BUZZ = output buzzer (opsional, header GPIO)
// -----------------------------------------------------------------------------
module scoreboard_de10lite_top (
  input  logic       MAX10_CLK1_50,  // 50 MHz
  input  logic [1:0] KEY,            // aktif rendah
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [9:0] SW,             // SW[7:4] tidak dipakai
  /* verilator lint_on UNUSEDSIGNAL */
  output logic [7:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,  // {dp,g..a}, aktif rendah
  output logic [9:0] LEDR,
  output logic       GPIO_BUZZ
);
  logic clk;
  assign clk = MAX10_CLK1_50;

  // power-on reset: nilai awal register (didukung Vivado & Quartus, khusus FPGA,
  // karena itu hanya ada di wrapper, tidak di core)
  /* verilator lint_off PROCASSINIT */
  /* verilator lint_off SYNCASYNCNET */
  // power-on reset, dilepas sinkron setelah 15 siklus
  logic [3:0] por_cnt = 4'd0;
  logic       rst_n;
  always_ff @(posedge clk) begin
    if (!(&por_cnt)) por_cnt <= por_cnt + 4'd1;
  end
  assign rst_n = &por_cnt;
  /* verilator lint_on SYNCASYNCNET */
  /* verilator lint_on PROCASSINIT */

  logic [6:0] c_seg;
  logic       c_dp, c_buz, c_run;
  logic [3:0] c_an;

  scoreboard_core #(
    .SCAN_DIV  (50_000),             // 50 MHz -> 1 ms
    .MS_PER_SEC(1000),
    .DB_SAMPLES(8)
  ) u_core (
    .clk      (clk),
    .rst_n    (rst_n),
    .btn_start(~KEY[0]),
    .btn_home (~KEY[1] & ~SW[9]),
    .btn_away (~KEY[1] &  SW[9]),
    .btn_reset(SW[8]),
    .sw_dec   (SW[1]),
    .sw_view  (SW[0]),
    .len_sel  (SW[3:2]),
    .seg      (c_seg),
    .dp       (c_dp),
    .an       (c_an),
    .buzzer   (c_buz),
    .run_led  (c_run)
  );

  // demultiplexer: simpan pola digit i saat an[i] = 1; an = 0 -> semua padam
  logic [7:0] dig [4];
  always_ff @(posedge clk) begin
    if (!rst_n || c_an == 4'b0000) begin
      dig[0] <= 8'h00; dig[1] <= 8'h00; dig[2] <= 8'h00; dig[3] <= 8'h00;
    end else begin
      if (c_an[0]) dig[0] <= {c_dp, c_seg};
      if (c_an[1]) dig[1] <= {c_dp, c_seg};
      if (c_an[2]) dig[2] <= {c_dp, c_seg};
      if (c_an[3]) dig[3] <= {c_dp, c_seg};
    end
  end

  assign HEX0 = ~dig[0];
  assign HEX1 = ~dig[1];
  assign HEX2 = ~dig[2];
  assign HEX3 = ~dig[3];
  assign HEX4 = 8'hFF;               // padam
  assign HEX5 = 8'hFF;               // padam
  assign LEDR = {7'd0, SW[1], c_buz, c_run};
  assign GPIO_BUZZ = c_buz;
endmodule
