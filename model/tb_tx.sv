module tb_tx;
`include "tb_common.svh"

logic [14:0] exp_link;   // golden model's expected tx_link_out (handy in waveforms)
logic        exp_busy;   // golden model's expected tx_busy

assign rx_link_in = IDLE;

// Golden model: tracks TX timing, takes codewords from MATLAB (codewords.hex)
// and checks tx_link_out / tx_busy on every negedge. Tests below only drive inputs.
tx_golden_model #(.CW_FILE("codewords.hex")) GM (
  .clk(clk),
  .rst_n(rst_n),
  .tx_start(tx_start),
  .tx_data(tx_data),
  .tx_link_out(tx_link_out),
  .tx_busy(tx_busy),
  .exp_link(exp_link),
  .exp_busy(exp_busy)
);

function automatic int total_errors();
    return n_errors + GM.n_errors;
endfunction

// ---------------- driver tasks (call at a negedge) ----------------


// One packet followed by one idle cycle. GM checks header, payload and idle.
task automatic send_packet(input logic [10:0] d);
    tx_start = 1;
    tx_data  = d;
    @(negedge clk);   // header on the link
    tx_start = 0;
    @(negedge clk);   // payload on the link
    @(negedge clk);   // back to idle
endtask

// TEST CASES
//t-001
task automatic tc_reset();
    reset_dut();
endtask


// this is what proves the reset is asynchronous (outputs clear before any posedge).
task automatic check_reset_now(input string where);
    if (tx_link_out !== 15'h0000 || tx_busy !== 1'b0) begin
        n_errors++;
        $display("  RESET ERROR %0t (%s): link %h busy %b, expected 0000/0 right after rst_n fell",
                 $time, where, tx_link_out, tx_busy);
    end
endtask

// T-001 (mid-packet part): async reset during the header and during the payload,
// then a clean packet to show the TX recovers. GM resets with the DUT and checks
// every negedge; check_reset_now() checks the instant after rst_n falls.
task automatic tc_reset_midpacket();
    // A: reset during the header cycle
    rst_n    = 1;
    tx_start = 1;
    tx_data  = 11'b10101010101;
    @(negedge clk);              // header
    tx_start = 0;
    #2 rst_n = 0;                // async reset between clock edges
    #1 check_reset_now("during header");
    @(negedge clk);   
    rst_n = 1;
    @(negedge clk);  

    // B: reset during the payload cycle, with tx_start held high
    //    (without the reset, a back-to-back packet would start next)
    tx_start = 1;
    tx_data  = 11'h3C5;
    @(negedge clk);              // header 
    @(negedge clk);              // payload
    #2 rst_n = 0;
    #1 check_reset_now("during payload");
    repeat (2) @(negedge clk);   // tx_start still high: TX must stay idle in reset
    tx_start = 0;
    rst_n    = 1;
    @(negedge clk);

    // C: recovery, a normal packet right after reset
    send_packet(11'h1A7);
endtask

//T-004

task automatic tc_parity_walkingones();
    for (int i = 0; i < 11; i++) begin
        send_packet(11'b1 << i);
    end
endtask

//T-003
task automatic tc_tx_change_data();
    logic [10:0] orig = 11'b01101101001;
    tx_start = 1;
    tx_data  = orig;
    @(negedge clk);       // header on the link; data already sampled
    tx_start = 0;
    tx_data  = ~orig;     // change the cycle after tx_start
    @(negedge clk);       // payload on the link: must still carry orig
    tx_data  = 11'h000;   // change again during the payload cycle
    @(negedge clk);       // back to idle
endtask





// ---------------- main sequence ----------------
initial begin
    

    start_test("tc_reset");
    tc_reset();
    end_test();

    start_test("tc_reset_midpacket");
    tc_reset_midpacket();
    end_test();

    start_test("tc_parity_walkingones");
    tc_parity_walkingones();
    end_test();

    start_test("tc_tx_change_data");
    tc_tx_change_data();
    end_test();

    final_report();
    $stop;
end

endmodule
