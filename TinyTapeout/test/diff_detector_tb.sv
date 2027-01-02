`timescale 1ns/1ps

// Differential detector testbench: a phase flip should give a 1, no flip should give a 0
module diff_detector_tb;
	logic clk = 0, reset = 1, sym_valid = 0;
	logic signed [16:0] sym_i = 0, sym_q = 0;
	logic bit_valid, rx_bit, det_valid;
	logic signed [16:0] det_i, det_q;

	diff_detector dut (.*);

	always #5 clk = ~clk;

	initial begin
		repeat (100) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (2) @(posedge clk); #1;
		if (bit_valid !== 0) $fatal(1, "reset: expected bit_valid=0, got %b", bit_valid);

		// first symbol, its bit means nothing
		@(negedge clk) reset = 0; sym_valid = 1; sym_i = 10000; sym_q = 0;

		// same symbol again is a 0, det_i is 10000 * 10000 / 2^18 = 381
		@(negedge clk) sym_i = 10000; sym_q = 0;
		@(posedge clk); #1;
		if (bit_valid !== 1) $fatal(1, "same: expected bit_valid=1, got %b", bit_valid);
		if (det_valid !== 1) $fatal(1, "same: expected det_valid=1, got %b", det_valid);
		if (rx_bit !== 0) $fatal(1, "same: expected rx_bit=0, got %b", rx_bit);
		if (det_i !== 381) $fatal(1, "same: expected det_i=381, got %0d", det_i);
		if (det_q !== 0) $fatal(1, "same: expected det_q=0, got %0d", det_q);

		// flipped is a 1
		@(negedge clk) sym_i = -10000; sym_q = 0;
		@(posedge clk); #1;
		if (rx_bit !== 1) $fatal(1, "flip: expected rx_bit=1, got %b", rx_bit);
		if (det_i !== -382) $fatal(1, "flip: expected det_i=-382, got %0d", det_i);

		// staying flipped is a 0
		@(negedge clk) sym_i = -10000; sym_q = 0;
		@(posedge clk); #1;
		if (rx_bit !== 0) $fatal(1, "stay flipped: expected rx_bit=0, got %b", rx_bit);

		// no valid symbol, so no bit, and this value should not be remembered
		@(negedge clk) sym_valid = 0; sym_i = 10000; sym_q = 10000;
		@(posedge clk); #1;
		if (bit_valid !== 0) $fatal(1, "gap: expected bit_valid=0, got %b", bit_valid);

		// a small turn from the symbol before the gap is still a 0
		@(negedge clk) sym_valid = 1; sym_i = -9000; sym_q = -4000;
		@(posedge clk); #1;
		if (rx_bit !== 0) $fatal(1, "small turn: expected rx_bit=0, got %b", rx_bit);

		// a flip plus a small turn is still a 1
		@(negedge clk) sym_i = 10000; sym_q = 0;
		@(posedge clk); #1;
		if (rx_bit !== 1) $fatal(1, "flip and turn: expected rx_bit=1, got %b", rx_bit);

		// a quarter turn shows up in det_q
		@(negedge clk) sym_i = 0; sym_q = 10000;
		@(posedge clk); #1;
		if (det_i !== 0) $fatal(1, "quarter turn: expected det_i=0, got %0d", det_i);
		if (det_q !== 381) $fatal(1, "quarter turn: expected det_q=381, got %0d", det_q);

		// symbols on the Q axis flip too
		@(negedge clk) sym_i = 0; sym_q = -10000;
		@(posedge clk); #1;
		if (rx_bit !== 1) $fatal(1, "Q flip: expected rx_bit=1, got %b", rx_bit);

		// biggest values should not overflow
		@(negedge clk) sym_i = -65536; sym_q = -65536;
		@(negedge clk) sym_i = -65536; sym_q = -65536;
		@(posedge clk); #1;
		if (rx_bit !== 0) $fatal(1, "max: expected rx_bit=0, got %b", rx_bit);
		if (det_i !== 32768) $fatal(1, "max: expected det_i=32768, got %0d", det_i);

		$display("PASS: diff_detector");
		$finish;
	end
endmodule
