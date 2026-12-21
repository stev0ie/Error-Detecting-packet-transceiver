module rx_wrapper (
  input logic clk,
  input logic rst_n,
  
  input logic[14:0] rx_link_in,
  
  output logic rx_valid,
  output logic rx_error,
  output logic[10:0] rx_data
);
  parameter [1:0] MONITOR = 2'b00;
  parameter [1:0] PAYLOAD = 2'b01;
  parameter [1:0] ERR_SKIP = 2'b10;
  
  parameter [10:0] HDR_PATTERN = 11'h7EB;
  
  logic[1:0] cs;
  logic[1:0] ns;
  
  logic word_err;
  logic link_active;
  logic hdr_match;
  logic hdr_valid;
  
  logic next_rx_valid;
  logic next_rx_error;
  logic capture_data;
  
  rx_err_det RX_ERR_DET(
    .di(rx_link_in[14:4]),
    .pi(rx_link_in[3:0]),
    .err(word_err)
  );
  
  assign link_active = |rx_link_in;
  assign hdr_match = (rx_link_in[14:4] == HDR_PATTERN);
  assign hdr_valid = hdr_match && !word_err;
  
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cs <= MONITOR;
      rx_valid <= 1'b0;
      rx_error <= 1'b0;
    end
    else begin
      cs <= ns;
      rx_valid <= next_rx_valid;
      rx_error <= next_rx_error;
    end
  end
  
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rx_data <= 11'h000;
    end else begin
      if (capture_data) begin
        rx_data <= rx_link_in[14:4];
      end
    end
  end
  
  always_comb begin
    case (cs)
      MONITOR: begin
        if (!link_active) begin
          ns = MONITOR;
          next_rx_valid = 1'b0;
          next_rx_error = 1'b0;
        end else if (hdr_valid) begin
          ns = PAYLOAD;
          next_rx_valid = 1'b1;
          next_rx_error = 1'b0;
        end else begin
          ns = ERR_SKIP;
          next_rx_valid = 1'b0;
          next_rx_error = 1'b1;
        end

        capture_data = 1'b0;
      end
      PAYLOAD: begin
        ns = MONITOR;
        capture_data = 1'b1;
        next_rx_valid = ~word_err;
        next_rx_error = word_err;
      end
      ERR_SKIP: begin
        ns = MONITOR;
        next_rx_valid = 1'b0;
        next_rx_error = 1'b0;
        capture_data = 1'b0;
      end
      default: begin
        ns = MONITOR;
        next_rx_valid = 1'b0;
        next_rx_error = 1'b0;
        capture_data = 1'b0;
      end
    endcase
  end
endmodule