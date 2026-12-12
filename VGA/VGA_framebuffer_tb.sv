`timescale 1ns/1ps

// Framebuffer testbench: draws 3 white pixels and checks that they show up in the right spots
module VGA_framebuffer_tb;
	logic clk50 = 0, reset = 1;
	logic signed [10:0] x = 0, y = 0;
	logic pixel_color = 0, pixel_write = 0;
	logic [7:0] VGA_R, VGA_G, VGA_B;
	logic VGA_CLK, VGA_HS, VGA_VS, VGA_BLANK_n, VGA_SYNC_n;

	VGA_framebuffer dut (.*);

	always #10 clk50 = ~clk50;

	// Watch the screen: n is which visible pixel this is, left to right and top to bottom
	logic watching = 0;
	int n = 0, white = 0, lines = 0;
	always @(posedge VGA_CLK)
		if (watching && VGA_BLANK_n) begin
			if (VGA_R !== VGA_G || VGA_R !== VGA_B) $fatal(1, "pixel %0d is not black or white", n);
			if (VGA_R === 8'hFF) begin
				white = white + 1;
				if (n != 0 && n != 200 * 640 + 100 && n != 479 * 640 + 639)
					$fatal(1, "white pixel in the wrong spot, (%0d, %0d)", n % 640, n / 640);
			end
			n = n + 1;
		end
	always @(negedge VGA_HS)
		if (watching) lines = lines + 1;

	initial begin
		repeat (3000000) @(posedge clk50);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		repeat (2) @(posedge clk50);
		@(negedge clk50) reset = 0;

		// make the whole screen black
		pixel_write = 1; pixel_color = 0;
		for (int j = 0; j < 480; j++)
			for (int i = 0; i < 640; i++) begin
				x = i; y = j;
				@(negedge clk50);
			end

		// top left, somewhere in the middle, and bottom right
		pixel_color = 1;
		x = 0; y = 0;
		@(negedge clk50) x = 100; y = 200;
		@(negedge clk50) x = 639; y = 479;

		// this one should not get drawn
		@(negedge clk50) pixel_write = 0; x = 300; y = 300;

		// watch one whole frame, from one vertical sync to the next
		@(negedge VGA_VS) watching = 1;
		@(negedge VGA_VS) watching = 0;
		if (n !== 640 * 480) $fatal(1, "expected 307200 visible pixels, got %0d", n);
		if (white !== 3) $fatal(1, "expected 3 white pixels, got %0d", white);
		if (lines !== 525) $fatal(1, "expected 525 lines, got %0d", lines);

		$display("PASS: VGA_framebuffer");
		$finish;
	end
endmodule
