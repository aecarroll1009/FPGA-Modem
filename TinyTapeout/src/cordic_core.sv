// CORDIC: rotates the point (x_in, y_in) by the angle z_in over 16 clocks
// The result comes out 1.647 times bigger than the input
module cordic_core(clk, reset, start, x_in, y_in, z_in, busy, done, x_out, y_out);
	input logic clk, reset;
	input logic start; // Load the inputs and begin rotating
	input logic signed [17:0] x_in, y_in;
	input logic signed [16:0] z_in; // -90 to +90 degrees, 2^17 is a full circle, positive is counterclockwise
	output logic busy; // High while rotating
	output logic done; // High for one clock when x_out and y_out are ready
	output logic signed [17:0] x_out, y_out;
	enum logic [1:0] {IDLE, RUN, DONE} ps, ns;
	logic signed [17:0] x, y;
	logic signed [16:0] z; // Angle left to rotate
	logic [3:0] step; // Which of the 16 steps is running
	logic [16:0] atan; // Angle turned on this step
	logic signed [18:0] x_sum, y_sum; // One extra bit so the add can't overflow
	logic signed [17:0] x_next, y_next;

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
			RUN: if (step == 15) ns = DONE;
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
			0: atan = 16384;
			1: atan = 9672;
			2: atan = 5110;
			3: atan = 2594;
			4: atan = 1302;
			5: atan = 652;
			6: atan = 326;
			7: atan = 163;
			8: atan = 81;
			9: atan = 41;
			10: atan = 20;
			11: atan = 10;
			12: atan = 5;
			13: atan = 3;
			default: atan = 1;
		endcase
	end

	// Turn toward zero angle left: counterclockwise if z is positive, clockwise if negative
	always_comb begin
		if (z >= 0) begin
			x_sum = x - (y >>> step);
			y_sum = y + (x >>> step);
		end else begin
			x_sum = x + (y >>> step);
			y_sum = y - (x >>> step);
		end
	end

	// stop sums at 18 bit max and min instead of letting them wrap around
	always_comb begin
		if (x_sum > 131071) x_next = 131071;
		else if (x_sum < -131072) x_next = -131072;
		else x_next = x_sum[17:0];
		if (y_sum > 131071) y_next = 131071;
		else if (y_sum < -131072) y_next = -131072;
		else y_next = y_sum[17:0];
	end

	always_ff @(posedge clk) begin
		if (ps == IDLE & start) begin
			x <= x_in;
			y <= y_in;
			z <= z_in;
			step <= 0;
		end
		if (ps == RUN) begin
			x <= x_next;
			y <= y_next;
			if (z >= 0)
				z <= z - atan;
			else
				z <= z + atan;
			step <= step + 1'b1;
		end
	end
	assign x_out = x;
	assign y_out = y;
endmodule
