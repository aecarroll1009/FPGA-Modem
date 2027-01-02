`timescale 1ns/1ps

// Mixer testbench: a constant input should get rotated backwards by 45 degrees more every sample
// Runs at a normal level, then with I and then Q clipped at -32768, which has no positive 16-bit match
module mixer_core_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic [23:0] phase_inc = 24'h200000; // 2^24 is a full circle, so this is 45 degrees
	logic signed [15:0] xi = 10000, xq = 0;
	logic in_ready, out_valid;
	logic signed [16:0] mix_i, mix_q;

	mixer_core dut (.*);

	always #5 clk = ~clk;

	int i_want, q_want;

	// Expected answers for an I input of 10000 at 0, -45, -90, ... degrees, 1.647 times bigger than the input
	int i_exp [0:8];
	int q_exp [0:8];
	initial begin
		i_exp[0] = 16468;  q_exp[0] = 0;
		i_exp[1] = 11644;  q_exp[1] = -11644;
		i_exp[2] = 0;      q_exp[2] = -16468;
		i_exp[3] = -11644; q_exp[3] = -11644;
		i_exp[4] = -16468; q_exp[4] = 0;
		i_exp[5] = -11644; q_exp[5] = 11644;
		i_exp[6] = 0;      q_exp[6] = 16468;
		i_exp[7] = 11644;  q_exp[7] = 11644;
		i_exp[8] = 16468;  q_exp[8] = 0;
	end

	initial begin
		repeat (1500) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		for (int t = 0; t < 3; t++) begin
			case (t)
				0: begin xi = 10000; xq = 0; end
				1: begin xi = -32768; xq = 0; end
				default: begin xi = 0; xq = -32768; end
			endcase

			// reset puts the angle back to 0
			reset = 1;
			repeat (2) @(posedge clk);
			@(negedge clk) reset = 0;

			// 9 samples goes all the way around once
			for (int k = 0; k < 9; k++) begin
				@(negedge clk);
				if (in_ready !== 1) $fatal(1, "input %0d sample %0d: expected in_ready=1, got %b", t, k, in_ready);
				in_valid = 1;
				@(negedge clk) in_valid = 0;
				if (in_ready !== 0) $fatal(1, "input %0d sample %0d: expected in_ready=0 while busy, got %b", t, k, in_ready);

				// scale the expected answers to this input
				i_want = (xi * i_exp[k] - xq * q_exp[k]) / 10000;
				q_want = (xi * q_exp[k] + xq * i_exp[k]) / 10000;

				// the answer is not exact so allow 20 either way
				while (!out_valid) @(negedge clk);
				if (mix_i < i_want - 20 || mix_i > i_want + 20)
					$fatal(1, "input %0d sample %0d: expected I about %0d, got %0d", t, k, i_want, mix_i);
				if (mix_q < q_want - 20 || mix_q > q_want + 20)
					$fatal(1, "input %0d sample %0d: expected Q about %0d, got %0d", t, k, q_want, mix_q);

				// waiting between samples should not turn it any further
				repeat (5) @(negedge clk);
			end
		end

		$display("PASS: mixer_core");
		$finish;
	end
endmodule
