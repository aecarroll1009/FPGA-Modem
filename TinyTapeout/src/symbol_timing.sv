// Symbol timing: keeps 1 of every 4 baseband samples, the one in the middle of each symbol
//
// The sample in the middle of a symbol is the loudest, since the others are averaged across
// a phase flip. This keeps a running average of the loudness at each of the 4 sample positions,
// and keeps the sample from the loudest position. When a different position becomes the loudest,
// the next pick moves to it by waiting 3, 5, or 6 samples instead of 4
module symbol_timing(clk, reset, in_valid, in_i, in_q, sym_valid, sym_i, sym_q);
	input logic clk, reset;
	input logic in_valid; // High for one clock when in_i and in_q are ready, 6 kHz
	input logic signed [16:0] in_i, in_q; // Baseband IQ from rx_top, 4 samples per symbol
	output logic sym_valid; // High for one clock when sym_i and sym_q are ready, 1500 Hz
	output logic signed [16:0] sym_i, sym_q; // One IQ sample per symbol

	logic [16:0] abs_i, abs_q; // Unsigned, so -65536 becomes +65536 without overflowing
	logic [17:0] loud; // |I| + |Q| of this sample
	// Average loudness of each position times 32. avg0 is the position of this sample,
	// avg1 is the position of the next sample, and so on
	logic [22:0] avg0, avg1, avg2, avg3;
	logic [22:0] new_avg; // avg0 with this sample added in
	logic [22:0] best01, best23; // Louder of each pair of positions
	logic [2:0] skip, next_skip; // Samples to skip before the next pick, 3 normally
	logic pick; // Keep this sample

	assign abs_i = in_i[16] ? -in_i : in_i;
	assign abs_q = in_q[16] ? -in_q : in_q;
	assign loud = abs_i + abs_q;
	assign new_avg = avg0 - (avg0 >> 5) + loud;
	assign pick = in_valid & (skip == 0);

	// Find the loudest position, staying on this one if it is a tie
	assign best01 = (avg1 > new_avg) ? avg1 : new_avg;
	assign best23 = (avg3 > avg2) ? avg3 : avg2;
	always_comb begin
		if (best23 > best01) begin
			if (avg3 > avg2) next_skip = 3'd2; // Move one earlier
			else next_skip = 3'd5; // Move two
		end else begin
			if (avg1 > new_avg) next_skip = 3'd4; // Move one later
			else next_skip = 3'd3; // Stay
		end
	end

	always_ff @(posedge clk) begin
		if (reset) begin
			avg0 <= 0;
			avg1 <= 0;
			avg2 <= 0;
			avg3 <= 0;
			skip <= 3'd3;
			sym_valid <= 0;
			sym_i <= 0;
			sym_q <= 0;
		end else begin
			sym_valid <= pick;
			if (in_valid) begin
				// Move every position up by one for the next sample
				avg0 <= avg1;
				avg1 <= avg2;
				avg2 <= avg3;
				avg3 <= new_avg;
				skip <= pick ? next_skip : skip - 3'd1;
			end
			if (pick) begin
				sym_i <= in_i;
				sym_q <= in_q;
			end
		end
	end
endmodule
