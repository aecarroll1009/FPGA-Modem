`timescale 1ns/1ps

// Deframer testbench: sends a short frame one bit at a time and checks the bytes written to RAM
module deframer_tb;
	logic clk = 0, reset = 1, arm = 0, bit_valid = 0, rx_bit = 0;
	logic [13:0] wr_addr, length, count;
	logic [7:0] wr_data;
	logic wr_en, done;
	logic [1:0] state;

	// 2 preamble bytes, sync word, length of 3, 3 payload bytes, 1 tail byte
	logic [95:0] frame = {16'hFFFF, 32'h1ACFFC1D, 16'd3, 24'hA53C81, 8'h00};
	// Same thing with a length of 0
	logic [71:0] empty_frame = {16'hFFFF, 32'h1ACFFC1D, 16'd0, 8'h00};

	deframer dut (.*);

	always #5 clk = ~clk;

	// Pretend RAM that catches whatever the deframer writes
	logic [7:0] ram [0:15];
	int writes = 0;
	always @(posedge clk)
		if (wr_en) begin
			ram[wr_addr] = wr_data;
			writes = writes + 1;
		end

	initial begin
		repeat (2000) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		// reset goes to idle
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;
		#1;
		if (state !== 0) $fatal(1, "reset: expected state=0, got %0d", state);
		if (done !== 0) $fatal(1, "reset: expected done=0, got %b", done);

		// a frame sent before arm is ignored
		for (int k = 95; k >= 0; k--) begin
			@(negedge clk) bit_valid = 1; rx_bit = frame[k];
		end
		@(negedge clk) bit_valid = 0;
		if (state !== 0) $fatal(1, "not armed: expected state=0, got %0d", state);
		if (writes !== 0) $fatal(1, "not armed: expected 0 writes, got %0d", writes);

		// arm starts searching
		@(negedge clk) arm = 1;
		@(negedge clk) arm = 0;
		if (state !== 1) $fatal(1, "arm: expected state=1, got %0d", state);

		// send the frame with gaps between the bits, like the real receiver
		for (int k = 95; k >= 0; k--) begin
			@(negedge clk) bit_valid = 1; rx_bit = frame[k];
			@(negedge clk) bit_valid = 0;
			if (k == 32 && state !== 2) $fatal(1, "after length: expected state=2, got %0d", state);
			if (k == 9 && done !== 0) $fatal(1, "done went high one bit too early");
			if (k == 8 && done !== 1) $fatal(1, "done did not go high after the last payload bit");
			repeat (2) @(negedge clk);
		end
		if (state !== 3) $fatal(1, "frame: expected state=3, got %0d", state);
		if (length !== 3) $fatal(1, "frame: expected length=3, got %0d", length);
		if (count !== 3) $fatal(1, "frame: expected count=3, got %0d", count);
		if (writes !== 3) $fatal(1, "frame: expected 3 writes, got %0d", writes);
		if (ram[0] !== 8'hA5) $fatal(1, "byte 0: expected A5, got %h", ram[0]);
		if (ram[1] !== 8'h3C) $fatal(1, "byte 1: expected 3C, got %h", ram[1]);
		if (ram[2] !== 8'h81) $fatal(1, "byte 2: expected 81, got %h", ram[2]);

		// arm again clears the old frame
		@(negedge clk) arm = 1;
		@(negedge clk) arm = 0;
		if (done !== 0) $fatal(1, "re-arm: expected done=0, got %b", done);
		if (count !== 0) $fatal(1, "re-arm: expected count=0, got %0d", count);

		// a length of 0 finishes without writing anything
		for (int k = 71; k >= 0; k--) begin
			@(negedge clk) bit_valid = 1; rx_bit = empty_frame[k];
		end
		@(negedge clk) bit_valid = 0;
		if (done !== 1) $fatal(1, "empty frame: expected done=1, got %b", done);
		if (writes !== 3) $fatal(1, "empty frame: something was written to RAM");

		$display("PASS: deframer");
		$finish;
	end
endmodule
