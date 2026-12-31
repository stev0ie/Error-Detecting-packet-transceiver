# ==============================================================================
# gls.do - Gate-level simulation with SDF delays (ModelSim)
# Usage (from ~/proj/Synthesis):
#   vsim -c -l gls_ss.log -do gls.do                    batch, slow corner
#   vsim    -l gls_ss.log -do gls.do                    GUI with waveforms
#   env CORNER=ff vsim -c -l gls_ff.log -do gls.do      fast corner
#   env BUILD=nominal vsim -c -l gls_nom.log -do gls.do another build
# ==============================================================================
onerror {quit -f -code 1}
onbreak {resume}

# --- EDIT THESE THREE to match your testbench ---
set tb_file  ../TB/transceiver_top_tb.sv
set tb_top   transceiver_top_tb
set dut_inst dut

# --- Build and corner ---
set build  fmax
set corner ss
if {[info exists env(BUILD)]}  { set build  $env(BUILD) }
if {[info exists env(CORNER)]} { set corner $env(CORNER) }

set design transceiver_top
if {$build eq "nominal"} { set out_dir outputs } else { set out_dir outputs/$build }
set netlist $out_dir/${design}_netlist.v
if {$corner eq "ss"} { set sdf $out_dir/${design}.sdf } else { set sdf $out_dir/${design}_${corner}.sdf }
set cells /home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12/lib/Front_End/Verilog/NangateOpenCellLibrary.v

foreach f [list $cells $netlist $sdf $tb_file] {
    if {![file exists $f]} {
        echo "GLS ERROR: file not found: $f"
        quit -f -code 1
    }
}

# --- Compile: cell models, NETLIST (not RTL), testbench ---
set lib sim_gls/work_${build}_${corner}
file mkdir sim_gls
if {[file exists $lib]} { file delete -force $lib }
vlib $lib
vmap work $lib
vlog -work work $cells
vlog -work work -timescale 1ns/1ps $netlist
vlog -work work -sv -timescale 1ns/1ps $tb_file

# --- Simulate. Each SDF holds one corner, so -sdfmax is right for all of them ---
vsim -t 1ps -voptargs=+acc -onfinish stop \
     -sdfmax /$tb_top/$dut_inst=$sdf \
     -wlf sim_gls/${build}_${corner}.wlf work.$tb_top

if {[batch_mode]} {
    log -r /*
    run -all
    quit -f
} else {
    add wave -r /*
    run -all
    wave zoom full
}
