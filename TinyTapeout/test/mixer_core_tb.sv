`timescale 1ns/1ps

// Mixer testbench: steps through the 8 parts of a circle and checks I and Q in each one.
// Runs at a normal level, then with the input at -128, which has no positive 8-bit match
module mixer_core_tb;
	logic clk = 0, reset = 1, take_i = 0, take_q = 0;
	logic [11:0] phase_inc = 512; // 2^12 is a full circle, so this is 45 degrees
	logic signed [7:0] sample = 0;
	logic signed [8:0] product;
	logic negative;

	mixer_core dut (.*);

	always #5 clk = ~clk;

	// Expected answers as a multiple of the sample, where 2 stands for 1 and 1 stands for 1/2
	int i_exp [0:7];
	int q_exp [0:7];
	initial begin
		i_exp[0] = 2;  q_exp[0] = -1;
		i_exp[1] = 1;  q_exp[1] = -2;
		i_exp[2] = -1; q_exp[2] = -2;
		i_exp[3] = -2; q_exp[3] = -1;
		i_exp[4] = -2; q_exp[4] = 1;
		i_exp[5] = -1; q_exp[5] = 2;
		i_exp[6] = 1;  q_exp[6] = 2;
		i_exp[7] = 2;  q_exp[7] = 1;
	end

	int got;
	task check(input int expected, input string name);
		#1;
		got = product;
		if (negative) got = -got;
		if (got !== expected) $fatal(1, "%s: expected %0d, got %0d", name, expected, got);
	endtask

	initial begin
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;

		// 16 samples goes all the way around twice
		for (int k = 0; k < 16; k++) begin
			if (k < 8) sample = 100;
			else sample = -128;
			@(negedge clk) take_i = 1;
			check(sample * i_exp[k % 8], "I");
			@(negedge clk) take_i = 0; take_q = 1;
			check(sample * q_exp[k % 8], "Q");
			@(negedge clk) take_q = 0;

			// waiting between samples should not turn it any further
			repeat (5) @(negedge clk);
		end

		$display("PASS: mixer_core");
		$finish;
	end
endmodule
