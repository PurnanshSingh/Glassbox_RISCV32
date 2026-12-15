create_clock -name core_clock -period 50.0 [get_ports clk]

set_input_delay 5.0 -clock core_clock [all_inputs -no_clocks]

set_output_delay 5.0 -clock core_clock [all_outputs]
