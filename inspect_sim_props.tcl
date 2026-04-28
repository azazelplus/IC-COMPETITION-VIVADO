open_project SOC.xpr
set fs [get_filesets sim_1]
puts "=== SIM PROPERTIES (filtered) ==="
foreach p [lsort [list_property ]] {
  if {[string match *xsim* ] || [string match *simulator* ] || [string match *standalone* ] || [string match *launch* ] || [string match *runtime* ]} {
    set v [get_property  ]
    puts " = <>"
  }
}
puts "=== TARGET SIMULATOR ==="
puts [get_property target_simulator [current_project]]
exit
