module tb_top;
`include "tb_common.svh"

logic [14:0] err_mask = '0;   // bits to flip on the link (error injection)
logic [14:0] exp_link;
logic        exp_busy;

// loopback: TX output goes to RX input, with optional bit flips
assign rx_link_in = tx_link_out ^ err_mask;

// TX side: golden model checks tx_link_out / tx_busy every cycle.
// Its MATLAB codeword table (GM.golden_cw) is also used below for the RX expectations.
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

// total errors = RX checks in this file + TX checks in GM
function automatic int total_errors();
    return n_errors + GM.n_errors;
endfunction

// a word is a valid codeword if it equals MATLAB's codeword for its own data bits
function automatic logic is_codeword(input logic [14:0] w);
    return GM.golden_cw[w[14:4]] === w;
endfunction

// random mask with exactly nbits bits set (nbits = 1 or 2)
function automatic logic [14:0] rand_mask(input int nbits);
    logic [14:0] m = '0;
    while ($countones(m) < nbits) m[$urandom_range(14, 0)] = 1'b1;
    return m;
endfunction

// ---------------- driver tasks (call at a negedge) ----------------
// Send one packet through TX -> link -> RX, flipping hmask bits in the header
// and pmask bits in the payload. tx_data is randomized every cycle after the
// start, so the payload must still carry d. RX outputs are registered: each
// word's result shows up at the negedge after the word was on the link.
task automatic send_packet(input logic [10:0] d, input logic [14:0] hmask, input logic [14:0] pmask);
    logic [14:0] hdr = GM.golden_cw[11'h7EB] ^ hmask;   // header as RX will see it
    logic [14:0] pay = GM.golden_cw[d] ^ pmask;         // payload as RX will see it
    logic        hdr_ok = (hdr === GM.golden_cw[11'h7EB]);
    logic        pay_ok = is_codeword(pay);

    tx_start = 1;
    tx_data  = d;
    @(negedge clk);                    // header on the link
    check("idle before packet", 0, 0); // RX is monitoring
    tx_start = 0;
    tx_data  = $urandom;
    err_mask = hmask;
    @(negedge clk);                    // payload on the link
    check("header", hdr_ok, !hdr_ok);
    tx_data  = $urandom;
    err_mask = pmask;
    @(negedge clk);                    // link back to idle
    if (hdr_ok) begin
        check("payload", pay_ok, !pay_ok);
        if (pay_ok) check_data(d);
    end else begin
        check("payload after bad header", 0, 0);  // skipped, like the MATLAB model
    end
    err_mask = '0;
endtask

// idle cycles between packets: link must stay 0 (GM) and RX flags low
task automatic idle(input int n);
    repeat (n) begin
        tx_data = $urandom;
        @(negedge clk);
        check("idle", 0, 0);
    end
endtask

// TEST CASES
//T-002: one clean packet end to end
task automatic tc_clean();
    send_packet(11'h555, '0, '0);
    idle(1);
endtask

//T-005: tx_start held high for 4 packets, then released.
// Packets follow each other with no idle word; the next tx_data is sampled
// at the end of each payload cycle.
task automatic tc_backtoback();
    logic [10:0] d [4] = '{11'h123, 11'h7EB, 11'h000, 11'h5A5};
    tx_start = 1;
    for (int i = 0; i < 4; i++) begin
        tx_data = d[i];
        @(negedge clk);                       // header i on the link
        if (i == 3) tx_start = 0;             // release on the last packet
        if (i > 0) begin
            check("payload", 1, 0);           // result of payload i-1
            check_data(d[i-1]);
        end
        tx_data = $urandom;
        @(negedge clk);                       // payload i on the link
        check("header", 1, 0);                // result of header i
    end
    @(negedge clk);                           // link back to idle
    check("payload", 1, 0);
    check_data(d[3]);
    idle(2);
endtask

// 1000 packets with random data; each is clean or has a 1- or 2-bit error
// in the header or the payload. Expected flags come from the MATLAB table.
task automatic tc_random_errors();
    for (int i = 0; i < 1000; i++) begin
        logic [10:0] d = $urandom;
        case ($urandom_range(4, 0))
            0: send_packet(d, '0,           '0);            // clean
            1: send_packet(d, rand_mask(1), '0);            // 1-bit header error
            2: send_packet(d, rand_mask(2), '0);            // 2-bit header error
            3: send_packet(d, '0,           rand_mask(1));  // 1-bit payload error
            4: send_packet(d, '0,           rand_mask(2));  // 2-bit payload error
        endcase
    end
    idle(1);
endtask

// 1000 clean packets with 0 to 5 extra idle cycles between them,
// tx_data changing every cycle.
task automatic tc_random_traffic();
    for (int i = 0; i < 1000; i++) begin
        send_packet($urandom, '0, '0);
        idle($urandom_range(5, 0));
    end
    idle(1);
endtask

// ---------------- main sequence ----------------
initial begin
    reset_dut();

    start_test("tc_clean");
    tc_clean();
    end_test();

    start_test("tc_backtoback");
    tc_backtoback();
    end_test();
    
    reset_dut();

    start_test("tc_random_errors");
    tc_random_errors();
    end_test();

    start_test("tc_random_traffic");
    tc_random_traffic();
    end_test();

    final_report();
    $stop;
end

endmodule
