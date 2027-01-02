`timescale 1ns/1ps

// RX chain testbench: sends a tone at the 10.7 kHz carrier, which should come out as a constant
module rx_top_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic [23:0] phase_inc = 24'h391111; // 10.7 kHz, same as DE1_SoC.sv
	logic signed [7:0] sample = 0;
	logic in_ready, out_valid;
	logic signed [11:0] iq_i, iq_q;

	real pi = 3.14159265;
	real freq, amp;

	rx_top dut (.*);

	always #5 clk = ~clk;

	// Count the outputs
	int outputs = 0;
	always @(posedge clk)
		if (out_valid) outputs = outputs + 1;

	initial begin
		repeat (50000) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;

		// 64 samples for each part, 25 clocks apart
		for (int n = 0; n < 192; n++) begin
			// carrier, then the carrier with its phase flipped, then a tone 1500 Hz away
			freq = (n < 128) ? 10700.0 : 12200.0;
			amp = (n >= 64 && n < 128) ? -100.0 : 100.0;

			@(negedge clk);
			if (in_ready !== 1) $fatal(1, "sample %0d: expected in_ready=1, got %b", n, in_ready);
			sample = $rtoi(amp * $cos(2.0 * pi * freq * n / 48000.0));
			in_valid = 1;
			@(negedge clk) in_valid = 0;
			repeat (25) @(negedge clk);

			// half the amplitude times 8 times the CORDIC's 1.647 is about 659, allow 30 for ripple
			if (n == 63) begin
				if (outputs !== 8) $fatal(1, "expected 1 output per 8 samples, got %0d in 64", outputs);
				if (iq_i < 629 || iq_i > 689) $fatal(1, "carrier: expected I about 659, got %0d", iq_i);
				if (iq_q < -30 || iq_q > 30) $fatal(1, "carrier: expected Q about 0, got %0d", iq_q);
			end
			if (n == 127) begin
				if (iq_i < -689 || iq_i > -629) $fatal(1, "flipped: expected I about -659, got %0d", iq_i);
				if (iq_q < -30 || iq_q > 30) $fatal(1, "flipped: expected Q about 0, got %0d", iq_q);
			end
			// the 32 sample average should block this tone
			if (n == 191) begin
				if (iq_i < -30 || iq_i > 30) $fatal(1, "wrong tone: expected I about 0, got %0d", iq_i);
				if (iq_q < -30 || iq_q > 30) $fatal(1, "wrong tone: expected Q about 0, got %0d", iq_q);
			end
		end

		$display("PASS: rx_top");
		$finish;
	end
endmodule
