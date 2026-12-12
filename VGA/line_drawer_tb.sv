// Line drawer testbench: draws shallow, steep, and vertical lines in each direction
module line_drawer_tb();
	 logic clk, reset, done, draw_line, didDraw, start, line_active;
	 logic loaded = 0; // This testbench launches each line with start.
    logic [10:0] x0, y0, x1, y1;
	 logic signed [10:0] x, y;
    line_drawer dut (.*);
    parameter T = 20;
    initial begin
        clk <= 0;
        forever #(T/2) clk <= ~clk;
    end
    initial begin
		@(posedge clk) x0 <= 20; x1 <= 200; y0 <= 100; y1 <= 300; draw_line <= 1; start <= 0;
        @(posedge clk) reset <= 1;
        @(posedge clk) reset <= 0;
		@(posedge clk) reset <= 1;
        @(posedge clk) reset <= 0; draw_line <= 1;
		@(posedge clk) start <= 1;
		@(posedge clk) start <= 0;

        repeat (200) @(posedge clk);
		@(posedge clk) x0 <= 20; x1 <= 200; y0 <= 100; y1 <= 300;
	    repeat (200) @(posedge clk);

		// shallow line
		@(posedge clk) x0 <= 0; x1 <= 200; y0 <= 300; y1 <= 310;
		@(posedge clk) start <= 1;
		@(posedge clk) start <= 0;
		repeat (400) @(posedge clk);

		// steep line, down and right
		@(posedge clk) x0 <= 50; x1 <= 80; y0 <= 50; y1 <= 250;
		@(posedge clk) start <= 1;
		@(posedge clk) start <= 0;
		repeat (300) @(posedge clk);

		// steep line, up and right
		@(posedge clk) x0 <= 100; x1 <= 150; y0 <= 400; y1 <= 100;
		@(posedge clk) start <= 1;
		@(posedge clk) start <= 0;
		repeat (400) @(posedge clk);

		// steep line, down and left
		@(posedge clk) x0 <= 300; x1 <= 250; y0 <= 50; y1 <= 250;
		@(posedge clk) start <= 1;
		@(posedge clk) start <= 0;
		repeat (300) @(posedge clk);

		// vertical line
		@(posedge clk) x0 <= 320; x1 <= 320; y0 <= 100; y1 <= 200;
		@(posedge clk) start <= 1;
		@(posedge clk) start <= 0;
		repeat (200) @(posedge clk);
        $stop();
    end
endmodule
