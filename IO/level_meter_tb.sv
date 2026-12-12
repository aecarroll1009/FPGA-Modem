`timescale 1ns/1ps

// Level meter testbench: the LEDs should show the biggest sample out of every 4800
module level_meter_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic signed [15:0] sample = 0;
	logic [7:0] bar;
	logic clip;

	level_meter dut (.*);

	always #5 clk = ~clk;

	initial begin
		repeat (40000) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (2) @(posedge clk); #1;
		if (bar !== 0) $fatal(1, "reset: expected bar=0, got %b", bar);
		if (clip !== 0) $fatal(1, "reset: expected clip=0, got %b", clip);

		// one sample of -600 and the rest are quiet, its size is above 128, 256, and 512
		@(negedge clk) reset = 0; in_valid = 1; sample = -600;
		@(negedge clk) sample = -10;
		repeat (4798) @(posedge clk); #1;
		if (bar !== 0) $fatal(1, "changed before 4800 samples, got %b", bar);
		@(posedge clk); #1;
		if (bar !== 8'b00000111) $fatal(1, "-600: expected 00000111, got %b", bar);
		if (clip !== 0) $fatal(1, "-600: expected clip=0, got %b", clip);

		// all quiet turns them off
		repeat (4800) @(posedge clk); #1;
		if (bar !== 0) $fatal(1, "quiet: expected 00000000, got %b", bar);

		// most negative number, and it is the very last sample
		repeat (4799) @(posedge clk);
		@(negedge clk) sample = -32768;
		@(posedge clk); #1;
		if (bar !== 8'b11111111) $fatal(1, "max: expected 11111111, got %b", bar);
		if (clip !== 1) $fatal(1, "max: expected clip=1, got %b", clip);

		// holds when there are no samples
		@(negedge clk) in_valid = 0; sample = 0;
		repeat (5000) @(posedge clk); #1;
		if (bar !== 8'b11111111) $fatal(1, "no samples: bar changed to %b", bar);

		$display("PASS: level_meter");
		$finish;
	end
endmodule
