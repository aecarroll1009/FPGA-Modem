`timescale 1ns/1ps

// Decimator testbench: sends 32 samples and checks that only every 8th one comes out
module decimate_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic signed [16:0] in_i = 0, in_q = 0;
	logic out_valid;
	logic signed [16:0] out_i, out_q;

	decimate dut (.*);

	always #5 clk = ~clk;

	initial begin
		repeat (200) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (2) @(posedge clk); #1;
		if (out_valid !== 0) $fatal(1, "reset: expected out_valid=0, got %b", out_valid);

		// one sample, then one idle clock
		for (int k = 1; k <= 32; k++) begin
			@(negedge clk) reset = 0; in_valid = 1; in_i = k; in_q = -k;
			@(posedge clk); #1;
			if (k % 8 == 0) begin
				if (out_valid !== 1) $fatal(1, "sample %0d: expected out_valid=1, got %b", k, out_valid);
				if (out_i !== k) $fatal(1, "sample %0d: expected out_i=%0d, got %0d", k, k, out_i);
				if (out_q !== -k) $fatal(1, "sample %0d: expected out_q=%0d, got %0d", k, -k, out_q);
			end
			else if (out_valid !== 0) $fatal(1, "sample %0d: should have been dropped", k);

			@(negedge clk) in_valid = 0;
			@(posedge clk); #1;
			if (out_valid !== 0) $fatal(1, "after sample %0d: expected out_valid=0, got %b", k, out_valid);
		end

		// reset in the middle starts the count over
		@(negedge clk) in_valid = 1;
		repeat (3) @(negedge clk);
		reset = 1;
		@(negedge clk) reset = 0;
		repeat (7) @(posedge clk); #1;
		if (out_valid !== 0) $fatal(1, "after reset: came out too early");
		@(posedge clk); #1;
		if (out_valid !== 1) $fatal(1, "after reset: expected out_valid=1 on the 8th sample, got %b", out_valid);

		$display("PASS: decimate");
		$finish;
	end
endmodule
