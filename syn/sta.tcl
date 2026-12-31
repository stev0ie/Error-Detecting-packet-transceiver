# ==============================================================================
# sta.tcl - Check a finished netlist at another corner (no optimization)
# Usage (from ~/proj/Synthesis):
#   dc_shell -f sta.tcl | tee sta.log
#   dc_shell -x "set build nominal; set corner_lib NangateOpenCellLibrary_tt1p1v25c" -f sta.tcl
# ==============================================================================
if {![info exists build]}      { set build      fmax }   ;# fmax | nominal | low_power
if {![info exists corner_lib]} { set corner_lib NangateOpenCellLibrary_ff1p25vn40c }

set design     transceiver_top
set lib_dir    "/home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12/lib/Front_End/Liberty/NLDM"
set script_dir [file dirname [file normalize [info script]]]
if {$build eq "nominal"} {
    set out_dir [file join $script_dir "outputs"]
} else {
    set out_dir [file join $script_dir "outputs" $build]
}
set rpt_dir [file join $script_dir "reports" "sta" $build $corner_lib]
file mkdir $rpt_dir

set lib_file [file join $lib_dir "${corner_lib}.db"]
if {![file exists $lib_file]} {
    puts "ERROR: $lib_file not found. Available libraries:"
    foreach f [glob -nocomplain [file join $lib_dir "*.db"]] { puts "  [file tail $f]" }
    exit 1
}
set target_library $lib_file
set link_library   "* $lib_file"

read_file -format verilog [file join $out_dir "${design}_netlist.v"]
current_design $design
link

# Reuse the synthesis constraints, minus the references to the slow library
set f [open [file join $out_dir "${design}.sdc"] r]
set sdc [read $f]
close $f
regsub -all -line {^set_operating_conditions.*$} $sdc {} sdc
regsub -all {[ \t]+-library[ \t]+[^ \t\n\]]+} $sdc {} sdc
set corner_sdc [file join $rpt_dir "constraints.sdc"]
set f [open $corner_sdc w]
puts $f $sdc
close $f
source $corner_sdc

check_timing                              > [file join $rpt_dir "check_timing.rpt"]
report_timing -delay_type min -max_paths 20 -transition_time -capacitance -nosplit > [file join $rpt_dir "timing_hold.rpt"]
report_timing -delay_type max -max_paths 10 -transition_time -capacitance -nosplit > [file join $rpt_dir "timing_setup.rpt"]
report_constraint -all_violators -nosplit > [file join $rpt_dir "violators.rpt"]
report_timing -delay_type min -nosplit
exit
