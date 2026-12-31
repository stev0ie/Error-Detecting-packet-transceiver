# ==============================================================================
# syn.tcl - Simplified Design Compiler Synthesis Script (DC Expert G-2012.06)
# Usage    : dc_shell -f syn.tcl | tee dc_run.log
# Override : dc_shell -x "set clk_period 2.5" -f syn.tcl
# ==============================================================================

# --- 1. Configurable Parameters ---
set design transceiver_top

if {![info exists clk_period]}   { set clk_period   1.54 }
if {![info exists target_db]}    { set target_db    "NangateOpenCellLibrary_ss0p95v125c.db" }
if {![info exists out_sub]}      { set out_sub      "" }
if {![info exists save_outputs]} { set save_outputs 1 }
if {![info exists keep_open]}    { set keep_open    0 }

set script_dir [file dirname [file normalize [info script]]]
set rtl_dir    [file join $script_dir ".." "RTL"]
set lib_dir    "/home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12/lib/Front_End/Liberty/NLDM"
set work_dir   [file join $script_dir "work"]
set rpt_dir    [expr {$out_sub eq "" ? [file join $script_dir "reports"] : [file join $script_dir "reports" $out_sub]}]
set out_dir    [expr {$out_sub eq "" ? [file join $script_dir "outputs"] : [file join $script_dir "outputs" $out_sub]}]

if {![file exists [file join $lib_dir $target_db]]} {
    puts "ERROR: Library not found: [file join $lib_dir $target_db]"
    if {!$keep_open} { exit 1 } else { return -code error "Missing library" }
}

# --- 2. Clean Workspace & Setup Libraries ---
catch { remove_design -all }
file delete -force $work_dir
file mkdir $work_dir
if {$save_outputs} { file mkdir $rpt_dir $out_dir }

if {![info exists base_search_path]} { set base_search_path $search_path }
set_app_var search_path    [concat $base_search_path [list "." $lib_dir $rtl_dir]]
set_app_var target_library [list $target_db]
set_app_var link_library   [list "*" $target_db]

define_design_lib work -path $work_dir

set_app_var hdlin_check_no_latch true
set_app_var verilogout_no_tri true
set_app_var verilogout_show_unconnected_pins false

if {$save_outputs} {
    set_svf [file join $out_dir "${design}.svf"]
}

# --- 3. Analyze & Elaborate (explicit list ignores any *_tb.sv in ../RTL) ---
set rtl_files [list \
    [file join $rtl_dir "tx_parity_gen.sv"] \
    [file join $rtl_dir "tx_wrapper.sv"] \
    [file join $rtl_dir "rx_err_det.sv"] \
    [file join $rtl_dir "rx_wrapper.sv"] \
    [file join $rtl_dir "${design}.sv"] \
]

analyze -library work -format sverilog $rtl_files
elaborate $design -lib work
current_design $design
link
uniquify

if {$save_outputs} {
    check_design > [file join $rpt_dir "check_design_rtl.rpt"]
    write -format ddc -hierarchy -output [file join $out_dir "${design}_elaborated.ddc"]
}

# --- 4. Timing & I/O Constraints ---
create_clock -name clk -period $clk_period [get_ports clk]
set_clock_uncertainty -setup 0.15 [get_clocks clk]
set_clock_uncertainty -hold  0.05 [get_clocks clk]
set_clock_transition         0.08 [get_clocks clk]
set_dont_touch_network       [get_clocks clk]

set_ideal_network [get_ports rst_n]
set_false_path -from [get_ports rst_n]

set data_inputs [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
set_input_delay  -max [expr {0.20 * $clk_period}] -clock clk $data_inputs
set_input_delay  -min 0.0                        -clock clk $data_inputs
set_output_delay -max [expr {0.20 * $clk_period}] -clock clk [all_outputs]
set_output_delay -min 0.0                        -clock clk [all_outputs]

if {[sizeof_collection [get_lib_cells */BUF_X1]] > 0} {
    set_driving_cell -lib_cell BUF_X1 -pin Z $data_inputs
}
set inv_pin [get_lib_pins -of_objects [get_lib_cells */INV_X1] -filter "name == A"]
if {[sizeof_collection $inv_pin] > 0} {
    set_load [expr {4.0 * [get_attribute $inv_pin capacitance]}] [all_outputs]
} else {
    set_load 0.01 [all_outputs]
}

set_max_fanout 8 [current_design]
set_max_transition 0.12 [current_design]
set_max_area 0
set_fix_multiple_port_nets -all -buffer_constants

if {$save_outputs} {
    check_timing > [file join $rpt_dir "check_timing.rpt"]
}

# --- 5. Synthesize (Pass 1: close timing, Pass 2: shrink non-critical gates) ---
set_ungroup [get_designs {tx_parity_gen rx_err_det}] true
set_structure false -boolean false
set_structure false -design {rx_err_det tx_parity_gen}
compile -boundary_optimization -map_effort high -area_effort high
compile -incremental_mapping -area_effort high
# --- 6. Reports & Deliverables ---
if {$save_outputs} {
    change_names -rules verilog -hierarchy
    set_svf -off

    check_design                              > [file join $rpt_dir "check_design_mapped.rpt"]
    report_qor                                > [file join $rpt_dir "qor.rpt"]
    report_constraint -all_violators -nosplit > [file join $rpt_dir "violators.rpt"]
    report_timing -delay_type max -max_paths 10 -transition_time -capacitance -nosplit > [file join $rpt_dir "timing_setup.rpt"]
    report_timing -delay_type min -max_paths 10 -transition_time -capacitance -nosplit > [file join $rpt_dir "timing_hold.rpt"]
    report_area  -hierarchy -nosplit          > [file join $rpt_dir "area.rpt"]
    report_power -hierarchy -nosplit          > [file join $rpt_dir "power.rpt"]

    write -format ddc     -hierarchy -output [file join $out_dir "${design}_mapped.ddc"]
    write -format verilog -hierarchy -output [file join $out_dir "${design}_netlist.v"]
    write_sdf -version 2.1                   [file join $out_dir "${design}.sdf"]
    write_sdc                                [file join $out_dir "${design}.sdc"]
}

if {!$keep_open} { exit }
