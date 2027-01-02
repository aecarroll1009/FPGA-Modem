// Mixer: shifts the input down in frequency by multiplying it by a cosine for I and a sine for Q
//
// The waves are very rough, they only use 1, 1/2, -1/2, and -1, so no multiplier is needed.
// This adds about 0.5 dB of noise compared to smooth waves
module mixer_core(clk, reset, phase_inc, take_i, take_q, sample, product, negative);
	input logic clk, reset;
	input logic [11:0] phase_inc; // Added to theta every sample, sets the frequency
	input logic take_i; // Do I on this clock
	input logic take_q; // Do Q on this clock, and then move on to the next sample
	input logic signed [7:0] sample;
	output logic signed [8:0] product; // Sample times 2 or 1, standing for 1 or 1/2
	output logic negative; // The product should be subtracted instead of added
	logic [11:0] theta; // 2^12 is a full circle
	logic [2:0] octant; // Which eighth of the circle theta is in
	logic i_half, i_neg, q_half, q_neg;
	logic half;

	// Step theta forward once per sample
	always_ff @(posedge clk)
		if (reset)
			theta <= 0;
		else if (take_q)
			theta <= theta + phase_inc;

	// Each eighth of a circle has its own pair of values, for cos(theta) and -sin(theta)
	assign octant = theta[11:9];
	always_comb begin
		case (octant)
			0: begin i_neg = 0; i_half = 0; q_neg = 1; q_half = 1; end //  1,   -1/2
			1: begin i_neg = 0; i_half = 1; q_neg = 1; q_half = 0; end //  1/2, -1
			2: begin i_neg = 1; i_half = 1; q_neg = 1; q_half = 0; end // -1/2, -1
			3: begin i_neg = 1; i_half = 0; q_neg = 1; q_half = 1; end // -1,   -1/2
			4: begin i_neg = 1; i_half = 0; q_neg = 0; q_half = 1; end // -1,    1/2
			5: begin i_neg = 1; i_half = 1; q_neg = 0; q_half = 0; end // -1/2,  1
			6: begin i_neg = 0; i_half = 1; q_neg = 0; q_half = 0; end //  1/2,  1
			default: begin i_neg = 0; i_half = 0; q_neg = 0; q_half = 1; end // 1, 1/2
		endcase
	end

	assign half = take_i ? i_half : q_half;
	assign negative = take_i ? i_neg : q_neg;
	assign product = half ? {sample[7], sample} : {sample, 1'b0};
endmodule
