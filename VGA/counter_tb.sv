`timescale 1ns/1ps

// Refresh timer testbench: shortens the count to 10 so it does not take 12.5 million clocks
module counter_tb;
	logic clk = 0, reset = 1, start_counter = 0;
	logic count_move, stop_drawing;

	counter dut (.*);

	always #5 clk = ~clk;

	initial begin
		repeat (200) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0; dut.count = 10;

		// nothing happens until start_counter
		repeat (20) begin
			@(negedge clk);
			if (count_move !== 0) $fatal(1, "not started: expected count_move=0, got %b", count_move);
			if (stop_drawing !== 0) $fatal(1, "not started: expected stop_drawing=0, got %b", stop_drawing);
		end

		// drawing is stopped while it counts 0 to 10
		start_counter = 1;
		repeat (10) begin
			@(negedge clk);
			if (count_move !== 0) $fatal(1, "counting: count_move went high too early");
			if (stop_drawing !== 1) $fatal(1, "counting: expected stop_drawing=1, got %b", stop_drawing);
		end
		@(negedge clk);
		if (count_move !== 1) $fatal(1, "end: expected count_move=1, got %b", count_move);
		if (stop_drawing !== 0) $fatal(1, "end: expected stop_drawing=0, got %b", stop_drawing);

		// count_move is only high for one clock
		@(negedge clk);
		if (count_move !== 0) $fatal(1, "count_move stayed high");

		// letting go partway starts the count over
		repeat (5) @(negedge clk);
		start_counter = 0;
		@(negedge clk) start_counter = 1;
		repeat (10) begin
			@(negedge clk);
			if (count_move !== 0) $fatal(1, "restart: did not start over from 0");
		end
		@(negedge clk);
		if (count_move !== 1) $fatal(1, "restart: expected count_move=1, got %b", count_move);

		$display("PASS: counter");
		$finish;
	end
endmodule
