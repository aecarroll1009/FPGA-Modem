// Symbol timing: keeps 1 of every 4 baseband samples, nudging which one it keeps
// earlier or later so it stays in the middle of each symbol as the timing drifts
//
// Works like a PLL for the symbol clock: the sample before and after the kept one are compared,
// whichever is louder wins a vote, and after VOTES more wins on one side the next pick is
// moved one sample that way by waiting 5 samples instead of 4 (later) or 3 (earlier).
// VOTES can be at most 31, the size of the vote counter
module symbol_timing #(parameter VOTES = 16) (clk, reset, in_valid, in_i, in_q, sym_valid, sym_i, sym_q);
	input logic clk, reset;
	input logic in_valid; // High for one clock when in_i and in_q are ready, 6 kHz
	input logic signed [16:0] in_i, in_q; // Baseband IQ from rx_top, 4 samples per symbol
	output logic sym_valid; // High for one clock when sym_i and sym_q are ready, 1500 Hz
	output logic signed [16:0] sym_i, sym_q; // One IQ sample per symbol

	logic signed [16:0] on_i, on_q; // Last sample, the one kept when in_i is the late sample
	logic signed [16:0] early_i, early_q; // Sample before that
	logic [2:0] cnt; // Samples since the last pick
	logic [2:0] gap, next_gap; // Samples between picks, 4 normally, 3 or 5 to move
	logic signed [5:0] vote, next_vote; // Later wins minus earlier wins
	logic pick; // in_i is the late sample, keep on_i
	logic signed [34:0] late_pow, early_pow; // I^2 + Q^2 of the late and early samples
	logic later, earlier; // The late or the early sample is louder

	assign pick = in_valid & (cnt == gap - 3'd1);
	assign late_pow = in_i * in_i + in_q * in_q;
	assign early_pow = early_i * early_i + early_q * early_q;
	assign later = late_pow > early_pow;
	assign earlier = late_pow < early_pow;

	// Count the vote, and move the next pick once one side has won VOTES times
	always_comb begin
		next_vote = vote;
		next_gap = 3'd4;
		if (later) begin
			if (vote == VOTES - 1) begin
				next_vote = 0;
				next_gap = 3'd5;
			end else
				next_vote = vote + 6'sd1;
		end else if (earlier) begin
			if (vote == -(VOTES - 1)) begin
				next_vote = 0;
				next_gap = 3'd3;
			end else
				next_vote = vote - 6'sd1;
		end
	end

	always_ff @(posedge clk) begin
		if (reset) begin
			on_i <= 0;
			on_q <= 0;
			early_i <= 0;
			early_q <= 0;
			cnt <= 0;
			gap <= 3'd4;
			vote <= 0;
			sym_valid <= 0;
			sym_i <= 0;
			sym_q <= 0;
		end else begin
			sym_valid <= pick;
			if (in_valid) begin
				early_i <= on_i;
				early_q <= on_q;
				on_i <= in_i;
				on_q <= in_q;
				cnt <= pick ? 3'd0 : cnt + 3'd1;
			end
			if (pick) begin
				sym_i <= on_i;
				sym_q <= on_q;
				vote <= next_vote;
				gap <= next_gap;
			end
		end
	end
endmodule
