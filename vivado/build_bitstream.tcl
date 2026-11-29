set project_dir {D:/QNN_proj/QNN_accelerator/QNN_accelerator}
set project_file [file join $project_dir QNN_accelerator.xpr]
set out_dir [file join $project_dir PSPL_FINAL OUTPUT]
file mkdir $out_dir

open_project $project_file
set bd_file [get_files qnn_pspl.bd]
open_bd_design $bd_file
validate_bd_design -force
save_bd_design
close_bd_design [current_bd_design]

generate_target all [get_files qnn_pspl.bd]

set auto_pc_file [file join $project_dir PSPL_FINAL RTL axi_auto_pc.v]
if {![file exists $auto_pc_file]} { error "Missing generated AXI interconnect converter RTL: $auto_pc_file" }
if {[llength [get_files -quiet $auto_pc_file]] != 0} { remove_files [get_files $auto_pc_file] }

set bd_rtl [file join $project_dir QNN_accelerator.gen sources_1 bd qnn_pspl synth qnn_pspl.v]
set fh [open $bd_rtl r]
set bd_contents [read $fh]
close $fh

set fh [open $auto_pc_file r]
set helper_contents [read $fh]
close $fh

set protocol_file [file join $project_dir QNN_accelerator.gen sources_1 bd qnn_pspl ipshared d98a hdl axi_protocol_converter_v2_1_vl_rfs.v]
if {![file exists $protocol_file]} { error "Missing generated AXI protocol-converter RTL: $protocol_file" }
set fh [open $protocol_file r]
set protocol_contents [read $fh]
close $fh

set regslice_file [file join $project_dir QNN_accelerator.gen sources_1 bd qnn_pspl ipshared bc4b hdl axi_register_slice_v2_1_vl_rfs.v]
if {![file exists $regslice_file]} { error "Missing generated AXI register-slice RTL: $regslice_file" }
set fh [open $regslice_file r]
set regslice_contents [read $fh]
close $fh

set infra_file [file join $project_dir QNN_accelerator.gen sources_1 bd qnn_pspl ipshared ec67 hdl axi_infrastructure_v1_1_vl_rfs.v]
if {![file exists $infra_file]} { error "Missing generated AXI infrastructure RTL: $infra_file" }
set fh [open $infra_file r]
set infra_contents [read $fh]
close $fh

set bd_ip_dir [file join $project_dir QNN_accelerator.gen sources_1 bd qnn_pspl ip]
foreach inst {processing_system7_0_0 qnn_axi_lite_0_0} {
    set wrapper_name qnn_pspl_${inst}.v
    set candidates [glob -nocomplain [file join $bd_ip_dir qnn_pspl_${inst}* synth $wrapper_name]]
    set latest {}
    set latest_mtime -1
    foreach candidate $candidates {
        if {[file mtime $candidate] > $latest_mtime} {
            set latest $candidate
            set latest_mtime [file mtime $candidate]
        }
    }
    if {$latest eq {}} { error "Missing generated wrapper RTL for $inst" }
    set fh [open $latest r]
    append helper_contents "\n[read $fh]\n"
    close $fh
    if {$inst eq {processing_system7_0_0}} {
        set ps_model [file join [file dirname [file dirname $latest]] hdl verilog processing_system7_v5_5_processing_system7.v]
        if {![file exists $ps_model]} { error "Missing PS7 model wrapper: $ps_model" }
        set fh [open $ps_model r]
        append helper_contents "\n[read $fh]\n"
        close $fh
    }
}

set fh [open $bd_rtl w]
puts -nonewline $fh "$bd_contents\n$helper_contents\n$protocol_contents\n$regslice_contents\n$infra_contents\n"
close $fh

set_property top qnn_pspl_wrapper [get_filesets sources_1]
update_compile_order -fileset sources_1

puts "=== STARTING SYNTHESIS ==="
synth_design -top qnn_pspl_wrapper -part xc7z020clg484-1 -flatten_hierarchy rebuilt
write_checkpoint -force [file join $out_dir post_synth.dcp]
report_utilization -file [file join $out_dir utilization_synth.rpt]

puts "=== OPT_DESIGN ==="
opt_design

puts "=== PLACE_DESIGN ==="
place_design

puts "=== PHYS_OPT_DESIGN ==="
phys_opt_design

puts "=== ROUTE_DESIGN ==="
route_design
report_timing_summary -file [file join $out_dir timing_summary_routed.rpt]
report_drc -file [file join $out_dir drc_routed.rpt]
write_checkpoint -force [file join $out_dir post_route.dcp]

puts "=== WRITE_BITSTREAM ==="
write_bitstream -force [file join $out_dir final.bit]
close_design

puts "=== EXPORTING XSA ==="
open_bd_design $bd_file
set base_xsa [file join $out_dir QNN_platform_base.xsa]
write_hw_platform -fixed -force -file $base_xsa
close_bd_design [current_bd_design]

set package_xsa [file join $project_dir PSPL_FINAL VIVADO package_xsa.ps1]
exec powershell.exe -NoProfile -ExecutionPolicy Bypass -File $package_xsa -BaseXsa $base_xsa -Bitstream [file join $out_dir final.bit] -OutputXsa [file join $out_dir QNN_platform.xsa]
file delete -force $base_xsa

close_project
puts "=== HARDWARE BUILD COMPLETE ==="
exit
