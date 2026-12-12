`timescale 1ns/1ps

// Clear screen testbench: reset should visit every pixel, clear should visit all but the axes
module clear_screen_tb;
	logic clk = 0, reset = 1, clear = 0;
	logic [10:0] x, y;
	logic clearing, clear_wave;

	clear_screen dut (.*);

	always #5 clk = ~clk;

	// Remember which pixels were visited
	logic visited [0:639][0:479];
	int pixels = 0;
	always @(posedge clk)
		if (!reset && (clearing || clear_wave)) begin
			if (x > 639 || y > 479) $fatal(1, "off the screen at (%0d, %0d)", x, y);
			if (clear_wave && (x == 320 || y == 240)) $fatal(1, "clear erased the axis at (%0d, %0d)", x, y);
			if (!visited[x][y]) pixels = pixels + 1;
			visited[x][y] = 1;
		end

	initial begin
		repeat (1000000) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		// reset clears all 640 x 480 pixels
		for (int i = 0; i < 640; i++)
			for (int j = 0; j < 480; j++) visited[i][j] = 0;
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;
		if (clearing !== 1) $fatal(1, "reset: expected clearing=1, got %b", clearing);
		while (clearing) @(negedge clk);
		if (pixels !== 640 * 480) $fatal(1, "reset: expected 307200 pixels, got %0d", pixels);

		// clear skips column 320 and row 240
		for (int i = 0; i < 640; i++)
			for (int j = 0; j < 480; j++) visited[i][j] = 0;
		pixels = 0;
		clear = 1;
		@(negedge clk) clear = 0;
		if (clear_wave !== 1) $fatal(1, "clear: expected clear_wave=1, got %b", clear_wave);
		while (clear_wave) @(negedge clk);
		if (pixels !== 639 * 479) $fatal(1, "clear: expected 306081 pixels, got %0d", pixels);

		// stays off after
		repeat (10) @(negedge clk);
		if (clearing !== 0 || clear_wave !== 0) $fatal(1, "started clearing again by itself");

		$display("PASS: clear_screen");
		$finish;
	end
endmodule
