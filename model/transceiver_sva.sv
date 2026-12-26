// SystemVerilog assertions for the transceiver, bound into tx_wrapper and rx_wrapper.
// Compile this file with any testbench; no testbench changes are needed for the binds.
// Each module counts its failures in n_fail so the testbenches can include them in PASS/FAIL.

package transceiver_sva_pkg;
  // Syndrome written from the spec equations (not from the RTL): 0 = valid codeword
  function automatic logic [3:0] syndrome(input logic [14:0] w);
    logic [10:0] d = w[14:4];
    logic [3:0]  p = w[3:0];
    syndrome[3] = p[3] ^ d[0] ^ d[1] ^ d[2] ^ d[4] ^ d[6] ^ d[7] ^ d[10];
    syndrome[2] = p[2] ^ d[2] ^ d[3] ^ d[4] ^ d[5] ^ d[7] ^ d[9] ^ d[10];
    syndrome[1] = p[1] ^ d[1] ^ d[2] ^ d[3] ^ d[4] ^ d[6] ^ d[8] ^ d[9];
    syndrome[0] = p[0] ^ d[0] ^ d[1] ^ d[2] ^ d[3] ^ d[5] ^ d[7] ^ d[8];
  endfunction
endpackage

// ---------------------------------------------------------------- TX
module tx_sva (
  input logic        clk,
  input logic        rst_n,
  input logic        tx_start,
  input logic [10:0] tx_data,
  input logic        tx_busy,
  input logic [14:0] tx_link_out
);
  import transceiver_sva_pkg::*;
  int n_fail = 0;

  default clocking @(posedge clk); endclocking

  // A-001 (F-003): a start from idle puts the header on the link next cycle
  a_tx_hdr_after_start: assert property (disable iff (!rst_n)
    !tx_busy && tx_start |=> tx_busy && tx_link_out == 15'h7EBE)
    else begin n_fail++; $error("A-001 header not sent after tx_start"); end

  // A-002 (F-004): the payload carries the tx_data sampled at the start
  a_tx_payload_data: assert property (disable iff (!rst_n)
    !tx_busy && tx_start |=> ##1 tx_busy && tx_link_out[14:4] == $past(tx_data, 2))
    else begin n_fail++; $error("A-002 payload is not the data sampled at tx_start"); end

  // A-003 (F-005): every word sent is a valid Hamming codeword
  a_tx_valid_codeword: assert property (disable iff (!rst_n)
    tx_busy |-> syndrome(tx_link_out) == 4'b0)
    else begin n_fail++; $error("A-003 invalid codeword on the link: %h", tx_link_out); end

  // A-004 (F-001): reset clears the TX outputs
  a_tx_reset: assert property (
    !rst_n |-> !tx_busy && tx_link_out == 15'h0000)
    else begin n_fail++; $error("A-004 TX outputs not cleared in reset"); end
endmodule

// ---------------------------------------------------------------- RX
module rx_sva #(
  parameter logic [1:0] MONITOR = 2'b00,
  parameter logic [1:0] PAYLOAD = 2'b01
) (
  input logic        clk,
  input logic        rst_n,
  input logic [14:0] rx_link_in,
  input logic        rx_valid,
  input logic        rx_error,
  input logic [10:0] rx_data,
  input logic [1:0]  cs          // RX state (internal)
);
  import transceiver_sva_pkg::*;
  int n_fail = 0;

  default clocking @(posedge clk); endclocking

  // A-005 (F-008): a clean header while monitoring is accepted
  a_rx_hdr_ok: assert property (disable iff (!rst_n)
    cs == MONITOR && rx_link_in == 15'h7EBE |=> rx_valid && !rx_error)
    else begin n_fail++; $error("A-005 clean header not accepted"); end

  // A-006 (F-009): any other non-idle word while monitoring is a bad header
  a_rx_hdr_err: assert property (disable iff (!rst_n)
    cs == MONITOR && rx_link_in != 15'h0000 && rx_link_in != 15'h7EBE |=> rx_error && !rx_valid)
    else begin n_fail++; $error("A-006 bad header not flagged"); end

  // A-007 (F-010): a clean payload is accepted and captured
  a_rx_pay_ok: assert property (disable iff (!rst_n)
    cs == PAYLOAD && syndrome(rx_link_in) == 4'b0
      |=> rx_valid && !rx_error && rx_data == $past(rx_link_in[14:4]))
    else begin n_fail++; $error("A-007 clean payload not accepted/captured"); end

  // A-008 (F-011): a corrupted payload is flagged
  a_rx_pay_err: assert property (disable iff (!rst_n)
    cs == PAYLOAD && syndrome(rx_link_in) != 4'b0 |=> rx_error && !rx_valid)
    else begin n_fail++; $error("A-008 bad payload not flagged"); end

  // A-009 (F-008..F-011): valid and error are never high together
  a_rx_flags_mutex: assert property (disable iff (!rst_n)
    !(rx_valid && rx_error))
    else begin n_fail++; $error("A-009 rx_valid and rx_error both high"); end

  // A-010 (F-001): reset clears the RX flags
  a_rx_reset: assert property (
    !rst_n |-> !rx_valid && !rx_error)
    else begin n_fail++; $error("A-010 RX flags not cleared in reset"); end
endmodule

// ---------------------------------------------------------------- binds
// Load this module as a second top next to the testbench:  vsim ... work.tb_x work.sva_binds
// Port names are resolved inside the target module, so internal signals and
// parameters (cs, MONITOR, PAYLOAD) can be connected directly.
module sva_binds;
  bind tx_wrapper tx_sva u_tx_sva (
    .clk(clk), .rst_n(rst_n),
    .tx_start(tx_start), .tx_data(tx_data),
    .tx_busy(tx_busy), .tx_link_out(tx_link_out)
  );

  bind rx_wrapper rx_sva #(.MONITOR(MONITOR), .PAYLOAD(PAYLOAD)) u_rx_sva (
    .clk(clk), .rst_n(rst_n),
    .rx_link_in(rx_link_in),
    .rx_valid(rx_valid), .rx_error(rx_error), .rx_data(rx_data),
    .cs(cs)
  );
endmodule
