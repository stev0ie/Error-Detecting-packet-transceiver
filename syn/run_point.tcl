# run_point.tcl - one synthesis of syn.tcl in its own dc_shell session
# Called by sweep.tcl with clk_period and out_sub set through -x
set here [file dirname [file normalize [info script]]]
set keep_open    1
set save_outputs 1
source [file join $here "syn.tcl"]

set wns "NA"
set p [get_timing_paths -delay_type max -max_paths 1]
if {[sizeof_collection $p] > 0} {
    set s [get_attribute $p slack]
    if {[string is double -strict $s]} { set wns $s }
}
redirect -variable area_txt { report_area -nosplit }
set area "NA"
regexp {Total cell area:\s+([0-9\.eE\+\-]+)} $area_txt -> area
redirect -variable pwr_txt { report_power -nosplit }
set dyn "NA"; set leak "NA"
regexp {Total Dynamic Power\s*=\s*([0-9\.eE\+\-]+\s*\S+)} $pwr_txt -> dyn
regexp {Cell Leakage Power\s*=\s*([0-9\.eE\+\-]+\s*\S+)}  $pwr_txt -> leak

set mf [open [file join $rpt_dir "metrics.txt"] "w"]
puts $mf [list $wns $area $dyn $leak]
close $mf
exit
