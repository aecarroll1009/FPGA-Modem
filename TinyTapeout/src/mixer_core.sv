// Mixer: shifts the input down in frequency by rotating each sample backwards by a growing angle theta
module mixer_core(clk, reset, phase_inc, in_valid, in_ready, xi, xq, out_valid, mix_i, mix_q);
	input logic clk, reset;
	input logic [23:0] phase_inc; // Added to theta every sample, sets the frequency
	input logic in_valid;
	output logic in_ready; // High when a new sample can be taken
	input logic signed [15:0] xi, xq;
	output logic out_valid; // High for one clock when mix_i and mix_q are ready
	output logic signed [16:0] mix_i, mix_q;
	logic [23:0] theta; // 2^24 is a full circle
	logic [1:0] quadrant;
	logic [14:0] residual;
	logic signed [16:0] ri, rq; // One extra bit so negating -32768 can't overflow
	logic signed [17:0] x_out, y_out;
	logic accept, busy, done;

	assign in_ready = ~busy & ~done;
	assign accept = in_valid & in_ready;

	// Step theta forward once per sample
	always_ff @(posedge clk)
		if (reset)
			theta <= 0;
		else if (accept)
			theta <= theta + phase_inc;

	// Split theta into a 90 degree quadrant and the angle left inside it, keeping the top 14 bits
	assign quadrant = theta[23:22];
	assign residual = {theta[21:10], 3'b000};

	// Rotate back by the quadrant, which is just swapping and negating I and Q
	always_comb begin
		case(quadrant)
			0: begin ri = xi; rq = xq; end
			1: begin ri = xq; rq = -xi; end
			2: begin ri = -xi; rq = -xq; end
			default: begin ri = -xq; rq = xi; end
		endcase
	end

	// Rotate back by the rest with the CORDIC, inputs doubled to leave room for its 1.647x growth
	cordic_core cordic (.clk, .reset, .start(accept), .x_in({ri, 1'b0}), .y_in({rq, 1'b0}),
		.z_in(17'd0 - {2'b00, residual}), .busy, .done, .x_out, .y_out);

	// Undo the doubling
	assign out_valid = done;
	assign mix_i = x_out[17:1];
	assign mix_q = y_out[17:1];
endmodule
