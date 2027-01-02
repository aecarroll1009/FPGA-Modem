`timescale 1ns/1ps

// Byte bus testbench: writes to every address and checks that only the right thing changes
module byte_bus_tb;
	logic clk = 0, reset = 1, strobe = 0, sample_ready = 1;
	logic [2:0] addr = 0;
	logic [7:0] data = 0;
	logic sample_valid, arm, test_mode, test_valid, test_bit;
	logic signed [7:0] sample;
	logic [23:0] phase_inc;
	logic [1:0] view;

	byte_bus dut (.*);

	always #5 clk = ~clk;

	// Count the clocks that each of these is high
	int samples = 0, arms = 0, test_bits = 0;
	always @(posedge clk) begin
		if (sample_valid) samples = samples + 1;
		if (arm && !reset) arms = arms + 1;
		if (test_valid) test_bits = test_bits + 1;
	end

	// Starts at a time that does not line up with clk, like the real thing
	task write(input int a, input int d);
		#3;
		addr = a;
		data = d;
		#10 strobe = 1;
		#30 strobe = 0;
		#30;
	endtask

	initial begin
		repeat (4) @(posedge clk);
		@(negedge clk) #1 reset = 0;
		repeat (5) @(negedge clk);
		if (phase_inc !== 24'h391111) $fatal(1, "reset: expected phase_inc=391111, got %h", phase_inc);
		if (arms !== 1) $fatal(1, "reset: expected arm for 1 clock, got %0d", arms);
		if (view !== 0 || test_mode !== 0) $fatal(1, "reset: expected view=0 test_mode=0, got %0d %b", view, test_mode);

		// a sample is taken right away when the mixer is ready
		write(0, -100);
		if (sample !== -100) $fatal(1, "sample: expected -100, got %0d", sample);
		if (samples !== 1) $fatal(1, "sample: expected valid for 1 clock, got %0d", samples);

		// and it waits when the mixer is busy
		@(negedge clk) sample_ready = 0;
		write(0, 55);
		repeat (20) @(negedge clk);
		if (sample_valid !== 1 || sample !== 55) $fatal(1, "busy: expected 55 to wait, got %b %0d", sample_valid, sample);
		@(negedge clk) sample_ready = 1;
		@(negedge clk);
		if (sample_valid !== 0) $fatal(1, "busy: sample was not taken");

		// carrier frequency, one byte at a time
		write(1, 8'h56);
		if (phase_inc !== 24'h391156) $fatal(1, "low byte: got %h", phase_inc);
		write(2, 8'h34);
		if (phase_inc !== 24'h393456) $fatal(1, "middle byte: got %h", phase_inc);
		write(3, 8'h12);
		if (phase_inc !== 24'h123456) $fatal(1, "high byte: got %h", phase_inc);

		// control
		write(4, 8'b00001100);
		if (view !== 2 || test_mode !== 1) $fatal(1, "control: expected view=2 test_mode=1, got %0d %b", view, test_mode);
		if (arms !== 1) $fatal(1, "control: armed without bit 0");
		write(4, 8'b00000001);
		if (view !== 0 || test_mode !== 0) $fatal(1, "control: expected view=0 test_mode=0, got %0d %b", view, test_mode);
		if (arms !== 2) $fatal(1, "control: expected arm for 1 clock, got %0d", arms - 1);

		// test bits
		write(5, 1);
		if (test_bit !== 1) $fatal(1, "test bit: expected 1, got %b", test_bit);
		write(5, 0);
		if (test_bit !== 0) $fatal(1, "test bit: expected 0, got %b", test_bit);
		if (test_bits !== 2) $fatal(1, "test bit: expected 2 bits, got %0d", test_bits);

		// nothing at 6 and 7
		write(6, 8'hFF);
		write(7, 8'hFF);
		if (phase_inc !== 24'h123456 || view !== 0 || test_mode !== 0 || arms !== 2 || test_bits !== 2)
			$fatal(1, "addresses 6 and 7 should do nothing");

		$display("PASS: byte_bus");
		$finish;
	end
endmodule
