`timescale 1ns/1ps

// Deframer testbench: sends short frames one bit at a time and checks the bytes that come out.
// Then sends random bits with lots of almost correct sync words, and checks that the real one is found
module deframer_tb;
	logic clk = 0, reset = 1, arm = 0, bit_valid = 0, rx_bit = 0;
	logic [7:0] data;
	logic new_byte, receiving;

	deframer dut (.*);

	always #5 clk = ~clk;

	// Catch every byte
	logic [7:0] got [0:15];
	int bytes = 0;
	always @(new_byte)
		if (!reset) begin
			#1;
			got[bytes % 16] = data;
			bytes = bytes + 1;
		end

	// The testbench looks for the sync word the simple way, by keeping the last 32 bits
	logic [31:0] last_32;
	logic expected;
	task send(input logic b);
		@(negedge clk) bit_valid = 1; rx_bit = b;
		@(negedge clk) bit_valid = 0;
		last_32 = {last_32[30:0], b};
		if (last_32 == 32'h1ACFFC1D) expected = 1;
		if (receiving !== expected) $fatal(1, "expected receiving=%b, got %b after %h", expected, receiving, last_32);
		repeat ($urandom_range(0, 2)) @(negedge clk);
	endtask

	task restart();
		@(negedge clk) arm = 1;
		@(negedge clk) arm = 0;
		if (receiving !== 0) $fatal(1, "arm: expected receiving=0, got %b", receiving);
		last_32 = 32'hFFFFFFFF;
		expected = 0;
		bytes = 0;
	endtask

	// 2 preamble bytes, sync word, length of 3, 3 payload bytes, 1 tail byte
	logic [95:0] frame = {16'hFFFF, 32'h1ACFFC1D, 16'd3, 24'hA53C81, 8'h00};
	logic [31:0] sync_word = 32'h1ACFFC1D;
	int length;

	initial begin
		last_32 = 32'hFFFFFFFF;
		expected = 0;
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;

		// two frames, the first right after reset and the second after arm
		for (int t = 0; t < 2; t++) begin
			for (int k = 95; k >= 0; k--) send(frame[k]);
			if (bytes !== 6) $fatal(1, "frame %0d: expected 6 bytes, got %0d", t, bytes);
			for (int k = 0; k < 6; k++)
				if (got[k] !== frame[47 - 8 * k -: 8])
					$fatal(1, "frame %0d byte %0d: expected %h, got %h", t, k, frame[47 - 8 * k -: 8], got[k]);
			restart();
		end

		// pieces of the sync word with a wrong bit after them, in a random order, then the real one
		repeat (300) begin
			repeat (20) begin
				length = $urandom_range(0, 31);
				for (int k = 31; k > 31 - length; k--) send(sync_word[k]);
				send(~sync_word[31 - length]);
			end
			for (int k = 31; k >= 0; k--) send(sync_word[k]);
			if (receiving !== 1) $fatal(1, "missed the sync word");
			restart();
		end

		$display("PASS: deframer");
		$finish;
	end
endmodule
