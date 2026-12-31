# fm.tcl - Formality: RTL vs synthesized netlist
# Usage (from ~/proj/Synthesis): fm_shell -f fm.tcl | tee fm.log
set build      nominal   ;# fmax | nominal | low_power
set design     transceiver_top
set script_dir [file dirname [file normalize [info script]]]
set rtl_dir    [file join $script_dir ".." "RTL"]
# sweep.tcl writes the nominal build directly into outputs/
if {$build eq "nominal"} {
    set out_dir [file join $script_dir "outputs"]
} else {
    set out_dir [file join $script_dir "outputs" $build]
}
set rpt_dir    [file join $script_dir "reports" "formality" $build]
set lib        "/home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12/lib/Front_End/Liberty/NLDM/NangateOpenCellLibrary_ss0p95v125c.db"
file mkdir $rpt_dir

# Guidance from Design Compiler (must be set before reading designs)
set synopsys_auto_setup true
set_svf [file join $out_dir "${design}.svf"]

read_db $lib

# Reference: RTL
read_sverilog -r [list \
    [file join $rtl_dir "tx_parity_gen.sv"] \
    [file join $rtl_dir "tx_wrapper.sv"] \
    [file join $rtl_dir "rx_err_det.sv"] \
    [file join $rtl_dir "rx_wrapper.sv"] \
    [file join $rtl_dir "${design}.sv"] ]
set_top r:/WORK/$design

# Implementation: netlist
read_verilog -i [file join $out_dir "${design}_netlist.v"]
set_top i:/WORK/$design

match
report_unmatched_points > [file join $rpt_dir "unmatched.rpt"]

if {![verify]} {
    report_failing_points > [file join $rpt_dir "failing.rpt"]
}
report_passing_points > [file join $rpt_dir "passing.rpt"]
report_status         > [file join $rpt_dir "status.rpt"]
exit
