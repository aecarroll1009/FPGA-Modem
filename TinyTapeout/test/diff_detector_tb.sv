`timescale 1ns/1ps

// Differential detector testbench: a phase flip should give a 1, no flip should give a 0.
// Random symbols are checked against the sign of I*I' + Q*Q' done with a normal multiply
module diff_detector_tb;
	logic clk = 0, reset = 1, sym_valid = 0;
	logic signed [7:0] sym_i = 0, sym_q = 0;
	logic bit_valid, rx_bit;
	logic signed [7:0] prev_i, prev_q;

	diff_detector dut (.*);

	always #5 clk = ~clk;

	// Count the bits that come out
	int bits = 0, symbols = 0;
	always @(posedge clk)
		if (bit_valid) bits = bits + 1;

	// Send one symbol, wait for its bit, and check it
	int clocks;
	task send(input int i, input int q, input logic expected, input string name);
		@(negedge clk);
		sym_i = i;
		sym_q = q;
		sym_valid = 1;
		symbols = symbols + 1;
		@(negedge clk) sym_valid = 0;
		clocks = 1;
		while (!bit_valid && clocks < 100) begin
			@(negedge clk);
			clocks = clocks + 1;
		end
		if (clocks !== 17) $fatal(1, "%s: expected the bit after 17 clocks, got %0d", name, clocks);
		if (prev_i !== i || prev_q !== q) $fatal(1, "%s: expected to remember %0d %0d, got %0d %0d", name, i, q, prev_i, prev_q);
		if (rx_bit !== expected) $fatal(1, "%s: expected rx_bit=%b, got %b (%0d %0d)", name, expected, rx_bit, i, q);
	endtask

	// Picks a random number, sometimes the biggest or smallest one
	function int pick();
		case ($urandom_range(0, 9))
			0: return 127;
			1: return -128;
			2: return 0;
			default: return $signed($urandom_range(0, 255)) - 128;
		endcase
	endfunction

	// Stops at the 8-bit max and min
	function int limit(input int x);
		if (x > 127) return 127;
		if (x < -128) return -128;
		return x;
	endfunction

	int i, q, last_i, last_q;
	longint dot;

	initial begin
		repeat (2) @(posedge clk); #1;
		if (bit_valid !== 0) $fatal(1, "reset: expected bit_valid=0, got %b", bit_valid);
		@(negedge clk) reset = 0;

		send(100, 0, 0, "first");
		send(100, 0, 0, "same");
		send(-100, 0, 1, "flip");
		send(-100, 0, 0, "stay flipped");

		// no valid symbol, so no bit
		repeat (200) @(negedge clk);
		if (bits !== 4) $fatal(1, "gap: expected 4 bits, got %0d", bits);

		send(-90, -40, 0, "small turn");
		send(100, 0, 1, "flip and turn");
		send(0, 100, 0, "quarter turn");
		send(0, -100, 1, "Q flip");
		send(-128, -128, 0, "max");
		send(-128, -128, 0, "max again");
		send(127, 127, 1, "max flip");

		last_i = 127;
		last_q = 127;
		for (int k = 0; k < 5000; k++) begin
			if (k % 2) begin
				// close to a quarter turn, so the sign comes down to the lowest bits
				i = limit(-last_q + $signed($urandom_range(0, 2)) - 1);
				q = limit(last_i + $signed($urandom_range(0, 2)) - 1);
			end else begin
				i = pick();
				q = pick();
			end
			dot = longint'(i) * last_i + longint'(q) * last_q;
			send(i, q, dot < 0, "random");
			last_i = i;
			last_q = q;
		end

		@(negedge clk);
		if (bits !== symbols) $fatal(1, "expected %0d bits, got %0d", symbols, bits);
		$display("PASS: diff_detector");
		$finish;
	end
endmodule
