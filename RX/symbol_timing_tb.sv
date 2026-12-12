`timescale 1ns/1ps

// Symbol timing testbench: each symbol is 4 samples and one of them is the loudest,
// so the module should keep the loudest one, and follow it when it moves
module symbol_timing_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic signed [16:0] in_i = 0, in_q = 0;
	logic sym_valid;
	logic signed [16:0] sym_i, sym_q;

	// only 4 votes so the test is short
	symbol_timing #(.VOTES(4)) dut (.*);

	always #5 clk = ~clk;

	// Count the symbols that come out
	int symbols = 0;
	always @(posedge clk)
		if (sym_valid) symbols = symbols + 1;

	// Makes the samples, peak says which of the 4 is the loudest
	logic [1:0] n = 0, peak = 2, offset;
	assign offset = n - peak;
	always @(negedge clk)
		if (!reset && in_valid) n = n + 1;
	always_comb begin
		if (offset == 0) in_i = 1000;
		else if (offset == 2) in_i = 200;
		else in_i = 600;
		in_q = -in_i;
	end

	initial begin
		repeat (500) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		// nothing comes out without samples
		repeat (2) @(posedge clk);
		@(negedge clk) #1 reset = 0;
		repeat (10) @(posedge clk);
		if (symbols !== 0) $fatal(1, "no input: expected 0 symbols, got %0d", symbols);

		// loudest is already the one being kept, so 40 samples give 10 symbols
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
		repeat (40) @(posedge clk); #1;
		if (sym_i !== 1000) $fatal(1, "late: did not move later, got sym_i=%0d", sym_i);

		// loudest moves back one sample earlier
		@(negedge clk) #1 peak = 2;
		repeat (40) @(posedge clk); #1;
		if (sym_i !== 1000) $fatal(1, "early: did not move earlier, got sym_i=%0d", sym_i);

		$display("PASS: symbol_timing");
		$finish;
	end
endmodule
