# Create work library
vlib work

# Compile Verilog
#     All Verilog files that are part of this design should have
#     their own "vlog" line below.
#     -timescale gives every file the same time units.
vlog -timescale 1ns/1ps "./VGA/abs.sv"
vlog -timescale 1ns/1ps "./IO/twodFF.sv"
vlog -timescale 1ns/1ps "./IO/userInput.sv"
vlog -timescale 1ns/1ps "./VGA/counter.sv"
vlog -timescale 1ns/1ps "./VGA/clear_screen.sv"
vlog -timescale 1ns/1ps "./VGA/line_drawer.sv"
vlog -timescale 1ns/1ps "./VGA/VGA_framebuffer.sv"
vlog -timescale 1ns/1ps "./CORDIC/cordic_core.sv"
vlog -timescale 1ns/1ps "./CORDIC/mixer_core.sv"
vlog -timescale 1ns/1ps "./FIR/accumulator.sv"
vlog -timescale 1ns/1ps "./FIR/FIR_filter.sv"
vlog -timescale 1ns/1ps "./FIR/decimate.sv"
vlog -timescale 1ns/1ps "./rx_top.sv"
vlog -timescale 1ns/1ps "./IO/hex7seg.sv"
vlog -timescale 1ns/1ps "./IO/rate_meter.sv"
vlog -timescale 1ns/1ps "./RX/sample_adapter.sv"
vlog -timescale 1ns/1ps "./RX/symbol_timing.sv"
vlog -timescale 1ns/1ps "./RX/diff_detector.sv"
vlog -timescale 1ns/1ps "./RX/deframer.sv"
vlog -timescale 1ns/1ps "./Memory/ram_port_mux.sv"
vlog -timescale 1ns/1ps "./Memory/audio_ram.v"
vlog -timescale 1ns/1ps "./Audio/audio_player.sv"
vlog -timescale 1ns/1ps "./VGA/display_mux.sv"
vlog -timescale 1ns/1ps "./VGA/plotter.sv"
vlog -timescale 1ns/1ps "./IO/status_display.sv"
vlog -timescale 1ns/1ps "./IO/level_meter.sv"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_Audio_Bit_Counter.v"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_Audio_In_Deserializer.v"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_Audio_Out_Serializer.v"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_Clock_Edge.v"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_I2C.v"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_I2C_AV_Auto_Initialize.v"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_I2C_DC_Auto_Initialize.v"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_I2C_LCM_Auto_Initialize.v"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_SYNC_FIFO.v"
vlog -timescale 1ns/1ps "./Audio/Altera_UP_Slow_Clock_Generator.v"
vlog -timescale 1ns/1ps "./Audio/audio_and_video_config.v"
vlog -timescale 1ns/1ps "./Audio/audio_codec.v"
vlog -timescale 1ns/1ps "./Audio/clock_generator.v"
vlog -timescale 1ns/1ps "./DE1_SoC.sv"
vlog -timescale 1ns/1ps "./DE1_SoC_tb.sv"

# Call vsim to invoke simulator
#     Make sure the last item on the line is the name of the
#     testbench module you want to execute.
#     altera_mf_ver provides the Altera blocks (altpll, scfifo, altsyncram, altsource_probe).
#     -onfinish stop keeps ModelSim open if the testbench hits a $fatal.
vsim -voptargs="+acc" -onfinish stop -t 1ps -lib work -L altera_mf_ver DE1_SoC_tb

# Source the wave do file
#     This should be the file that sets up the signal window for
#     the module you are testing.
do DE1_SoC_wave.do

# Set the window types
view wave
view structure
view signals

# Run the simulation
run -all

# End
