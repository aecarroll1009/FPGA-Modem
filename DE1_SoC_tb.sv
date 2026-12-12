`timescale 1ns/1ps

// Top level testbench: sends a short DBPSK frame into Mic In, then plays it back out Line Out
// Run it in ModelSim with "do DE1_SoC.do"
module DE1_SoC_tb;
	logic CLOCK_50 = 0, CLOCK2_50;
	logic [3:0] KEY = 4'b1110; // KEY[0] starts held down to reset
	logic [9:0] SW = 0;
	logic [9:0] LEDR;
	logic [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
	logic [7:0] VGA_R, VGA_G, VGA_B;
	logic VGA_BLANK_N, VGA_CLK, VGA_HS, VGA_SYNC_N, VGA_VS;
	logic FPGA_I2C_SCLK;
	wire FPGA_I2C_SDAT;
	logic AUD_XCK, AUD_DACDAT;
	logic AUD_DACLRCK, AUD_ADCLRCK = 0, AUD_BCLK = 0, AUD_ADCDAT = 0;

	DE1_SoC dut (.*);

	always #10 CLOCK_50 = ~CLOCK_50;
	assign CLOCK2_50 = CLOCK_50;
	assign AUD_DACLRCK = AUD_ADCLRCK;
	pullup (FPGA_I2C_SDAT);

	// All 6 HEX displays together, and the words they should spell
	logic [41:0] word;
	assign word = {HEX5, HEX4, HEX3, HEX2, HEX1, HEX0};
	logic [41:0] IDLE   = {7'b1111001, 7'b0100001, 7'b1000111, 7'b0000110, 7'b1111111, 7'b1111111};
	logic [41:0] SEARCH = {7'b0010010, 7'b0000110, 7'b0001000, 7'b0101111, 7'b1000110, 7'b0001001};
	logic [41:0] RECEI  = {7'b0101111, 7'b0000110, 7'b1000110, 7'b0000110, 7'b1111001, 7'b1111111};
	logic [41:0] DONE   = {7'b0100001, 7'b0100011, 7'b0101011, 7'b0000110, 7'b1111111, 7'b1111111};

	// Same format as PC/make_frame.py but shorter, the 3 bytes should play as 32124, 6652, -32124
	// 6 preamble bytes, sync word, length of 3, 3 payload bytes, 1 tail byte
	logic [127:0] frame = {48'hFFFFFFFFFFFF, 32'h1ACFFC1D, 16'd3, 24'h80A500, 8'h00};
	int expected [0:2] = '{32124, 6652, -32124};

	// Pretend codec, each loop sends one Mic In sample and catches one Line Out sample
	// It runs at 167 kHz instead of 48 kHz so the simulation is shorter
	logic sending = 0;
	int n = 0; // Samples of the frame sent so far, 32 for each bit
	int phase = 1;
	int played = 0; // Line Out samples that were not silent
	logic signed [23:0] adc = 0, dac = 0;
	initial begin
		forever begin
			// a 1 flips the phase of the 10.7 kHz carrier
			adc = 0;
			if (sending) begin
				if (n % 32 == 0 && frame[127 - n / 32]) phase = -phase;
				adc = $rtoi(8000.0 * phase * $cos(2.0 * 3.14159265 * 10700.0 * n / 48000.0)) * 256;
				n = n + 1;
				if (n == 128 * 32) sending = 0;
			end

			// left channel then right channel, 24 bits each plus 1 extra, top bit first
			for (int k = 0; k < 50; k++) begin
				AUD_ADCLRCK = (k < 25);
				AUD_ADCDAT = (k % 25 < 24) ? adc[23 - k % 25] : 0;
				AUD_BCLK = 0;
				repeat (3) @(negedge CLOCK_50);
				AUD_BCLK = 1;
				if (k < 24) dac[23 - k] = AUD_DACDAT;
				repeat (3) @(negedge CLOCK_50);
			end

			// each byte should come out 12 times
			if (dac != 0) begin
				if (played >= 36) $fatal(1, "Line Out: played more than 36 samples");
				if (dac !== expected[played / 12] * 256)
					$fatal(1, "Line Out sample %0d: expected %0d, got %0d", played, expected[played / 12] * 256, dac);
				played = played + 1;
			end
		end
	end

	// Catch the bytes going into the RAM, and count the white pixels drawn
	logic [7:0] bytes [0:3];
	int writes = 0, white = 0;
	always @(posedge CLOCK_50) begin
		if (dut.ram_wren) begin
			bytes[dut.ram_address] = dut.ram_data;
			writes = writes + 1;
		end
		if (dut.pixel_write) begin
			if (dut.x < 0 || dut.x > 639 || dut.y < 0 || dut.y > 479)
				$fatal(1, "VGA: drew off the screen at (%0d, %0d)", dut.x, dut.y);
			if (dut.pixel_color) white = white + 1;
		end
	end

	initial begin
		repeat (3000000) @(posedge CLOCK_50);
		$fatal(1, "TIMEOUT before the test finished, rx_state is %0d", dut.rx_state);
	end

	initial begin
		// reset, then wait for the screen to finish clearing
		repeat (10) @(negedge CLOCK_50);
		KEY[0] = 1;
		repeat (10) @(negedge CLOCK_50);
		if (word !== IDLE) $fatal(1, "reset: HEX should say IdLE, got %b", word);
		while (dut.plots.clearing) @(negedge CLOCK_50);
		if (white !== 0) $fatal(1, "reset: expected a black screen, got %0d white pixels", white);
		$display("reset ok");

		// playing before anything is received does nothing
		KEY[2] = 0;
		repeat (10) @(negedge CLOCK_50);
		KEY[2] = 1;

		// KEY[3] starts searching
		KEY[3] = 0;
		repeat (10) @(negedge CLOCK_50);
		KEY[3] = 1;
		if (word !== SEARCH) $fatal(1, "KEY[3]: HEX should say SEArCH, got %b", word);
		$display("searching ok");

		// send the frame, and look at all 3 VGA views while it comes in
		sending = 1;
		while (dut.rx_state !== 2) @(negedge CLOCK_50);
		if (word !== RECEI) $fatal(1, "receiving: HEX should say rECEI, got %b", word);
		if (white < 1000) $fatal(1, "VGA: axes were not drawn, only %0d white pixels", white);
		$display("receiving ok");
		SW[1:0] = 1;
		while (dut.rx_count !== 2) @(negedge CLOCK_50);
		SW[1:0] = 2;

		// the whole frame is in the RAM
		while (dut.rx_state !== 3) @(negedge CLOCK_50);
		SW[1:0] = 0;
		repeat (5) @(negedge CLOCK_50);
		if (word !== DONE) $fatal(1, "done: HEX should say donE, got %b", word);
		if (dut.rx_len !== 3) $fatal(1, "done: expected length=3, got %0d", dut.rx_len);
		if (writes !== 3) $fatal(1, "done: expected 3 bytes written, got %0d", writes);
		if (bytes[0] !== 8'h80) $fatal(1, "byte 0: expected 80, got %h", bytes[0]);
		if (bytes[1] !== 8'hA5) $fatal(1, "byte 1: expected A5, got %h", bytes[1]);
		if (bytes[2] !== 8'h00) $fatal(1, "byte 2: expected 00, got %h", bytes[2]);
		if (played !== 0) $fatal(1, "played audio before KEY[2] was pressed");
		$display("frame ok");

		// KEY[2] plays it, 36 samples plus a few extra to make sure it stops
		KEY[2] = 0;
		repeat (10) @(negedge CLOCK_50);
		KEY[2] = 1;
		repeat (45 * 300) @(negedge CLOCK_50);
		if (played !== 36) $fatal(1, "Line Out: expected 36 samples, got %0d", played);
		$display("playback ok");

		// level meter updates every 4800 samples, 8000 is loud enough for 6 LEDs
		while (LEDR[7:0] === 0) @(negedge CLOCK_50);
		if (LEDR[7:0] !== 8'b00111111) $fatal(1, "level meter: expected 00111111, got %b", LEDR[7:0]);
		if (LEDR[8] !== 0) $fatal(1, "level meter: should not be clipping");

		$display("PASS: DE1_SoC");
		$stop;
	end
endmodule
