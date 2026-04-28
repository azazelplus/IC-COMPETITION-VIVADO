open_project SOC.xpr
puts "FILESSETS:[get_filesets]"
puts "SIMSETS:[get_filesets -filter {FILESET_TYPE == SimulationSrcs}]"
puts "SIM1:[get_filesets sim_1]"
exit
