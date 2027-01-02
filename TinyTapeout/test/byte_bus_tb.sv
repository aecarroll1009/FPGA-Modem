`timescale 1ns/1ps

// Byte bus testbench: writes to every address and checks that only the right thing changes
module byte_bus_tb;
	logic clk = 0, reset = 1, strobe = 0;
	logic [2:0] addr = 0;
	logic [7:0] data = 0;
	logic take_i, take_q, arm, test_mode, test_valid;
	logic [11:0] phase_inc;

	byte_bus dut (.*);

	always #5 clk = ~clk;

	// Count the clocks that each of these is high
	int i_count = 0, q_count = 0, arms = 0, test_bits = 0;
	logic last_take_i = 0;
	always @(posedge clk) if (!reset) begin
		if (take_i) i_count = i_count + 1;
		if (take_q) q_count = q_count + 1;
		if (arm) arms = arms + 1;
		if (test_valid) test_bits = test_bits + 1;
		if (take_q !== last_take_i) $fatal(1, "take_q should be high one clock after take_i");
		last_take_i = take_i;
	end

	// Starts at a time that does not line up with clk, like the real thing
	task write(input int a, input int d);
		#3;
		addr = a;
		data = d;
		#10 strobe = 1;
		#40 strobe = 0;
		#40;
	endtask

	initial begin
		repeat (4) @(posedge clk);
		@(negedge clk) #1 reset = 0;
		repeat (5) @(negedge clk);
		if (phase_inc !== 913) $fatal(1, "reset: expected phase_inc=913, got %0d", phase_inc);
		if (test_mode !== 0) $fatal(1, "reset: expected test_mode=0, got %b", test_mode);

		// a sample
		write(0, 8'hFF);
		if (i_count !== 1 || q_count !== 1) $fatal(1, "sample: expected I and Q once, got %0d %0d", i_count, q_count);

		// carrier frequency
		write(1, 8'h56);
		if (phase_inc !== 12'h356) $fatal(1, "low byte: got %h", phase_inc);
		write(2, 8'hF4);
		if (phase_inc !== 12'h456) $fatal(1, "high bits: got %h", phase_inc);

		// control
		write(3, 8'b00000010);
		if (test_mode !== 1) $fatal(1, "control: expected test_mode=1, got %b", test_mode);
		if (arms !== 0) $fatal(1, "control: armed without bit 0");
		write(3, 8'b00000001);
		if (test_mode !== 0) $fatal(1, "control: expected test_mode=0, got %b", test_mode);
		if (arms !== 1) $fatal(1, "control: expected arm for 1 clock, got %0d", arms);

		// a test bit
		write(4, 1);
		if (test_bits !== 1) $fatal(1, "test bit: expected 1 clock, got %0d", test_bits);

		// nothing at 5, 6, and 7
		write(5, 8'hFF);
		write(6, 8'hFF);
		write(7, 8'hFF);
		if (phase_inc !== 12'h456 || test_mode !== 0 || arms !== 1 || test_bits !== 1 || i_count !== 1)
			$fatal(1, "addresses 5, 6, and 7 should do nothing");

		$display("PASS: byte_bus");
		$finish;
	end
endmodule
