// -----------------------------------------------------------------------------
// sb_score.sv : penghitung skor 00..99 dalam BCD, naik/turun, saturasi
// Prioritas: clr > inc > dec. Tidak wrap-around (99 tetap 99, 00 tetap 00).
// -----------------------------------------------------------------------------
module sb_score (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       clr,            // nolkan skor (reset game)
  input  logic       inc,            // tambah 1 poin
  input  logic       dec,            // kurangi 1 poin (koreksi)
  output logic [3:0] tens,           // digit puluhan
  output logic [3:0] ones            // digit satuan
);
  logic at_max, at_min;
  assign at_max = (tens == 4'd9) && (ones == 4'd9);
  assign at_min = (tens == 4'd0) && (ones == 4'd0);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      tens <= 4'd0; ones <= 4'd0;
    end else if (clr) begin
      tens <= 4'd0; ones <= 4'd0;
    end else if (inc && !at_max) begin
      if (ones == 4'd9) begin ones <= 4'd0; tens <= tens + 4'd1; end
      else                    ones <= ones + 4'd1;
    end else if (dec && !at_min) begin
      if (ones == 4'd0) begin ones <= 4'd9; tens <= tens - 4'd1; end
      else                    ones <= ones - 4'd1;
    end
  end
endmodule
