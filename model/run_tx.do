vlib work
vlog -sv +cover=bcestf ../RTL/*.sv
vlog -sv transceiver_sva.sv tx_golden_model.sv tb_tx.sv
vsim -coverage -onfinish stop work.tb_tx work.sva_binds
add wave -ports /tb_tx/DUT/*
run -all
coverage report -details -instance=/tb_tx/DUT/TX -instance=/tb_tx/DUT/TX/TX_PARITY_GEN -output tb_tx_coverage.txt
