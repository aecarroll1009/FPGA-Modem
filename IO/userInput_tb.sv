`timescale 1ns/1ps

// Button testbench: holding the button should only count as one press, also covers twodFF
module userInput_tb;
	logic clk = 0, reset = 1, key = 0;
	logic button, pressed;

	twodFF sync (.q(button), .d(key), .clk);
	userInput dut (.*);

	always #5 clk = ~clk;

	// Count the clocks that pressed is high
	int presses = 0;
	always @(posedge clk)
		if (pressed) presses = presses + 1;

	initial begin
		repeat (100) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (3) @(posedge clk);
		@(negedge clk) reset = 0;

		// the button shows up 2 clocks after the key
		@(negedge clk) key = 1;
		@(posedge clk); #1;
		if (button !== 0) $fatal(1, "synchronizer: expected 0 after 1 clock, got %b", button);
		@(posedge clk); #1;
		if (button !== 1) $fatal(1, "synchronizer: expected 1 after 2 clocks, got %b", button);
		if (pressed !== 1) $fatal(1, "expected pressed=1, got %b", pressed);

		// holding it down is still one press
		repeat (10) @(negedge clk);
		if (presses !== 1) $fatal(1, "held: expected 1 press, got %0d", presses);

		// letting go is not a press
		key = 0;
		repeat (5) @(negedge clk);
		if (presses !== 1) $fatal(1, "let go: expected 1 press, got %0d", presses);

		// pressing again is
		key = 1;
		repeat (5) @(negedge clk);
		if (presses !== 2) $fatal(1, "second: expected 2 presses, got %0d", presses);

		$display("PASS: userInput");
		$finish;
	end
endmodule
