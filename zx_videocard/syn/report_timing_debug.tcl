project_open divgmx_ep4ce10e22c8n
create_timing_netlist -model slow
read_sdc divgmx_ep4ce10e22c8n.sdc
update_timing_netlist
report_timing -hold -nworst 20 -npaths 20 -file hold_paths.txt
report_timing -setup -nworst 10 -npaths 10 -file setup_paths.txt
project_close
