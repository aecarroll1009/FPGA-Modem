`timescale 1ns/1ps

// CIC decimator testbench: every 8th sample should give the average of the last 32,
// which is checked against the samples added up the long way
module cic_decimate_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic signed [16:0] in_i = 0, in_q = 0;
	logic out_valid;
	logic signed [16:0] out_i, out_q;

	cic_decimate dut (.*);

	always #5 clk = ~clk;

	int last_i [0:31]; // Last 32 samples
	int last_q [0:31];
	int sum_i, sum_q;
	int outputs = 0;
	always @(posedge clk)
		if (out_valid) outputs = outputs + 1;

	// Send one sample, then check the output
	task send(input int i, input int q, input logic expect_out);
		for (int k = 31; k > 0; k--) begin
			last_i[k] = last_i[k-1];
			last_q[k] = last_q[k-1];
		end
		last_i[0] = i;
		last_q[0] = q;
		sum_i = 0;
		sum_q = 0;
		for (int k = 0; k < 32; k++) begin
			sum_i = sum_i + last_i[k];
			sum_q = sum_q + last_q[k];
		end

		@(negedge clk);
		in_i = i;
		in_q = q;
		in_valid = 1;
		@(negedge clk) in_valid = 0;
		if (out_valid !== expect_out) $fatal(1, "expected out_valid=%b, got %b", expect_out, out_valid);
		if (expect_out && (out_i !== (sum_i >>> 5) || out_q !== (sum_q >>> 5)))
			$fatal(1, "expected %0d %0d, got %0d %0d", sum_i >>> 5, sum_q >>> 5, out_i, out_q);

		// the input should be ignored while in_valid is low
		in_i = 12345;
		repeat ($urandom_range(0, 3)) @(negedge clk);
	endtask

	initial begin
		for (int k = 0; k < 32; k++) begin
			last_i[k] = 0;
			last_q[k] = 0;
		end
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;

		// random samples
		for (int n = 0; n < 4000; n++)
			send($signed($urandom_range(0, 131071)) - 65536, $signed($urandom_range(0, 131071)) - 65536, n % 8 == 7);

		// biggest and smallest inputs for long enough that the totals wrap around many times
		for (int n = 0; n < 1000; n++)
			send(65535, -65536, n % 8 == 7);
		if (out_i !== 65535 || out_q !== -65536) $fatal(1, "full scale: got %0d %0d", out_i, out_q);

		@(negedge clk);
		if (outputs !== 625) $fatal(1, "expected 625 outputs, got %0d", outputs);
		$display("PASS: cic_decimate");
		$finish;
	end
endmodule
