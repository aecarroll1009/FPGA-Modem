// Top level: receives DBPSK audio on Mic In, plays it out Line Out, and plots the signal on VGA
module DE1_SoC(CLOCK_50, CLOCK2_50, KEY, SW, LEDR, HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
	VGA_R, VGA_G, VGA_B, VGA_BLANK_N, VGA_CLK, VGA_HS, VGA_SYNC_N, VGA_VS,
	FPGA_I2C_SCLK, FPGA_I2C_SDAT, AUD_XCK, AUD_DACLRCK, AUD_ADCLRCK, AUD_BCLK, AUD_ADCDAT, AUD_DACDAT);
	input logic CLOCK_50, CLOCK2_50;
	input logic [3:0] KEY; // KEY[0] = reset
	input logic [9:0] SW;
	output logic [9:0] LEDR;
	output logic [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
	output logic [7:0] VGA_R, VGA_G, VGA_B;
	output logic VGA_BLANK_N, VGA_CLK, VGA_HS, VGA_SYNC_N, VGA_VS;
	output logic FPGA_I2C_SCLK;
	inout FPGA_I2C_SDAT;
	output logic AUD_XCK, AUD_DACDAT;
	input logic AUD_DACLRCK, AUD_ADCLRCK, AUD_BCLK, AUD_ADCDAT;
	
	logic reset, start;
	logic read_ready, write_ready, read, write;
	logic [23:0] readdata_left, readdata_right, writedata_left, writedata_right;
	logic rx_in_valid, rx_in_ready, rx_valid;
	logic signed [15:0] rx_in;
	logic signed [16:0] rx_i, rx_q;
	logic signed [10:0] x, y;
	logic pixel_color, pixel_write;
	logic [19:0] rate; // Codec samples per second
	logic ram_sel, wr_en, ram_wren;
	logic rx_done; // The whole frame is in audio_ram
	logic [13:0] rx_len; // Payload length in bytes, from the frame header
	logic play_key, play_press, play;
	logic arm_key, arm;
	logic sym_valid, det_valid;
	logic signed [16:0] sym_i, sym_q; // One IQ sample per symbol, from symbol_timing
	logic signed [16:0] det_i, det_q; // Detector output, for the display
	logic bit_valid, rx_bit; // Detected bits from diff_detector
	logic [1:0] rx_state; // Deframer state, for the status display
	logic [13:0] rx_count; // Payload bytes received so far
	logic [13:0] wr_addr, rd_addr, ram_address;
	logic [7:0] wr_data, ram_data, ram_q;
	logic [1:0] selInput; 
	logic clear;
	logic plot_valid;
	logic signed [16:0] plot_i, plot_q;
	logic plot_mode;
	logic scale_det;
	
	assign selInput = SW[1:0];
	assign clear = SW[9];
	assign start = (rx_state == 2'b10) || (rx_state == 2'b01);

	// Synchronize the reset key, keys are active low
	twodFF key0 (.q(reset), .d(~KEY[0]), .clk(CLOCK_50));

	// Audio codec: clock, I2C setup, and the Mic In / Line Out data
	clock_generator my_clock_gen (.CLOCK2_50, .reset, .AUD_XCK);
	audio_and_video_config cfg (.clk(CLOCK_50), .reset, .I2C_SDAT(FPGA_I2C_SDAT), .I2C_SCLK(FPGA_I2C_SCLK));
	audio_codec codec (.clk(CLOCK_50), .reset, .read, .write, .writedata_left, .writedata_right,
		.AUD_ADCDAT, .AUD_BCLK, .AUD_ADCLRCK, .AUD_DACLRCK,
		.read_ready, .write_ready, .readdata_left, .readdata_right, .AUD_DACDAT);

	// Takes each Mic In left sample from the codec and cuts it to 16 bits, SW[3:2] sets the gain
	sample_adapter adapter (.clk(CLOCK_50), .reset, .gain_sel(SW[3:2]), .read_ready, .readdata_left(readdata_left), .read,
		.in_ready(rx_in_ready), .in_valid(rx_in_valid), .sample(rx_in));

	// Receiver: Q = 0 since the input is real, mixes the 10.7 kHz carrier down to baseband and outputs 6 kHz IQ
	rx_top rx (.clk(CLOCK_50), .reset, .phase_inc(24'h391111), .in_valid(rx_in_valid), .in_ready(rx_in_ready),
		.adc_i(rx_in), .adc_q(16'd0), .out_valid(rx_valid), .iq_i(rx_i), .iq_q(rx_q));

	// Keeps the 1 of every 4 baseband samples closest to the middle of each symbol, following the clock drift
	symbol_timing st (.clk(CLOCK_50), .reset, .in_valid(rx_valid), .in_i(rx_i), .in_q(rx_q),
		.sym_valid, .sym_i, .sym_q);

	// Compares each symbol with the one before it, a phase flip is a 1
	diff_detector det (.clk(CLOCK_50), .reset, .sym_valid, .sym_i, .sym_q, .bit_valid, .rx_bit,
		.det_valid, .det_i, .det_q);

	// KEY[3] arms the deframer to look for a new frame
	twodFF key3 (.q(arm_key), .d(~KEY[3]), .clk(CLOCK_50));
	userInput armPress (.clk(CLOCK_50), .reset, .button(arm_key), .pressed(arm));

	// Finds the sync word, reads the length, and writes the payload bytes to audio_ram
	deframer defr (.clk(CLOCK_50), .reset, .arm, .bit_valid, .rx_bit, .wr_addr, .wr_data, .wr_en,
		.length(rx_len), .done(rx_done), .state(rx_state), .count(rx_count));

	// The deframer has the RAM until the frame is done, then the audio player does
	assign ram_sel = rx_done;
	ram_port_mux ram_mux (.sel(ram_sel), .wr_addr, .wr_data, .wr_en, .rd_addr,
		.address(ram_address), .data(ram_data), .wren(ram_wren));

	// 16K x 8 RAM for the payload, readable over JTAG with the In-System Memory Content Editor, instance "AUD"
	audio_ram ram (.address(ram_address), .clock(CLOCK_50), .data(ram_data), .wren(ram_wren), .q(ram_q));

	// KEY[2] plays the received audio, ignored until the frame is done so the player
	// never reads the RAM while the deframer is still writing it
	twodFF key2 (.q(play_key), .d(~KEY[2]), .clk(CLOCK_50));
	userInput playPress (.clk(CLOCK_50), .reset, .button(play_key), .pressed(play_press));
	assign play = play_press & rx_done;

	// Plays the received audio out Line Out: decodes each byte and writes it 12 times at 48 kHz
	audio_player player (.clk(CLOCK_50), .reset, .play, .length(rx_len), .rd_addr, .rd_data(ram_q),
		.write_ready, .write, .writedata_left(writedata_left), .writedata_right(writedata_right));

	// VGA: SW[1:0] picks what to plot, SW[9] clears the screen
	plotter plots(.clk(CLOCK_50), .reset, .clear, .plot_valid, .plot_i, .plot_q, .plot_mode,
			.x, .y, .pixel_color, .pixel_write, .start, .scale_det);
	display_mux displays(.sel(selInput), .pre_valid(rx_in_valid), .pre_i(rx_in), .sym_valid, .sym_i, .sym_q, .det_valid, .det_i, .det_q,
				.plot_valid, .plot_i, .plot_q, .plot_mode, .scale_det);
	VGA_framebuffer fb (.clk50(CLOCK_50), .reset, .x, .y, .pixel_color, .pixel_write,
		.VGA_R, .VGA_G, .VGA_B, .VGA_CLK, .VGA_HS, .VGA_VS, .VGA_BLANK_n(VGA_BLANK_N), .VGA_SYNC_n(VGA_SYNC_N));

	// Spells the receiver state on HEX5-HEX0: IdLE, SEArCH, rECEI, donE
	status_display status (.state(rx_state), .HEX0, .HEX1, .HEX2, .HEX3, .HEX4, .HEX5);

	// Measure the codec sample rate, should be 48000
	rate_meter meter (.clk(CLOCK_50), .reset, .tick(rx_in_valid), .rate);

	// Lets the PC read the rate over JTAG with In-System Sources and Probes, instance "RATE"
	altsource_probe #(.sld_auto_instance_index("YES"), .sld_instance_index(0), .instance_id("RATE"),
		.probe_width(20), .source_width(1), .source_initial_value("0"), .enable_metastability("NO"))
		rate_probe (.probe(rate), .source());

	// LEDR[9]: codec is delivering samples at about 48 kHz
	assign LEDR[9] = (rate > 20'd47000) & (rate < 20'd49000);

	// LEDR[7:0]: input level bar, 6 dB per LED, LEDR[8]: clipping
	level_meter level (.clk(CLOCK_50), .reset, .in_valid(rx_in_valid & rx_in_ready), .sample(rx_in),
		.bar(LEDR[7:0]), .clip(LEDR[8]));
endmodule
