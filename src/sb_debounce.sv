// -----------------------------------------------------------------------------
// sb_debounce.sv : debouncer berbasis sampling + detektor tepi naik
// Tombol disampling setiap pulsa `sample` (1 ms). Level baru diterima setelah
// SAMPLES sampel berturut-turut berbeda dari level lama (default 8 ms).
// Output `press` = pulsa 1 siklus clk saat tombol dinyatakan baru ditekan.
// Satu prescaler 1 ms dipakai bersama oleh semua tombol (hemat flip-flop).
// -----------------------------------------------------------------------------
module sb_debounce #(
  parameter int SAMPLES = 8          // jumlah sampel stabil (>= 2)
) (
  input  logic clk,
  input  logic rst_n,
  input  logic sample,               // enable sampling (ms_tick)
  input  logic din,                  // tombol yang sudah disinkronkan
  output logic press                 // pulsa 1 siklus saat tekan bersih
);
  localparam int            CW   = (SAMPLES > 1) ? $clog2(SAMPLES) : 1;
  localparam logic [CW-1:0] LAST = CW'(SAMPLES - 1);

  logic          level;              // level tombol setelah debounce
  logic [CW-1:0] cnt;                // jumlah sampel berbeda berturut-turut
  logic          flip;               // level akan berubah pada siklus ini

  assign flip = sample && (din != level) && (cnt == LAST);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      level <= 1'b0;
      cnt   <= '0;
      press <= 1'b0;
    end else begin
      press <= flip && din;          // hanya transisi 0 -> 1 yang dihitung
      if (sample) begin
        if (din == level)      cnt <= '0;              // bouncing: mulai ulang
        else if (cnt == LAST) begin
          level <= din;                                // perubahan diterima
          cnt   <= '0;
        end
        else                   cnt <= cnt + 1'b1;
      end
    end
  end
endmodule
