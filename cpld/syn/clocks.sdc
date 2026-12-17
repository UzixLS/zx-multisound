create_clock -period 32.1MHz -name {clk_32mhz} [get_ports {clk32}]

# Fractional divider 3/8, minimum period is two clk32 cycles
create_generated_clock -name {clk12} -divide_by 2 -source [get_ports {clk32}] [get_registers {clk12_cnt[2]}]

set_false_path -from [get_ports {cfg[*]}]
