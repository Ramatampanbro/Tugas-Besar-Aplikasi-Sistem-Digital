// -----------------------------------------------------------------------------
// sb_display.sv : multiplexing 4 digit 7-segment + dekoder BCD -> 7-segment
// Setiap pulsa `scan` (1 ms) pindah ke digit berikutnya -> refresh 250 Hz,
// tanpa kedip bagi mata. Output aktif-tinggi dan teregister (bebas glitch);
// wrapper FPGA yang membalik polaritas sesuai papan.
//   seg[0]=a ... seg[6]=g, dp = titik desimal, an[i] = digit i aktif
//   digit 3 (kiri) .. digit 0 (kanan); dp menyala di digit 2 (pemisah MM.SS)
// -----------------------------------------------------------------------------
module sb_display (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       scan,           // pulsa pindah digit (ms_tick)
  input  logic       view,           // 0 = timer MM.SS, 1 = skor HH.AA
  input  logic       blank,          // matikan semua digit (fase kedip)
  input  logic [3:0] t3, t2, t1, t0, // digit timer  (m_t, m_o, s_t, s_o)
  input  logic [3:0] c3, c2, c1, c0, // digit skor   (home_t, home_o, away_t, away_o)
  output logic [6:0] seg,
  output logic       dp,
  output logic [3:0] an
);
  logic [1:0] dsel;                  // digit yang sedang dinyalakan
  logic [3:0] nib;                   // nilai BCD digit terpilih
  logic [6:0] seg_n;                 // pola segmen hasil dekode

  // pilih digit sesuai dsel dan mode tampilan
  always_comb begin
    case (dsel)
      2'd3:    nib = view ? c3 : t3;
      2'd2:    nib = view ? c2 : t2;
      2'd1:    nib = view ? c1 : t1;
      default: nib = view ? c0 : t0;
    endcase
  end

  // dekoder BCD -> 7-segment, urutan bit {g,f,e,d,c,b,a}
  always_comb begin
    case (nib)
      4'd0:    seg_n = 7'b0111111;
      4'd1:    seg_n = 7'b0000110;
      4'd2:    seg_n = 7'b1011011;
      4'd3:    seg_n = 7'b1001111;
      4'd4:    seg_n = 7'b1100110;
      4'd5:    seg_n = 7'b1101101;
      4'd6:    seg_n = 7'b1111101;
      4'd7:    seg_n = 7'b0000111;
      4'd8:    seg_n = 7'b1111111;
      4'd9:    seg_n = 7'b1101111;
      default: seg_n = 7'b1000000;   // tanda '-' untuk nilai bukan BCD
    endcase
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      dsel <= 2'd0;
      seg  <= 7'd0;
      dp   <= 1'b0;
      an   <= 4'd0;
    end else begin
      if (scan) dsel <= dsel + 2'd1;
      if (blank) begin
        seg <= 7'd0; dp <= 1'b0; an <= 4'd0;
      end else begin
        seg <= seg_n;
        dp  <= (dsel == 2'd2);
        an  <= 4'b0001 << dsel;
      end
    end
  end
endmodule
