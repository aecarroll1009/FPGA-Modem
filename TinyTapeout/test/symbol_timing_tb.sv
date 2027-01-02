`timescale 1ns/1ps

// Symbol timing testbench: each symbol is 4 samples and one of them is the loudest,
// so the module should keep the loudest one, and follow it when it moves
module symbol_timing_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic signed [7:0] in_i = 0, in_q = 0;
	logic sym_valid;

	symbol_timing dut (.*);

	always #5 clk = ~clk;

	// Remember the last symbol that was kept
	int symbols = 0, kept = 0;
	always @(posedge clk)
		if (sym_valid) begin
			symbols = symbols + 1;
			kept = in_i;
		end

	// Sends samples, peak says which of the 4 is the loudest
	int n = 0;
	task send(input int count, input int peak, input int loudest);
		repeat (count) begin
			case ((n + 4 - peak) % 4)
				0: in_i = loudest;
				2: in_i = loudest / 5;
				default: in_i = loudest / 2;
			endcase
			in_q = in_i;
			if (in_i != -128) in_q = -in_i;
			@(negedge clk) in_valid = 1;
			@(negedge clk) in_valid = 0;
			repeat (10) @(negedge clk);
			n = n + 1;
		end
	endtask

	// Sends samples that are all the same
	task send_same(input int count);
		repeat (count) begin
			in_i = 50;
			in_q = 50;
			@(negedge clk) in_valid = 1;
			@(negedge clk) in_valid = 0;
			repeat (10) @(negedge clk);
			n = n + 1;
		end
	endtask

	initial begin
		// nothing comes out without samples
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;
		repeat (20) @(posedge clk);
		if (symbols !== 0) $fatal(1, "no input: expected 0 symbols, got %0d", symbols);

		// 40 samples give 10 symbols
		send(40, 3, 100);
		if (symbols !== 10) $fatal(1, "centered: expected 10 symbols, got %0d", symbols);
		if (kept !== 100) $fatal(1, "centered: expected 100, got %0d", kept);

		// loudest moves one sample later
		send(4, 0, 100);
		if (kept !== 50) $fatal(1, "late: should still be on the old spot, got %0d", kept);
		send(100, 0, 100);
		if (kept !== 100) $fatal(1, "late: did not move later, got %0d", kept);

		// loudest moves one sample earlier
		send(100, 3, 100);
		if (kept !== 100) $fatal(1, "early: did not move earlier, got %0d", kept);

		// loudest moves half a symbol, so the samples on either side of the old spot are the same
		send(100, 1, 100);
		if (kept !== 100) $fatal(1, "half symbol: did not move, got %0d", kept);

		// a tie should not move it, so after a while with no loudest it is still on the same spot
		send_same(400);
		send(4, 1, 100);
		if (kept !== 100) $fatal(1, "tie: should not have moved, got %0d", kept);

		// the most negative input has to count as loud, not wrap around
		send(200, 2, -128);
		if (kept !== -128) $fatal(1, "full scale: expected -128, got %0d", kept);

		$display("PASS: symbol_timing");
		$finish;
	end
endmodule
