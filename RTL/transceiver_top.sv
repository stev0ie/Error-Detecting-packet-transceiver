module transceiver_top (
  input logic clk,
  input logic rst_n,
  
  input logic[10:0] tx_data,
  input logic tx_start,
  
  output logic tx_busy,
  output logic[14:0] tx_link_out,
  
  
  input logic[14:0] rx_link_in,
  
  output logic rx_valid,
  output logic rx_error,
  output logic[10:0] rx_data
);
  
  tx_wrapper TX(
    .clk(clk),
    .rst_n(rst_n),
    .tx_data(tx_data),
    .tx_start(tx_start),
    .tx_busy(tx_busy),
    .tx_link_out(tx_link_out)
  );
  
  rx_wrapper RX(
    .clk(clk),
    .rst_n(rst_n),
    .rx_link_in(rx_link_in),
    .rx_valid(rx_valid),
    .rx_error(rx_error),
    .rx_data(rx_data)
  );
endmodule