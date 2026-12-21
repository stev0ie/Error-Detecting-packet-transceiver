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
  
  logic[10:0] dil_gen;
  logic[3:0] pol_gen;
  
  logic[10:0] dl;
  logic[3:0] pl;
  
  logic[1:0] cs;
  logic[1:0] ns;
  
  logic[10:0] data_reg;
  
  assign tx_link_out = {dl, pl};
  
  tx_parity_gen TX_PARITY_GEN(
    .di(dil_gen),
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
  
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      data_reg <= 11'h000;
    end
    else begin
      if (ns == HDR) begin
        data_reg <= tx_data;
      end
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
  
  always_comb begin
    case (cs)
      IDLE: begin
        dl = 11'h000;
        dil_gen = 11'h7EB;
        pl = 4'h0;
        tx_busy = 1'b0;
      end
      HDR: begin
        dl = 11'h7EB;
        dil_gen = 11'h7EB;
        pl = pol_gen;
        tx_busy = 1'b1;
      end
      PAYLOAD: begin
        dl = data_reg;
        dil_gen = data_reg;
        pl = pol_gen;
        tx_busy = 1'b1;
      end
      default: begin
        dl = 11'h000;
        dil_gen = 11'h7EB;
        pl = 4'h0;
        tx_busy = 1'b0;
      end
    endcase
  end
endmodule