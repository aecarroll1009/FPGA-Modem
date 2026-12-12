onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate /DE1_SoC_tb/CLOCK_50
add wave -noupdate /DE1_SoC_tb/KEY
add wave -noupdate /DE1_SoC_tb/SW
add wave -noupdate /DE1_SoC_tb/dut/reset
add wave -noupdate -expand -group Codec /DE1_SoC_tb/dut/read_ready
add wave -noupdate -expand -group Codec /DE1_SoC_tb/dut/read
add wave -noupdate -expand -group Codec -radix hexadecimal /DE1_SoC_tb/dut/readdata_left
add wave -noupdate -expand -group RX /DE1_SoC_tb/dut/rx_in_valid
add wave -noupdate -expand -group RX /DE1_SoC_tb/dut/rx_in_ready
add wave -noupdate -expand -group RX -radix decimal /DE1_SoC_tb/dut/rx_in
add wave -noupdate -expand -group RX /DE1_SoC_tb/dut/rx_valid
add wave -noupdate -expand -group RX -radix decimal /DE1_SoC_tb/dut/rx_i
add wave -noupdate -expand -group RX -radix decimal /DE1_SoC_tb/dut/rx_q
add wave -noupdate -expand -group Testbench /DE1_SoC_tb/sending
add wave -noupdate -expand -group Testbench -radix decimal /DE1_SoC_tb/adc
add wave -noupdate -expand -group Testbench -radix decimal /DE1_SoC_tb/dac
add wave -noupdate -expand -group Testbench -radix unsigned /DE1_SoC_tb/played
add wave -noupdate -expand -group Symbols /DE1_SoC_tb/dut/sym_valid
add wave -noupdate -expand -group Symbols -radix decimal /DE1_SoC_tb/dut/sym_i
add wave -noupdate -expand -group Symbols -radix decimal /DE1_SoC_tb/dut/sym_q
add wave -noupdate -expand -group Symbols /DE1_SoC_tb/dut/bit_valid
add wave -noupdate -expand -group Symbols /DE1_SoC_tb/dut/rx_bit
add wave -noupdate -expand -group Deframer /DE1_SoC_tb/dut/arm
add wave -noupdate -expand -group Deframer -radix unsigned /DE1_SoC_tb/dut/rx_state
add wave -noupdate -expand -group Deframer -radix unsigned /DE1_SoC_tb/dut/rx_count
add wave -noupdate -expand -group Deframer -radix unsigned /DE1_SoC_tb/dut/rx_len
add wave -noupdate -expand -group Deframer /DE1_SoC_tb/dut/rx_done
add wave -noupdate -expand -group RAM /DE1_SoC_tb/dut/ram_wren
add wave -noupdate -expand -group RAM -radix unsigned /DE1_SoC_tb/dut/ram_address
add wave -noupdate -expand -group RAM -radix hexadecimal /DE1_SoC_tb/dut/ram_data
add wave -noupdate -expand -group RAM -radix hexadecimal /DE1_SoC_tb/dut/ram_q
add wave -noupdate -expand -group Playback /DE1_SoC_tb/dut/play
add wave -noupdate -expand -group Playback /DE1_SoC_tb/dut/write
add wave -noupdate -expand -group Playback -radix decimal /DE1_SoC_tb/dut/writedata_left
add wave -noupdate -expand -group VGA /DE1_SoC_tb/dut/pixel_write
add wave -noupdate -expand -group VGA -radix unsigned /DE1_SoC_tb/dut/x
add wave -noupdate -expand -group VGA -radix unsigned /DE1_SoC_tb/dut/y
add wave -noupdate -expand -group VGA /DE1_SoC_tb/dut/pixel_color
add wave -noupdate /DE1_SoC_tb/LEDR
TreeUpdate [SetDefaultTree]
configure wave -namecolwidth 200
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 1
configure wave -timelineunits ns
update
