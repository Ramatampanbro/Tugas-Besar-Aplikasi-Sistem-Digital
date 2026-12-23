// -----------------------------------------------------------------------------
// sb_sync2.sv : sinkronisasi 2 flip-flop untuk input asinkron (tombol/saklar)
// Mencegah metastabilitas sebelum sinyal dipakai oleh logika sinkron di core.
// -----------------------------------------------------------------------------
module sb_sync2 #(
  parameter int W = 1                // lebar bus yang disinkronkan
) (
  input  logic         clk,
  input  logic         rst_n,        // reset asinkron, aktif rendah
  input  logic [W-1:0] d,            // input asinkron dari luar chip
  output logic [W-1:0] q             // output sudah sinkron ke clk
);
  logic [W-1:0] s1;                  // flip-flop tahap pertama

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s1 <= '0;
      q  <= '0;
    end else begin
      s1 <= d;                       // tahap 1: boleh metastabil
      q  <= s1;                      // tahap 2: sudah stabil
    end
  end
endmodule
