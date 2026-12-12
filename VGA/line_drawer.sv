/* Given two points on the screen this module draws a line between
 * those two points by coloring necessary pixels
 *
 * Inputs:
 *   clk    - should be connected to a 50 MHz clock
 *   reset  - resets the module and starts over the drawing process
 *	 x0 	- x coordinate of the first end point
 *   y0 	- y coordinate of the first end point
 *   x1 	- x coordinate of the second end point
 *   y1 	- y coordinate of the second end point
 *   start     - load the end points and begin a new line
 *   draw_line - high while the line is allowed to draw
 *   loaded    - load the next end points once the current line is done
 *
 * Outputs:
 *   x 		- x coordinate of the pixel to color
 *   y 		- y coordinate of the pixel to color
 *   done	- flag that line has finished drawing
 *   didDraw - high for one clock when the last pixel of the line is drawn
 *   line_active - high while the line's pixels are being written
 *
 */
module line_drawer(clk, reset, x0, y0, x1, y1, x, y, done, draw_line, didDraw, start, loaded, line_active);
	input logic clk, reset, start;
	input logic [10:0] x0, y0, x1, y1;
	output logic done;
	output logic signed [10:0] x, y;
	input logic draw_line;
	input logic loaded;
	output logic didDraw;
	logic [10:0] tempx0, tempy0, tempx1, tempy1;
	logic signed [11:0] deltax; // 12-bits to carry change in x
	logic signed [11:0] deltay; // 12-bits to carry change in y
	logic signed [11:0] absDeltax; // 12-bits to carry absolute value change in x
	logic signed [11:0] absDeltay; // 12-bits to carry absolute value change in y
	logic signed [13:0] error, next_error; // Bresenham error term
	logic signed [13:0] extended_dx, extended_dy; // 14-bits to hold the multiplication of error
	logic is_steep;
	output logic line_active;
	logic needSwap;
	logic active;
	logic was_steep;
	logic load, xgt, steep;
	logic signed [1:0] y_step;
	logic [10:0] i; // Position along the line's long axis
	logic [10:0] compareTo; // Last value of i


	assign y_step = (tempy0 < tempy1) ? 1 : -1; 
	assign deltax = tempx1 - tempx0;
	assign deltay = tempy1 - tempy0;
	assign is_steep = absDeltay > absDeltax;
	assign compareTo = tempx1; // i walks x from tempx0 to tempx1
	assign needSwap = tempx0 > tempx1;
	assign line_active = active && !load && !done && draw_line;
	// Double the error so a half-pixel threshold is exact for odd spans.
	assign extended_dx = {{2{deltax[11]}}, deltax}; 
	assign extended_dy = {{2{absDeltay[11]}}, absDeltay};
	assign next_error = error + (extended_dy <<< 1);

	abs absx(deltax, absDeltax); // gets absolute value of num
	abs absy(deltay, absDeltay);
	
	// Bresenham's algorithm logic
	always_ff @(posedge clk) begin
		didDraw <= 0;
		if (reset) begin
			load <= 0;
			active <= 0;
			i <= tempx0;
			xgt <= 0;
			steep <= 0;
			done <= 0;
			didDraw <= 0;
			was_steep <= 0;
		end
		else if (start || loaded & done) begin
			active <= 0;
			didDraw <= 0;
			tempx0 <= x0;
			tempx1 <= x1;
			tempy0 <= y0;
			tempy1 <= y1;
			done <= 0;
			load <= 1;
			steep <= 0;
			xgt <= 0;
			was_steep <= 0;
		end
		else if (load) begin
			if (is_steep || needSwap) begin
				xgt <= 0;
				steep <= 0;
				if ((tempx0 > tempx1) && ~steep) begin
					tempx0 <= tempx1;
					tempx1 <= tempx0;
					tempy0 <= tempy1;
					tempy1 <= tempy0;
					xgt <= 1;
				end
				if (is_steep && ~xgt) begin
					tempx0 <= tempy0;
					tempy0 <= tempx0;
					tempy1 <= tempx1;
					tempx1 <= tempy1;
					steep <= 1;
					was_steep <= 1;
				end
			end
			else begin
				if (was_steep) begin
					y <= tempx0;
					x <= tempy0;
				end
				else begin
					y <= tempy0;
					x <= tempx0;
				end
				i <= tempx0;
				error <= -extended_dx;
				load <= 0;
				active <= 1;
			end
		end
		if (i <= tempx1 && ~load && draw_line) begin
			if (was_steep) begin
				didDraw <= 0;
				i <= i + 1;
				y <= y + 1;
				
				error <= next_error;
				if (next_error >= 0) begin
					// signed add so y_step = -1 sign-extends
					x <= x + y_step;
					error <= next_error - (extended_dx <<< 1); // Wrap-around logic
				end
				if (i == compareTo) begin
					done <= 1;
					active <= 0;
					didDraw <= 1;
				end
			end

			else begin
				didDraw <= 0;
				i <= i + 1;
				x <= x + 1;
				error <= next_error;
				if (next_error >= 0) begin
					// signed add so y_step = -1 sign-extends
					y <= y + y_step;
					error <= next_error - (extended_dx <<< 1); // Wrap-around logic
				end
				if (i == compareTo) begin
					done <= 1;
					active <= 0;
					didDraw <= 1;
					
				end
			end
		end
	end  // always_ff
endmodule  // line_drawer
