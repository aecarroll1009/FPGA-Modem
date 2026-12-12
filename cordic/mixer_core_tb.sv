`timescale 1ns/1ps

// Mixer testbench: a constant input should get rotated backwards by 45 degrees more every sample
module mixer_core_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic [23:0] phase_inc = 24'h200000; // 2^24 is a full circle, so this is 45 degrees
	logic signed [15:0] xi = 10000, xq = 0;
	logic in_ready, out_valid;
	logic signed [16:0] mix_i, mix_q;

	mixer_core dut (.*);

	always #5 clk = ~clk;

	// Expected answers for 0, -45, -90, ... degrees, 1.647 times bigger than the input
	int i_exp [0:8] = '{16468, 11644, 0, -11644, -16468, -11644, 0, 11644, 16468};
	int q_exp [0:8] = '{0, -11644, -16468, -11644, 0, 11644, 16468, 11644, 0};

	initial begin
		repeat (500) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;

		// 9 samples goes all the way around once
		for (int k = 0; k < 9; k++) begin
			@(negedge clk);
			if (in_ready !== 1) $fatal(1, "sample %0d: expected in_ready=1, got %b", k, in_ready);
			in_valid = 1;
			@(negedge clk) in_valid = 0;
			if (in_ready !== 0) $fatal(1, "sample %0d: expected in_ready=0 while busy, got %b", k, in_ready);

			// the answer is not exact so allow 20 either way
			while (!out_valid) @(negedge clk);
			if (mix_i < i_exp[k] - 20 || mix_i > i_exp[k] + 20)
				$fatal(1, "sample %0d: expected I about %0d, got %0d", k, i_exp[k], mix_i);
			if (mix_q < q_exp[k] - 20 || mix_q > q_exp[k] + 20)
				$fatal(1, "sample %0d: expected Q about %0d, got %0d", k, q_exp[k], mix_q);

			// waiting between samples should not turn it any further
			repeat (5) @(negedge clk);
		end

		$display("PASS: mixer_core");
		$finish;
	end
endmodule
