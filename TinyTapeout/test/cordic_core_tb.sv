`timescale 1ns/1ps

// CORDIC testbench: rotates (1000, 0) by a few angles, the result is 1.647 times bigger.
// Then rotates the biggest input by every angle to check that nothing overflows
module cordic_core_tb;
	logic clk = 0, reset = 1, start = 0;
	logic signed [11:0] x_in = 1000, y_in = 0;
	logic signed [11:0] z_in = 0;
	logic busy, done;
	logic signed [11:0] x_out, y_out;

	cordic_core dut (.*);

	always #5 clk = ~clk;

	// Angles to try and the expected answers, 2^12 is a full circle
	int angle [0:6];
	int x_exp [0:6];
	int y_exp [0:6];
	initial begin
		angle[0] = 0;     x_exp[0] = 1647; y_exp[0] = 0;
		angle[1] = 341;   x_exp[1] = 1426; y_exp[1] = 823; // 30 degrees
		angle[2] = 512;   x_exp[2] = 1164; y_exp[2] = 1164; // 45 degrees
		angle[3] = 1024;  x_exp[3] = 0;    y_exp[3] = 1647; // 90 degrees
		angle[4] = -341;  x_exp[4] = 1426; y_exp[4] = -823;
		angle[5] = -512;  x_exp[5] = 1164; y_exp[5] = -1164;
		angle[6] = -1024; x_exp[6] = 0;    y_exp[6] = -1647;
	end
	int clocks;
	int size; // Distance from the center, squared

	initial begin
		repeat (50000) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (2) @(posedge clk); #1;
		if (busy !== 0) $fatal(1, "reset: expected busy=0, got %b", busy);
		if (done !== 0) $fatal(1, "reset: expected done=0, got %b", done);
		@(negedge clk) reset = 0;

		for (int k = 0; k < 7; k++) begin
			@(negedge clk) start = 1; z_in = angle[k];
			@(negedge clk) start = 0;
			if (busy !== 1) $fatal(1, "angle %0d: expected busy=1, got %b", angle[k], busy);

			// count the clocks until done
			clocks = 0;
			while (!done) begin
				@(negedge clk);
				clocks = clocks + 1;
			end
			if (clocks !== 8) $fatal(1, "angle %0d: expected 8 clocks, got %0d", angle[k], clocks);
			if (busy !== 0) $fatal(1, "angle %0d: still busy when done", angle[k]);

			// the answer is not exact so allow 20 either way
			if (x_out < x_exp[k] - 20 || x_out > x_exp[k] + 20)
				$fatal(1, "angle %0d: expected x about %0d, got %0d", angle[k], x_exp[k], x_out);
			if (y_out < y_exp[k] - 20 || y_out > y_exp[k] + 20)
				$fatal(1, "angle %0d: expected y about %0d, got %0d", angle[k], y_exp[k], y_out);

			// done is only high for one clock
			@(negedge clk);
			if (done !== 0) $fatal(1, "angle %0d: done stayed high", angle[k]);
		end

		// the biggest input is -128 * 8, and it should end up 1024 * 1.647 = 1686 from the center
		x_in = -1024;
		for (int a = -1024; a <= 1024; a++) begin
			@(negedge clk) start = 1; z_in = a;
			@(negedge clk) start = 0;
			while (!done) @(negedge clk);
			size = x_out * x_out + y_out * y_out;
			if (size < 1666 * 1666 || size > 1706 * 1706)
				$fatal(1, "biggest input, angle %0d: got %0d %0d", a, x_out, y_out);
			@(negedge clk);
		end

		$display("PASS: cordic_core");
		$finish;
	end
endmodule
