`timescale 1ns/1ps

// Symbol timing testbench: each symbol is 4 samples and one of them is the loudest,
// so the module should keep the loudest one, and follow it when it moves
module symbol_timing_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic signed [16:0] in_i = 0, in_q = 0;
	logic sym_valid;
	logic signed [16:0] sym_i, sym_q;

	symbol_timing dut (.*);

	always #5 clk = ~clk;

	// Count the symbols that come out
	int symbols = 0;
	always @(posedge clk)
		if (sym_valid) symbols = symbols + 1;

	// Makes the samples, peak says which of the 4 is the loudest
	logic [1:0] n = 0, peak = 2, offset;
	logic tie = 0, full = 0; // All 4 the same, or the loudest at the most negative value
	assign offset = n - peak;
	always @(negedge clk)
		if (!reset && in_valid) n = n + 1;
	always_comb begin
		if (tie) in_i = 500;
		else if (offset == 0) in_i = full ? -65536 : 1000;
		else if (offset == 2) in_i = 200;
		else in_i = 600;
		in_q = full ? in_i : -in_i;
	end

	initial begin
		repeat (2000) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		// nothing comes out without samples
		repeat (2) @(posedge clk);
		@(negedge clk) #1 reset = 0;
		repeat (10) @(posedge clk);
		if (symbols !== 0) $fatal(1, "no input: expected 0 symbols, got %0d", symbols);

		// loudest is one before the first pick, so it moves there and 40 samples give 10 symbols
		@(negedge clk) #1 in_valid = 1;
		repeat (40) @(posedge clk);
		@(negedge clk) #1 in_valid = 0;
		repeat (3) @(posedge clk);
		if (symbols !== 10) $fatal(1, "centered: expected 10 symbols, got %0d", symbols);
		if (sym_i !== 1000) $fatal(1, "centered: expected sym_i=1000, got %0d", sym_i);
		if (sym_q !== -1000) $fatal(1, "centered: expected sym_q=-1000, got %0d", sym_q);

		// loudest moves one sample later
		peak = 3;
		@(negedge clk) #1 in_valid = 1;
		repeat (6) @(posedge clk); #1;
		if (sym_i !== 600) $fatal(1, "late: should still be on the old spot, got %0d", sym_i);
		repeat (150) @(posedge clk); #1;
		if (sym_i !== 1000) $fatal(1, "late: did not move later, got sym_i=%0d", sym_i);

		// loudest moves back one sample earlier
		@(negedge clk) #1 peak = 2;
		repeat (150) @(posedge clk); #1;
		if (sym_i !== 1000) $fatal(1, "early: did not move earlier, got sym_i=%0d", sym_i);

		// loudest moves half a symbol, so the samples on either side of the old spot are the same
		@(negedge clk) #1 peak = 0;
		repeat (150) @(posedge clk); #1;
		if (sym_i !== 1000) $fatal(1, "half symbol: did not move, got sym_i=%0d", sym_i);

		// a tie should not move it, so after a while with no loudest it is still on the same spot
		@(negedge clk) #1 tie = 1;
		repeat (1000) @(posedge clk);
		@(negedge clk) #1 tie = 0;
		repeat (6) @(posedge clk); #1;
		if (sym_i !== 1000) $fatal(1, "tie: should not have moved, got sym_i=%0d", sym_i);

		// the most negative input has to count as loud, not wrap around
		@(negedge clk) #1 full = 1;
		repeat (150) @(posedge clk); #1;
		if (sym_i !== -65536) $fatal(1, "full scale: expected sym_i=-65536, got %0d", sym_i);

		$display("PASS: symbol_timing");
		$finish;
	end
endmodule
