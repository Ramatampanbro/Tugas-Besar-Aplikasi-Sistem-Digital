// -----------------------------------------------------------------------------
// sb_fsm.sv : control path (FSM Moore, enum 4 state)
//
//   S_IDLE   : siap main; timer mengikuti preset len_sel, skor boleh diubah
//   S_RUN    : timer menghitung mundur setiap 1 detik
//   S_PAUSE  : timer berhenti, sisa waktu dipertahankan
//   S_TIMEUP : waktu habis (00:00); display berkedip, buzzer bunyi, skor terkunci
//
// Prioritas: p_reset > time_zero > p_start
// -----------------------------------------------------------------------------
module sb_fsm (
  input  logic clk,
  input  logic rst_n,
  input  logic p_start,              // pulsa tombol start/pause
  input  logic p_reset,              // pulsa tombol reset game
  input  logic time_zero,            // timer sudah 00:00
  output logic load_time,            // muat preset ke timer
  output logic count_en,             // izinkan timer turun 1 detik
  output logic tick_en,              // prescaler detik berjalan
  output logic tick_clr,             // nolkan prescaler detik
  output logic score_en,             // izinkan perubahan skor
  output logic blink_mode,           // mode kedip (waktu habis)
  output logic run_led               // indikator timer berjalan
);
  typedef enum logic [1:0] {
    S_IDLE   = 2'd0,
    S_RUN    = 2'd1,
    S_PAUSE  = 2'd2,
    S_TIMEUP = 2'd3
  } state_t;

  state_t state, state_n;

  // register state
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) state <= S_IDLE;
    else        state <= state_n;
  end

  // logika next-state (kombinasional, tanpa latch: default = state)
  always_comb begin
    state_n = state;
    if (p_reset) begin
      state_n = S_IDLE;                          // reset game dari state mana pun
    end else begin
      case (state)
        S_IDLE:   if (p_start)   state_n = S_RUN;
        S_RUN:    if (time_zero) state_n = S_TIMEUP;
                  else if (p_start) state_n = S_PAUSE;
        S_PAUSE:  if (p_start)   state_n = S_RUN;
        S_TIMEUP: state_n = S_TIMEUP;            // hanya keluar lewat reset
        default:  state_n = S_IDLE;
      endcase
    end
  end

  // output Moore: hanya bergantung pada state
  assign load_time  = (state == S_IDLE);
  assign count_en   = (state == S_RUN);
  assign tick_en    = (state == S_RUN) || (state == S_TIMEUP);
  assign tick_clr   = (state == S_IDLE);
  assign score_en   = (state != S_TIMEUP);
  assign blink_mode = (state == S_TIMEUP);
  assign run_led    = (state == S_RUN);
endmodule
