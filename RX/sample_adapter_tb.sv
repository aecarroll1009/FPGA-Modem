`timescale 1ns/1ps

// Sample adapter testbench: checks the gain, the clipping, and the valid/ready handshake
module sample_adapter_tb;
	logic clk = 0, reset = 1;
	logic [1:0] gain_sel = 0;
	logic read_ready = 0, in_ready = 1;
	logic signed [23:0] readdata_left = 0;
	logic read, in_valid;
	logic signed [15:0] sample;

	sample_adapter dut (.*);

	always #5 clk = ~clk;

	initial begin
		repeat (100) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (2) @(posedge clk); #1;
		if (in_valid !== 0) $fatal(1, "reset: expected in_valid=0, got %b", in_valid);

		// gain of 1 keeps the top 16 bits
		@(negedge clk) reset = 0; read_ready = 1; readdata_left = 24'h123456;
		#1;
		if (read !== 1) $fatal(1, "read should follow read_ready, got %b", read);
		@(posedge clk); #1;
		if (in_valid !== 1) $fatal(1, "gain 1: expected in_valid=1, got %b", in_valid);
		if (sample !== 16'h1234) $fatal(1, "gain 1: expected 1234, got %h", sample);

		// read_ready stays high an extra clock but it is not a new sample
		@(negedge clk) readdata_left = 24'h777777;
		@(posedge clk); #1;
		if (in_valid !== 0) $fatal(1, "same sample was taken twice");
		if (sample !== 16'h1234) $fatal(1, "extra clock: expected 1234, got %h", sample);

		// gain of 8, and hold the sample while rx_top is busy
		@(negedge clk) read_ready = 0; in_ready = 0;
		@(negedge clk) read_ready = 1; gain_sel = 3; readdata_left = 24'h010000;
		@(negedge clk) read_ready = 0;
		if (sample !== 16'h0800) $fatal(1, "gain 8: expected 0800, got %h", sample);
		repeat (5) @(negedge clk);
		if (in_valid !== 1) $fatal(1, "busy: expected in_valid to stay 1, got %b", in_valid);

		// goes away once rx_top takes it
		in_ready = 1;
		@(posedge clk); #1;
		if (in_valid !== 0) $fatal(1, "taken: expected in_valid=0, got %b", in_valid);

		// too positive stops at the max
		@(negedge clk) read_ready = 1; gain_sel = 1; readdata_left = 24'h400000;
		@(negedge clk) read_ready = 0;
		if (sample !== 32767) $fatal(1, "clip high: expected 32767, got %0d", sample);

		// too negative stops at the min
		@(negedge clk) read_ready = 1; gain_sel = 3; readdata_left = 24'h800000;
		@(negedge clk) read_ready = 0;
		if (sample !== -32768) $fatal(1, "clip low: expected -32768, got %0d", sample);

		// negative number with a gain of 4, -65536 * 4 / 256 = -1024
		@(negedge clk) read_ready = 1; gain_sel = 2; readdata_left = -65536;
		@(negedge clk) read_ready = 0;
		if (sample !== -1024) $fatal(1, "gain 4: expected -1024, got %0d", sample);

		$display("PASS: sample_adapter");
		$finish;
	end
endmodule
