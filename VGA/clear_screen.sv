// Sweeps through every pixel on the 640 x 480 screen
// to clear the whole framebuffer after a reset
// Upon clear you clear everything besides the axis
module clear_screen (clk, reset, clear, x, y, clearing, clear_wave);
	input logic clk, reset, clear;
	output logic [10:0] x, y;
	output logic clearing, clear_wave; // Signals that show when clear/reset has begun
	always_ff @(posedge clk) begin
		if (reset) begin
			x <= 0;
			y <= 0;
			clearing <= 1;
			clear_wave <= 0;
		end
		else if (clearing) begin
			if (x == 639) begin
				x <= 0;
				if (y == 479)
					clearing <= 0;
				else
					y <= y + 1;
			end
			else
				x <= x + 1;
		end
		if (clear) begin
			x <= 0;
			y <= 0;
			clearing <= 0;
			clear_wave <= 1;
		end
		else if (clear_wave) begin
			if (x == 639) begin
				x <= 0;
				if (y == 479)
					clear_wave <= 0;
				else if (y == 239)
					y <= y + 2;
				else
					y <= y + 1;
			end
			else if (x == 319)
				x <= x + 2;
			else
				x <= x + 1;
		end
	end
endmodule  // clear_screen
