// Mixer: shifts the input down in frequency by rotating each sample backwards by a growing angle theta
module mixer_core(clk, reset, phase_inc, in_valid, in_ready, sample, out_valid, mix_i, mix_q);
	input logic clk, reset;
	input logic [23:0] phase_inc; // Added to theta every sample, sets the frequency
	input logic in_valid;
	output logic in_ready; // High when a new sample can be taken
	input logic signed [7:0] sample;
	output logic out_valid; // High for one clock when mix_i and mix_q are ready
	output logic signed [11:0] mix_i, mix_q;
	logic [23:0] theta; // 2^24 is a full circle
	logic [1:0] quadrant;
	logic [9:0] residual;
	logic signed [11:0] scaled; // Sample times 8, which leaves room for the CORDIC's 1.647x growth
	logic signed [11:0] x_in, y_in;
	logic signed [11:0] z_in;
	logic accept, busy;

	assign in_ready = ~busy & ~out_valid;
	assign accept = in_valid & in_ready;

	// Step theta forward once per sample
	always_ff @(posedge clk)
		if (reset)
			theta <= 0;
		else if (accept)
			theta <= theta + phase_inc;

	// Split theta into a 90 degree quadrant and the angle left inside it, keeping the top 12 bits
	assign quadrant = theta[23:22];
	assign residual = theta[21:12];

	// Rotate back by the quadrant, which only moves the sample to I or Q and sets its sign
	assign scaled = {sample[7], sample, 3'b000};
	always_comb begin
		case(quadrant)
			0: begin x_in = scaled; y_in = 0; end
			1: begin x_in = 0; y_in = -scaled; end
			2: begin x_in = -scaled; y_in = 0; end
			default: begin x_in = 0; y_in = scaled; end
		endcase
	end

	// Rotate back by the rest with the CORDIC
	assign z_in = 12'd0 - {2'b00, residual};
	cordic_core cordic (.clk, .reset, .start(accept), .x_in, .y_in, .z_in, .busy, .done(out_valid),
		.x_out(mix_i), .y_out(mix_q));
endmodule
