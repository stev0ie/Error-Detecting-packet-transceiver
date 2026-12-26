// Shared testbench code, pasted into each testbench with:  `include "tb_common.svh"
// (no include guard on purpose: every testbench module needs its own copy)
//
// Each testbench must define:  function automatic int total_errors();
//   tb_rx            : return n_errors;
//   tb_tx / tb_top   : return n_errors + GM.n_errors;
// Each testbench drives rx_link_in itself.
// transceiver_sva.sv must be compiled with every testbench (its counters are used below).

logic clk = 0;
logic rst_n;
logic tx_start, tx_busy;
logic [10:0] tx_data;
logic [14:0] tx_link_out;
logic [14:0] rx_link_in;
logic [10:0] rx_data;
logic rx_valid, rx_error;

localparam IDLE = 15'h0000;

always #5 clk = ~clk;

transceiver_top DUT (
  .clk(clk),
  .rst_n(rst_n),
  .tx_data(tx_data),
  .tx_start(tx_start),
  .tx_busy(tx_busy),
  .tx_link_out(tx_link_out),
  .rx_link_in(rx_link_in),
  .rx_valid(rx_valid),
  .rx_error(rx_error),
  .rx_data(rx_data)
);

// ---------------- per-test bookkeeping ----------------
string test_name;
int    n_errors = 0;
int    errors_at_start;

// testbench errors + assertion failures (from transceiver_sva.sv, bound into the DUT)
function automatic int all_errors();
    return total_errors() + DUT.TX.u_tx_sva.n_fail + DUT.RX.u_rx_sva.n_fail;
endfunction

task automatic start_test(input string name);
    test_name       = name;
    errors_at_start = all_errors();
    $display("[%0t] ---- %s start", $time, name);
endtask

task automatic end_test();
    int errs = all_errors() - errors_at_start;
    $display("[%0t] ---- %s %s (%0d errors)", $time, test_name,
             (errs == 0) ? "PASSED" : "FAILED", errs);
endtask

task automatic final_report();
    $display("RESULT: %0d errors (%0d from assertions) -> %s", all_errors(),
             DUT.TX.u_tx_sva.n_fail + DUT.RX.u_rx_sva.n_fail,
             (all_errors() == 0) ? "PASS" : "FAIL");
endtask

// ---------------- RX checks ----------------
// compare rx_valid / rx_error against the expected values
task automatic check(input string what, input logic exp_valid, input logic exp_error);
    if (rx_valid !== exp_valid || rx_error !== exp_error) begin
        n_errors++;
        $display("  ERROR %0t %s: valid %b error %b, expected %b %b",
                 $time, what, rx_valid, rx_error, exp_valid, exp_error);
    end
endtask

task automatic check_data(input logic [10:0] d);
    if (rx_data !== d) begin
        n_errors++;
        $display("  ERROR %0t rx_data %h, expected %h", $time, rx_data, d);
    end
endtask

// ---------------- reset (call at a negedge) ----------------
task automatic reset_dut();
    rst_n    = 0;
    tx_start = 0;
    tx_data  = '0;
    repeat (2) @(negedge clk);
    rst_n = 1;
    @(negedge clk);
endtask
