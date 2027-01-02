`timescale 1ns/1ps

// Average filter testbench: every 8th sample should give the sum of the last 32,
// which is checked against the samples added up in the testbench
module average_filter_tb;
	logic clk = 0, reset = 1, take_i = 0, take_q = 0, negative = 0;
	logic signed [8:0] product = 0;
	logic out_valid;
	logic signed [7:0] out_i, out_q;

	average_filter dut (.*);

	always #5 clk = ~clk;

	int outputs = 0;
	always @(posedge clk)
		if (out_valid) outputs = outputs + 1;

	// Sums of 8 samples, 0 is the newest
	int sum_i [0:3];
	int sum_q [0:3];
	int want_i, want_q;

	// Puts a number on product and negative, using either one for the minus sign
	task put(input int x);
		negative = $urandom_range(0, 1);
		if (negative) product = -x;
		else product = x;
	endtask

	// Sends 8 samples between -limit and limit, then checks the output
	int i, q;
	task send_8(input int limit, input logic same);
		for (int k = 3; k > 0; k--) begin
			sum_i[k] = sum_i[k-1];
			sum_q[k] = sum_q[k-1];
		end
		sum_i[0] = 0;
		sum_q[0] = 0;
		for (int k = 0; k < 8; k++) begin
			i = limit;
			q = -limit;
			if (!same) begin
				i = $signed($urandom_range(0, 2 * limit)) - limit;
				q = $signed($urandom_range(0, 2 * limit)) - limit;
			end
			sum_i[0] = sum_i[0] + i;
			sum_q[0] = sum_q[0] + q;
			@(negedge clk) take_i = 1; put(i);
			@(negedge clk) take_i = 0; take_q = 1; put(q);
			@(negedge clk) take_q = 0;
			repeat (5) @(negedge clk);
		end

		// each sum of 8 loses its lowest 4 bits, and the total loses 2 more
		want_i = 0;
		want_q = 0;
		for (int k = 0; k < 4; k++) begin
			want_i = want_i + (sum_i[k] >>> 4);
			want_q = want_q + (sum_q[k] >>> 4);
		end
		if (out_i !== (want_i >>> 2) || out_q !== (want_q >>> 2))
			$fatal(1, "expected %0d %0d, got %0d %0d", want_i >>> 2, want_q >>> 2, out_i, out_q);
	endtask

	initial begin
		for (int k = 0; k < 4; k++) begin
			sum_i[k] = 0;
			sum_q[k] = 0;
		end
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;

		repeat (500) send_8(254, 0);
		repeat (20) send_8(254, 1);
		repeat (20) send_8(3, 0);
		if (outputs !== 540) $fatal(1, "expected 540 outputs, got %0d", outputs);

		$display("PASS: average_filter");
		$finish;
	end
endmodule
