// CORDIC: rotates the point (x_in, y_in) by the angle z_in over 8 clocks
// The result comes out 1.647 times bigger than the input, so the input has to be
// 1200 or less from the center for the result to fit in 12 bits
module cordic_core(clk, reset, start, x_in, y_in, z_in, busy, done, x_out, y_out);
	input logic clk, reset;
	input logic start; // Load the inputs and begin rotating
	input logic signed [11:0] x_in, y_in;
	input logic signed [11:0] z_in; // -90 to +90 degrees, 2^12 is a full circle, positive is counterclockwise
	output logic busy; // High while rotating
	output logic done; // High for one clock when x_out and y_out are ready
	output logic signed [11:0] x_out, y_out;
	enum logic [1:0] {IDLE, RUN, DONE} ps, ns;
	logic signed [11:0] x, y;
	logic signed [11:0] z; // Angle left to rotate
	logic [2:0] step; // Which of the 8 steps is running
	logic signed [11:0] atan; // Angle turned on this step

	// State register w/synchronous reset
	always_ff @(posedge clk)
		if (reset)
			ps <= IDLE;
		else
			ps <= ns;
	// Next state logic
	always_comb begin
		case(ps)
			IDLE: if (start) ns = RUN;
				else ns = IDLE;
			RUN: if (step == 7) ns = DONE;
				else ns = RUN;
			DONE: ns = IDLE;
			default: ns = IDLE;
		endcase
	end
	assign busy = (ps == RUN);
	assign done = (ps == DONE);

	// atan(2^-step) in angle units
	always_comb begin
		case(step)
			0: atan = 512;
			1: atan = 302;
			2: atan = 160;
			3: atan = 81;
			4: atan = 41;
			5: atan = 20;
			6: atan = 10;
			default: atan = 5;
		endcase
	end

	// Turn toward zero angle left: counterclockwise if z is positive, clockwise if negative
	always_ff @(posedge clk) begin
		if (ps == IDLE & start) begin
			x <= x_in;
			y <= y_in;
			z <= z_in;
			step <= 0;
		end
		if (ps == RUN) begin
			if (z >= 0) begin
				x <= x - (y >>> step);
				y <= y + (x >>> step);
				z <= z - atan;
			end else begin
				x <= x + (y >>> step);
				y <= y - (x >>> step);
				z <= z + atan;
			end
			step <= step + 1'b1;
		end
	end
	assign x_out = x;
	assign y_out = y;
endmodule
