# ==============================================================================
# sweep.tcl - Simplified Fmax & Min-Power Sweep (runs syn.tcl once per fresh dc_shell)
# Usage: mkdir -p reports && dc_shell -f sweep.tcl | tee reports/sweep.log
# ==============================================================================

set script_dir       [file dirname [file normalize [info script]]]
set target_db        "NangateOpenCellLibrary_ss0p95v125c.db"

#set sweep_periods    {10.0 5.0 3.0 2.5 2.0 1.75 1.5 1.25 1.0 0.8}
set sweep_periods    {2.0 1.6 1.5 1.45 1.4 1.35 1.3}
set nominal_period   10.0   ;# 100 MHz signoff build -> outputs/ & reports/
set low_power_period 20.0   ;# 50 MHz min-power build -> outputs/low_power/

file mkdir [file join $script_dir "reports"]
set fp [open [file join $script_dir "reports" "sweep_summary.txt"] "w"]

puts $fp [format "%-11s %-10s %-10s %-9s %-11s %-15s %-15s" \
    "Period(ns)" "Freq(MHz)" "WNS(ns)" "Status" "Area(um2)" "DynamicPwr" "LeakagePwr"]
puts $fp [string repeat "-" 86]
flush $fp

# Each period runs in a NEW dc_shell, exactly like a standalone run of syn.tcl,
# so no state from earlier periods can change the result.
proc run_point {period sub} {
    global script_dir
    set rpt [file join $script_dir "reports" $sub]
    file mkdir $rpt
    set mfile [file join $rpt "metrics.txt"]
    set log   [file join $rpt "dc_run.log"]
    file delete -force $mfile
    set failed [catch {
        exec dc_shell -x "set clk_period $period; set out_sub {$sub}" \
            -f [file join $script_dir "run_point.tcl"] >& $log
    } err]
    if {![file exists $mfile]} {
        puts "ERROR: run at $period ns failed, see $log"
        if {$failed} { puts $err }
        exit 1
    }
    set mf [open $mfile r]
    set metrics [string trim [read $mf]]
    close $mf
    return $metrics
}

proc log_row {fp period metrics} {
    foreach {wns area dyn leak} $metrics { break }
    set freq [expr {1000.0 / $period}]
    if {$wns eq "NA"} {
        set status "UNCONSTR"; set wns_s "NA"
    } elseif {$wns >= 0.0} {
        set status "MET";      set wns_s [format "%.4f" $wns]
    } else {
        set status "VIOLATED"; set wns_s [format "%.4f" $wns]
    }
    puts $fp [format "%-11.3f %-10.2f %-10s %-9s %-11s %-15s %-15s" \
        $period $freq $wns_s $status $area $dyn $leak]
    flush $fp
}

# --- 1. Coarse Sweep ---
set last_pass    ""
set first_fail   ""

foreach p $sweep_periods {
    set m [run_point $p "sweep/p$p"]
    log_row $fp $p $m
    set wns [lindex $m 0]

    if {$wns eq "NA"} {
        puts $fp "ERROR: Unconstrained design at ${p} ns."
        close $fp; exit 1
    } elseif {$wns >= 0.0} {
        set last_pass $p
    } else {
        set first_fail $p
        break
    }
}

# --- 2. Binary Refinement (0.01 ns resolution) ---
set best_period $last_pass
if {$last_pass ne "" && $first_fail ne ""} {
    set lo $first_fail
    set hi $last_pass
    puts $fp "--- Binary refinement ($lo to $hi ns) ---"
    for {set i 0} {$i < 5} {incr i} {
        set mid [expr {round((($lo + $hi) / 2.0) * 100.0) / 100.0}]
        if {$mid <= $lo || $mid >= $hi} { break }
        set m [run_point $mid "sweep/p$mid"]
        log_row $fp $mid $m
        set wns [lindex $m 0]
        if {$wns >= 0.0} {
            set best_period $mid
            set hi $mid
        } else {
            set lo $mid
        }
    }
} elseif {$last_pass eq ""} {
    set best_period $first_fail
    puts $fp "WARNING: Even ${first_fail} ns violated timing."
}

puts $fp [string repeat "-" 86]
puts $fp [format "Achieved Fmax ($target_db): %.2f MHz (T_clk = %.3f ns)" \
    [expr {1000.0 / $best_period}] $best_period]

# --- 3. Export Final Deliverable Builds ---
puts $fp "--- Final Exported Builds (fmax | nominal | low_power) ---"
log_row $fp $best_period      [run_point $best_period      "fmax"]
log_row $fp $nominal_period   [run_point $nominal_period   ""]
log_row $fp $low_power_period [run_point $low_power_period "low_power"]

close $fp
puts "Done. Summary written to reports/sweep_summary.txt"
exit
