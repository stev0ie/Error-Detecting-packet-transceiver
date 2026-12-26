module tb_rx;
`include "tb_common.svh"

// rx_link_in is driven directly by the tasks below (TX is not used)

function automatic int total_errors();
    return n_errors;
endfunction

// ---------------- MATLAB vectors (vectors.txt) ----------------
// one row per packet: data hmask pmask exp_h exp_p vh eh vp ep
//   row 1        : payload = 11'h7EB (payload equals header)
//   rows 2-20    : clean packets
//   rows 21-35   : 1-bit header errors     rows 36-140  : 2-bit header errors
//   rows 141-155 : 1-bit payload errors    rows 156-260 : 2-bit payload errors
typedef struct {
    logic [10:0] data;
    logic [14:0] hmask, pmask;   // error masks XORed onto header / payload
    logic [14:0] hdr, pay;       // clean codewords from MATLAB
    logic        vh, eh, vp, ep; // expected rx_valid / rx_error for header and payload
} vec_t;

vec_t vec [1:260];

task automatic load_vectors();
    int fd = $fopen("vectors.txt", "r");
    if (fd == 0) $fatal(1, "cannot open vectors.txt");
    for (int k = 1; k <= 260; k++)
        void'($fscanf(fd, "%h %h %h %h %h %d %d %d %d",
                      vec[k].data, vec[k].hmask, vec[k].pmask, vec[k].hdr, vec[k].pay,
                      vec[k].vh, vec[k].eh, vec[k].vp, vec[k].ep)); // void for questa warning
    $fclose(fd);
endtask

// ---------------- driver tasks (call at a negedge) ----------------
// Drive one packet of vectors.txt row k on rx_link_in (with its error masks),
// then one idle cycle. RX outputs are registered, so each word's result is
// checked at the negedge after it was driven.
task automatic send_vector(input int k);
    rx_link_in = vec[k].hdr ^ vec[k].hmask;
    @(negedge clk);
    check($sformatf("row %0d header", k), vec[k].vh, vec[k].eh);

    rx_link_in = vec[k].pay ^ vec[k].pmask;
    @(negedge clk);
    check($sformatf("row %0d payload", k), vec[k].vp, vec[k].ep);
    if (vec[k].vp) check_data(vec[k].data);

    rx_link_in = IDLE;
    @(negedge clk);
    check($sformatf("row %0d idle", k), 0, 0);   // back to monitoring
endtask

// TEST CASES
//T-006
task automatic tc_hdr_1bit_err();
    for (int k = 21; k <= 35; k++) send_vector(k);
endtask

//T-007
task automatic tc_payload_1bit_err();
    for (int k = 141; k <= 155; k++) send_vector(k);
endtask

//T-008
task automatic tc_2bit_err();
    for (int k = 36;  k <= 140; k++) send_vector(k);   // header
    for (int k = 156; k <= 260; k++) send_vector(k);   // payload
endtask

//T-009: payload = 11'h7EB must be taken as data, not as a new header
task automatic tc_payload_eq_header();
    send_vector(1);
endtask

//T-010: a clean packet right after a bad header, then after a bad payload
task automatic tc_recover_after_err();
    send_vector(21);    // bad header
    send_vector(2);     // clean
    send_vector(141);   // bad payload
    send_vector(3);     // clean
endtask

// ---------------- main sequence ----------------
initial begin
    load_vectors();
    rx_link_in = IDLE;
    reset_dut();

    start_test("tc_hdr_1bit_err");
    tc_hdr_1bit_err();
    end_test();

    start_test("tc_payload_1bit_err");
    tc_payload_1bit_err();
    end_test();

    start_test("tc_2bit_err");
    tc_2bit_err();
    end_test();

    start_test("tc_payload_eq_header");
    tc_payload_eq_header();
    end_test();

    start_test("tc_recover_after_err");
    tc_recover_after_err();
    end_test();

    final_report();
    $stop;
end

endmodule
