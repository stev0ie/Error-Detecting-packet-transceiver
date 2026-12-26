vlib work
vlog -sv +cover=bcestf ../RTL/*.sv
vlog -sv transceiver_sva.sv tx_golden_model.sv tb_top.sv
vsim -coverage -onfinish stop work.tb_top work.sva_binds
add wave -ports /tb_top/DUT/*
run -all
coverage report -details -instance=/tb_top/DUT -instance=/tb_top/DUT/TX -instance=/tb_top/DUT/TX/TX_PARITY_GEN -instance=/tb_top/DUT/RX -instance=/tb_top/DUT/RX/RX_ERR_DET -output tb_top_coverage.txt
