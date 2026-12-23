// -----------------------------------------------------------------------------
// sb_tick.sv : prescaler detik (menghitung ms_tick) + sinyal kedip 1 Hz
// sec_tick = pulsa 1 siklus tiap MS_PER_SEC ms selama en = 1.
// Saat pause (en = 0) nilai hitungan ditahan agar sisa detik tetap akurat.
// -----------------------------------------------------------------------------
module sb_tick #(
  parameter int MS_PER_SEC = 1000    // jumlah ms_tick per detik
) (
  input  logic clk,
  input  logic rst_n,
  input  logic ms_tick,              // pulsa 1 ms dari sb_strobe
  input  logic en,                   // prescaler berjalan
  input  logic clr,                  // nolkan prescaler
  output logic sec_tick,             // pulsa 1 detik
  output logic blink_on              // 1 pada setengah detik pertama
);
  localparam int            CW   = $clog2(MS_PER_SEC);
  localparam logic [CW-1:0] LAST = CW'(MS_PER_SEC - 1);
  localparam logic [CW-1:0] HALF = CW'(MS_PER_SEC / 2);

  logic [CW-1:0] cnt;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)              cnt <= '0;
    else if (clr)            cnt <= '0;
    else if (en && ms_tick)  cnt <= (cnt == LAST) ? '0 : cnt + 1'b1;
  end

  assign sec_tick = en && ms_tick && (cnt == LAST);
  assign blink_on = (cnt < HALF);
endmodule
