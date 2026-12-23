// -----------------------------------------------------------------------------
// tb_scoreboard_core.sv : self-checking testbench untuk scoreboard_core
//
// - Membaca vektor dari golden model Python (tb/vectors/all.vec)
// - Setiap siklus: input diberikan di negedge, output dicek setelah posedge
// - Membandingkan {seg, dp, an, buzzer, run_led} dan state FSM dengan model
// - Mencetak PASS/FAIL per skenario + coverage state & transisi FSM
// - +WAVES : simpan waveform ke tb/waves/tb_scoreboard_core.vcd
// Parameter dipercepat: 1 ms = 4 siklus, 1 detik = 10 ms -> 40 siklus.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module tb_scoreboard_core;
  localparam int SCAN_DIV   = 4;
  localparam int MS_PER_SEC = 10;
  localparam int DB_SAMPLES = 3;
  localparam int MAX_PRINT  = 10;    // batas cetak mismatch

  logic       clk = 1'b0;
  logic       rst_n = 1'b0;
  logic       btn_start = 1'b0, btn_home = 1'b0, btn_away = 1'b0, btn_reset = 1'b0;
  logic       sw_dec = 1'b0, sw_view = 1'b0;
  logic [1:0] len_sel = 2'b00;
  logic [6:0] seg;
  logic       dp;
  logic [3:0] an;
  logic       buzzer, run_led;

  scoreboard_core #(
    .SCAN_DIV(SCAN_DIV), .MS_PER_SEC(MS_PER_SEC), .DB_SAMPLES(DB_SAMPLES)
  ) dut (
    .clk, .rst_n, .btn_start, .btn_home, .btn_away, .btn_reset,
    .sw_dec, .sw_view, .len_sel, .seg, .dp, .an, .buzzer, .run_led
  );

  always #10 clk = ~clk;             // 50 MHz

  // ---------------- coverage FSM ----------------
  int st_hits [4];
  int tr_hits [4][4];
  logic [1:0] cov_st, cov_nx;

  always @(negedge clk) begin
    if (rst_n) begin
      cov_st = dut.u_fsm.state;
      cov_nx = dut.u_fsm.state_n;
      st_hits[cov_st]++;
      if (cov_nx != cov_st || dut.u_fsm.p_reset) tr_hits[cov_st][cov_nx]++;
    end
  end

  function automatic string sname(input int s);
    case (s)
      0: return "S_IDLE";
      1: return "S_RUN";
      2: return "S_PAUSE";
      default: return "S_TIMEUP";
    endcase
  endfunction

  // ---------------- pemutar vektor ----------------
  string vec, line, scen;
  int    fd, n, vin, vexp, vst, cyc;
  int    errors, checks, sc_err, sc_chk, sc_total, sc_fail;
  logic [13:0] got;

  task automatic end_scenario();
    if (scen.len() > 0) begin
      sc_total++;
      if (sc_err == 0) $display("[PASS] %-34s cycles=%0d", scen, sc_chk);
      else begin
        sc_fail++;
        $display("[FAIL] %-34s cycles=%0d mismatches=%0d", scen, sc_chk, sc_err);
      end
    end
    sc_err = 0;
    sc_chk = 0;
  endtask

  initial begin
    errors = 0; checks = 0; sc_err = 0; sc_chk = 0; sc_total = 0; sc_fail = 0; cyc = 0;
    scen = "";
    if (!$value$plusargs("VEC=%s", vec)) vec = "tb/vectors/all.vec";
    if ($test$plusargs("WAVES")) begin
      $dumpfile("tb/waves/tb_scoreboard_core.vcd");
      $dumpvars(0, tb_scoreboard_core);
    end
    fd = $fopen(vec, "r");
    if (fd == 0) $fatal(1, "tidak bisa membuka %s (jalankan gen_vectors.py dulu)", vec);
    $display("== tb_scoreboard_core : vektor %s ==", vec);

    @(negedge clk);                  // invarian: awal tiap iterasi = negedge
    while (!$feof(fd)) begin
      line = "";
      n = $fgets(line, fd);
      if (n <= 1 || line[0] == "#") continue;

      if (line[0] == "@") begin      // awal skenario baru
        end_scenario();
        scen = line.substr(2, line.len() - 2);
        continue;
      end

      if (line[0] == "R") begin      // reset hardware
        {btn_start, btn_home, btn_away, btn_reset, sw_dec, sw_view, len_sel} = 8'h00;
        rst_n = 1'b0;
        @(negedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        continue;
      end

      n = $sscanf(line, "%h %h %d", vin, vexp, vst);
      if (n != 3) $fatal(1, "format vektor salah: %s", line);

      {btn_start, btn_home, btn_away, btn_reset, sw_dec, sw_view, len_sel} = vin[7:0];
      @(posedge clk);
      #1;
      got = {seg, dp, an, buzzer, run_led};
      checks++; sc_chk++; cyc++;
      if (got !== vexp[13:0] || dut.u_fsm.state !== vst[1:0]) begin
        errors++; sc_err++;
        if (errors <= MAX_PRINT)
          $display("  MISMATCH %s cycle %0d: got seg=%b dp=%b an=%b buz=%b run=%b state=%s | exp %h state=%s",
                   scen, sc_chk, seg, dp, an, buzzer, run_led, sname(int'(dut.u_fsm.state)), vexp[13:0], sname(vst));
      end
      @(negedge clk);
    end
    end_scenario();
    $fclose(fd);

    // ---------------- laporan coverage ----------------
    $display("== Coverage state FSM ==");
    for (int s = 0; s < 4; s++)
      $display("  %-9s visited %0d cycles %s", sname(s), st_hits[s], (st_hits[s] > 0) ? "OK" : "MISSED");
    $display("== Coverage transisi FSM ==");
    begin
      automatic int legal [8][2] = '{'{0,1}, '{0,0}, '{1,2}, '{1,3}, '{1,0}, '{2,1}, '{2,0}, '{3,0}};
      automatic int missed = 0;
      for (int t = 0; t < 8; t++) begin
        $display("  %-9s -> %-9s %0d kali %s", sname(legal[t][0]), sname(legal[t][1]),
                 tr_hits[legal[t][0]][legal[t][1]], (tr_hits[legal[t][0]][legal[t][1]] > 0) ? "OK" : "MISSED");
        if (tr_hits[legal[t][0]][legal[t][1]] == 0) missed++;
      end
      for (int s = 0; s < 4; s++) if (st_hits[s] == 0) missed++;
      $display("== Ringkasan: %0d skenario, %0d gagal, %0d siklus dicek, %0d mismatch, %0d item coverage terlewat ==",
               sc_total, sc_fail, checks, errors, missed);
      if (errors == 0 && sc_fail == 0 && missed == 0) $display("TEST PASSED");
      else                                            $display("TEST FAILED");
    end
    $finish;
  end
endmodule
