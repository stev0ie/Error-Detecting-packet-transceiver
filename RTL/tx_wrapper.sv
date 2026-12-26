module tx_wrapper (
  input logic clk,
  input logic rst_n,
  
  input logic[10:0] tx_data,
  input logic tx_start,
  
  output logic tx_busy,
  output logic[14:0] tx_link_out
);
  parameter IDLE = 2'b00;
  parameter HDR = 2'b01;
  parameter PAYLOAD = 2'b10;
  parameter HDR_CODEWORD = 15'h7EBE;
  
  logic[3:0] pol_gen;
  
  logic[10:0] dl;
  logic[3:0] pl;
  
  logic[1:0] cs;
  logic[1:0] ns;
  
  logic[10:0] data_reg;
  
  tx_parity_gen TX_PARITY_GEN(
    .di(data_reg),
    .po(pol_gen)
  );
  
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cs <= IDLE;
    end
    else begin
      cs <= ns;
    end
  end
  
  always_comb begin
    case (cs)
      IDLE: ns = tx_start ? HDR : IDLE;
      HDR: ns = PAYLOAD;
      PAYLOAD: ns = tx_start ? HDR : IDLE;
      default: ns = IDLE;
    endcase
  end
  
  always_ff @(posedge clk or negedge rst_n) begin
  if (!rst_n) begin
    cs          <= IDLE;
    data_reg    <= 11'h000;
    tx_link_out <= 15'h0000;
    tx_busy     <= 1'b0;
  end else begin
    cs <= ns;
    case (ns)
      HDR: begin
        data_reg    <= tx_data;           // Zero comb logic on tx_data input
        tx_link_out <= HDR_CODEWORD;      // Constant header + parity
        tx_busy     <= 1'b1;
      end
      PAYLOAD: begin
        tx_link_out <= {data_reg, pol_gen}; // Full internal cycle for XOR tree
        tx_busy     <= 1'b1;
      end
      default: begin
        tx_link_out <= 15'h0000;
        tx_busy     <= 1'b0;
      end
    endcase
  end
end
endmodule