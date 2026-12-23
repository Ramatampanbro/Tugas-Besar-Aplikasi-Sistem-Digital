// -----------------------------------------------------------------------------
// sb_timer.sv : datapath timer MM:SS dalam BCD (hitung mundur)
// Disimpan langsung sebagai digit BCD sehingga tidak perlu pembagi biner->BCD
// (hemat sel standar). Preset dipilih dengan len_sel:
//   00 -> 00:30   01 -> 05:00   10 -> 10:00   11 -> 15:00
// -----------------------------------------------------------------------------
module sb_timer (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       load,           // muat preset (saat IDLE)
  input  logic       dec,            // turunkan 1 detik
  input  logic [1:0] len_sel,        // pilihan durasi game
  output logic [3:0] m_t,            // puluhan menit
  output logic [3:0] m_o,            // satuan menit
  output logic [3:0] s_t,            // puluhan detik (0..5)
  output logic [3:0] s_o,            // satuan detik
  output logic       zero            // waktu = 00:00
);
  logic [3:0] pm_t, pm_o, ps_t;      // nilai preset

  always_comb begin
    case (len_sel)
      2'b00:   begin pm_t = 4'd0; pm_o = 4'd0; ps_t = 4'd3; end  // 00:30
      2'b01:   begin pm_t = 4'd0; pm_o = 4'd5; ps_t = 4'd0; end  // 05:00
      2'b10:   begin pm_t = 4'd1; pm_o = 4'd0; ps_t = 4'd0; end  // 10:00
      default: begin pm_t = 4'd1; pm_o = 4'd5; ps_t = 4'd0; end  // 15:00
    endcase
  end

  assign zero = (m_t == 4'd0) && (m_o == 4'd0) && (s_t == 4'd0) && (s_o == 4'd0);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      m_t <= 4'd0; m_o <= 4'd0; s_t <= 4'd0; s_o <= 4'd0;
    end else if (load) begin
      m_t <= pm_t; m_o <= pm_o; s_t <= ps_t; s_o <= 4'd0;
    end else if (dec && !zero) begin
      // pengurangan BCD berantai: detik satuan -> puluhan -> menit
      if (s_o != 4'd0) s_o <= s_o - 4'd1;
      else begin
        s_o <= 4'd9;
        if (s_t != 4'd0) s_t <= s_t - 4'd1;
        else begin
          s_t <= 4'd5;
          if (m_o != 4'd0) m_o <= m_o - 4'd1;
          else begin
            m_o <= 4'd9;
            m_t <= m_t - 4'd1;       // aman: zero = 0 menjamin m_t > 0 di sini
          end
        end
      end
    end
  end
endmodule
