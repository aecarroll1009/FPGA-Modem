// Plotter: turns each point from display_mux into pixels on the 640 x 480 screen
// Scope mode draws 80 points of plot_i across the axes and holds the trace for 1/4 second before redrawing,
// I/Q mode draws one pixel per point using the top 9 bits of plot_i and plot_q
module plotter(clk, reset, clear, plot_valid, plot_i, plot_q, plot_mode,
	x, y, pixel_color, pixel_write, start, scale_det);
	input logic clk, reset;
	input logic clear; // Signal to see if we need to clear the display (SW[9])
	input logic start; // Signal from module in top-level to see if we've started recieving audio
	input logic scale_det; // Checks which input we're on (switches)
	input logic plot_valid; // High for one clock when plot_i and plot_q are ready
	input logic signed [16:0] plot_i, plot_q; // Point to plot
	input logic plot_mode; // 0 = (plot_i against time), 1 = I/Q (plot_q against plot_i)
	output logic signed [10:0] x, y; // Pixel to write
	output logic pixel_color; // 1 = white, 0 = black
	output logic pixel_write; // High to write pixel_color at x, y
	
	logic signed [10:0] x_iq, y_iq; // 11-bits to represent the signed value of our bits (sign_x, sign_y) plot_mode 1
	logic signed [10:0] x_wave, y_wave; // 11-bits to represent the signed value of our bits plot_mode 0
	logic signed [10:0] clear_x, clear_y; // 11-bits for x and y values from the clear_screen module (SW[9] active)
	logic draw_line; // Asserts true if values are loaded into x0, x1, y0, y1
	logic didDraw; // Asserts if the line was drawn (done is true)
	logic [10:0] x0, y0, x1, y1; // Initial and final coords, 11 bits to hold screen values
	logic clearing, clear_wave; // Signals passed from counter to plotter to prevent values from being overwritten
	logic done; // Checks if the line_drawer is done
	logic count_move; // Signal if the counter is done
	logic drawReset; // Signal to control the pixel_color, uses different clear/reset signals
	logic gtScreenwave, ltScreenwave; // The next scope point is below or above the screen
	logic start_counter; // Asserts to high when we have a valid coord to give
	logic stop_drawing; // Used to keep track of if we're currently waiting 1/4 second (no refresh)
	logic stage1, stage2; // Checks if we're currently drawing the horizontal or vertical axis
	logic loaded; // Checks if we've loaded any values into the coords
	logic line_active; // Checks if our current line is being drawn
	logic prev_rec; // Signal that represents if we've reset/started and passes into start_line
	logic start_line; // Checks if we've begun to draw with a high asserted start: this stays high once started unless reset
	logic refresh_pending; // Checks if count_move is currently active and stops the VGA from plotting more points for 1/4 second
	logic signed [10:0] sign_x, sign_y; // Top 9 bits of plot_i and plot_q, sign extended
	
	clear_screen ifReset(.clk, .reset, .clear(clear || count_move), .x(clear_x), .y(clear_y), .clearing, .clear_wave); // Clears if timer or clear is active
	counter fourthSecond(.count_move, .reset, .clk, .start_counter, .stop_drawing);
	line_drawer drawsLines(.clk, .reset, .x0, .y0, .x1, .y1, .x(x_wave), .y(y_wave), .done, .draw_line, .didDraw, .start(start_line), .loaded, .line_active);
	
	assign draw_line = !reset && !clearing && !clear_wave && !plot_mode;
	assign sign_x = $signed(plot_i[16:8]);
	assign sign_y = $signed(plot_q[16:8]);
	assign x_iq = scale_det ? (320 + sign_x * 4) : 320 + sign_x;
	assign y_iq = scale_det ?  (240 + sign_y * 4) : 240 + sign_y;
	assign x = (clear_wave || clearing) ? clear_x : (plot_mode ? x_iq : x_wave);
	assign y = (clear_wave || clearing) ? clear_y : (plot_mode ? y_iq : y_wave);
	assign drawReset = reset | clear | clearing | clear_wave;
	assign pixel_color = ~drawReset;
	assign gtScreenwave = (240 + sign_x) > 479;
	assign ltScreenwave = (240 + sign_x) < 0;
	assign pixel_write = clearing | clear_wave | (plot_mode ? plot_valid : line_active);
	assign start_line = !reset && start && !prev_rec;

	always_ff @(posedge clk) begin
		if (reset)
			prev_rec <= 0;
		else if (start)
			prev_rec <= 1;
	end
	
	always_ff @(posedge clk) begin
		if (reset) begin
			loaded <= 0;
			start_counter <= 0;
			refresh_pending <= 0;
			x0 <= 320;
			x1 <= 320;
			y0 <= 0;
			y1 <= 479;
			stage2 <= 0;
			stage1 <= 1;
		end
		else if (count_move) begin
			refresh_pending <= 1;
			start_counter <= 0;
		end
		else if (loaded && ~done)
			loaded <= 0;
		else if (didDraw && stage1 && prev_rec) begin
			loaded <= 1;
			start_counter <= 0;
			x0 <= 0;
			x1 <= 639;
			y0 <= 240;
			y1 <= 240;
			stage1 <= 0;
			stage2 <= 1;
		end
		else if ((didDraw && stage2) ||
				(refresh_pending && !clearing && !clear_wave && !clear && !plot_mode && plot_valid)) begin
			loaded <= 1;
			start_counter <= 0;
			stage2 <= 0;
			refresh_pending <= 0;
			x0 <= 0;
			y0 <= 240;
			x1 <= 8;
			y1 <= 240 + sign_x;
			if (gtScreenwave)
				y1 <= 479;
			else if (ltScreenwave)
				y1 <= 0;
		end 
		else if (plot_valid && !refresh_pending && ~stop_drawing && ~stage1 && ~stage2 && ~clearing && ~clear_wave && ~plot_mode && x1 < 639) begin
			x0 <= x1;
			y0 <= y1;
			x1 <= x1 + 8;
			loaded <= 1;
			if (x1 == 632) begin
				x1 <= 639;
				start_counter <= 1;
			end
			y1 <= 240 + sign_x;
			if (gtScreenwave)
				y1 <= 479;
			else if (ltScreenwave)
				y1 <= 0;
		end
		
	end
endmodule
