// Golden model + checker for the TX side.
// - Timing (which word goes out in which cycle) is modelled here from the spec.
// - Codeword values come from MATLAB (codewords.hex): no parity math in SV.
// It only observes the DUT's inputs and outputs; it drives nothing on the DUT.
module tx_golden_model #(
  parameter string CW_FILE = "codewords.hex"
) (
  input  logic        clk,
  input  logic        rst_n,
  // same inputs the DUT sees
  input  logic        tx_start,
  input  logic [10:0] tx_data,
  // DUT outputs to check
  input  logic [14:0] tx_link_out,
  input  logic        tx_busy,
  // expected outputs (for waveforms / directed checks)
  output logic [14:0] exp_link,
  output logic        exp_busy
);

  localparam logic [10:0] HDR_DATA = 11'h7EB;

  // ---------------- golden codeword table from MATLAB ----------------
  logic [14:0] golden_cw [0:2047];

  initial begin
    $readmemh(CW_FILE, golden_cw);
    // a missing/short file leaves X entries: stop instead of checking garbage
    foreach (golden_cw[i])
      if ($isunknown(golden_cw[i]))
        $fatal(1, "tx_golden_model: %s missing or incomplete (entry %0d is X)", CW_FILE, i);
    if (golden_cw[HDR_DATA] !== 15'h7EBE)
      $fatal(1, "tx_golden_model: header codeword is %h, expected 7EBE", golden_cw[HDR_DATA]);
  end

  // ---------------- piece 1: state tracker (spec framing rules) ----------------
  typedef enum logic [1:0] {M_IDLE, M_HDR, M_PAY} m_state_t;
  m_state_t    m_st;
  logic [10:0] m_data;   // tx_data sampled at the edge where the packet starts

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      m_st   <= M_IDLE;
      m_data <= '0;
    end else begin
      case (m_st)
        M_IDLE: if (tx_start) begin m_st <= M_HDR; m_data <= tx_data; end
        M_HDR :                     m_st <= M_PAY;          // tx_start ignored
        M_PAY : if (tx_start) begin m_st <= M_HDR; m_data <= tx_data; end  // back-to-back
                else                m_st <= M_IDLE;
        default:                    m_st <= M_IDLE;
      endcase
    end
  end

  // ---------------- piece 2: expected outputs (golden_cw lookup) ----------------
  always_comb begin
    case (m_st)
      M_HDR  : begin exp_link = golden_cw[HDR_DATA]; exp_busy = 1'b1; end
      M_PAY  : begin exp_link = golden_cw[m_data];   exp_busy = 1'b1; end
      default: begin exp_link = 15'h0000;            exp_busy = 1'b0; end
    endcase
  end

  // ---------------- piece 3: cycle-by-cycle checker ----------------
  int n_checks = 0;
  int n_errors = 0;

  always @(negedge clk) if ($time > 0) begin
    n_checks++;
    if (tx_link_out !== exp_link || tx_busy !== exp_busy) begin
      n_errors++;
      $display("  GM ERROR %0t: state=%s link exp %h got %h | busy exp %b got %b",
               $time, m_st.name(), exp_link, tx_link_out, exp_busy, tx_busy);
    end
  end

  function void report();
    $display("tx_golden_model: %0d cycle checks, %0d errors -> %s",
             n_checks, n_errors, (n_errors == 0) ? "PASS" : "FAIL");
  endfunction

endmodule
