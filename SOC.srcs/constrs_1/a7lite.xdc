# Constraint file for MicroPhase A7 Lite (XC7A35TFGG484-2)
# Only the pins used by this design are uncommented.

# Configuration bank voltage properties for Bank 0.
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

## Clock: 50 MHz on J19
set_property PACKAGE_PIN J19 [get_ports clock]
set_property IOSTANDARD LVCMOS33 [get_ports clock]
create_clock -add -name sys_clk_pin -period 20.000 -waveform {0 10} [get_ports clock]
set_input_jitter [get_clocks sys_clk_pin] 0.200

## Reset button on board pin (active-low)
set_property PACKAGE_PIN L18 [get_ports reset]
set_property IOSTANDARD LVCMOS33 [get_ports reset]

## UART
set_property PACKAGE_PIN U2 [get_ports io_rx]
set_property IOSTANDARD LVCMOS33 [get_ports io_rx]
set_property PACKAGE_PIN V2 [get_ports io_tx]
set_property IOSTANDARD LVCMOS33 [get_ports io_tx]

## LEDs
set_property PACKAGE_PIN M18 [get_ports {io_led[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {io_led[0]}]
set_property PACKAGE_PIN N18 [get_ports {io_led[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {io_led[1]}]

## QSPI Flash data and chip-select
set_property PACKAGE_PIN P22 [get_ports {qspi_dq[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {qspi_dq[0]}]
set_property PACKAGE_PIN R22 [get_ports {qspi_dq[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {qspi_dq[1]}]
set_property PACKAGE_PIN P21 [get_ports {qspi_dq[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {qspi_dq[2]}]
set_property PACKAGE_PIN R21 [get_ports {qspi_dq[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {qspi_dq[3]}]
set_property PACKAGE_PIN T19 [get_ports qspi_cs]
set_property IOSTANDARD LVCMOS33 [get_ports qspi_cs]

## QSPI clock is routed through dedicated CCLK pin by STARTUPE2 (C_USE_STARTUP=1)
