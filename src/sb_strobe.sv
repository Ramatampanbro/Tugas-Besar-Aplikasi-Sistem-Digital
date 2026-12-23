// -----------------------------------------------------------------------------
// sb_strobe.sv : pembagi clock -> pulsa enable 1 ms (ms_tick)
// ms_tick bernilai 1 selama satu siklus clk setiap DIV siklus.
// Tidak membuat clock baru (tanpa PLL / clock gating) agar portabel FPGA-ASIC.
// -----------------------------------------------------------------------------
module sb_strobe #(
  parameter int DIV = 50_000         // siklus clk per 1 ms (50 MHz -> 50_000)
) (
  input  logic clk,
  input  logic rst_n,
  output logic tick                  // pulsa 1 siklus setiap DIV siklus
);
  localparam int            CW   = (DIV > 1) ? $clog2(DIV) : 1;
  localparam logic [CW-1:0] LAST = CW'(DIV - 1);

  logic [CW-1:0] cnt;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)            cnt <= '0;
    else if (cnt == LAST)  cnt <= '0;          // kembali ke 0 setelah DIV siklus
    else                   cnt <= cnt + 1'b1;
  end

  assign tick = (cnt == LAST);
endmodule
