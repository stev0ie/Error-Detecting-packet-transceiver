vlib work
vlog -sv +cover=bcestf ../RTL/*.sv
vlog -sv transceiver_sva.sv tb_rx.sv
vsim -coverage -onfinish stop work.tb_rx work.sva_binds
add wave -ports /tb_rx/DUT/*
run -all
coverage report -details -instance=/tb_rx/DUT/RX -instance=/tb_rx/DUT/RX/RX_ERR_DET -output tb_rx_coverage.txt
