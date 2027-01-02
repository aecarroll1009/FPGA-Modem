// Symbol timing: picks 1 of every 4 filter results, the one in the middle of each symbol
//
// The result in the middle of a symbol is the loudest, since the others are averaged across
// a phase flip. This keeps a running average of the loudness at each of the 4 positions.
// When another position is louder than the one being picked, the next pick moves to it
// by waiting 3, 5, or 6 results instead of 4
module symbol_timing(clk, reset, in_valid, in_i, in_q, sym_valid);
	input logic clk, reset;
	input logic in_valid; // High for one clock when in_i and in_q are ready, 6 kHz
	input logic signed [7:0] in_i, in_q; // Have to be held for the next 5 clocks
	output logic sym_valid; // High for one clock to keep in_i and in_q as a symbol, 1500 Hz

	// One adder does three steps in a row: add |I|, add |Q|, and take off 1/16 of the average
	enum logic [2:0] {IDLE, ADD_I, ADD_Q, SHRINK, MOVE} ps, ns;
	logic [7:0] abs_i, abs_q; // Unsigned, so -128 becomes +128 without overflowing
	logic [6:0] loud_i, loud_q; // Half of those
	// Average loudness of each position times 16. avg0 is the position of this result,
	// avg1 is the position of the next result, and so on
	logic [11:0] avg0, avg1, avg2, avg3;
	logic [7:0] shrink; // 1/16 of avg0
	logic [11:0] add;
	logic [2:0] skip; // Results to skip before the next pick, 3 normally

	assign abs_i = in_i[7] ? -in_i : in_i;
	assign abs_q = in_q[7] ? -in_q : in_q;
	assign loud_i = abs_i[7:1];
	assign loud_q = abs_q[7:1];
	assign shrink = avg0[11:4];

	// State register w/synchronous reset
	always_ff @(posedge clk)
		if (reset)
			ps <= IDLE;
		else
			ps <= ns;
	// Next state logic
	always_comb begin
		case (ps)
			IDLE: if (in_valid) ns = ADD_I;
				else ns = IDLE;
			ADD_I: ns = ADD_Q;
			ADD_Q: ns = SHRINK;
			SHRINK: ns = MOVE;
			default: ns = IDLE;
		endcase
	end

	// What to add on each step. To subtract, flip all the bits and add 1
	always_comb begin
		case (ps)
			ADD_I: add = {5'd0, loud_i};
			ADD_Q: add = {5'd0, loud_q};
			default: add = ~{4'd0, shrink};
		endcase
	end

	always_ff @(posedge clk) begin
		if (reset) begin
			avg0 <= 0;
			avg1 <= 0;
			avg2 <= 0;
			avg3 <= 0;
			skip <= 3'd3;
			sym_valid <= 0;
		end else begin
			sym_valid <= (ps == MOVE) & (skip == 0);
			if (ps == ADD_I | ps == ADD_Q | ps == SHRINK)
				avg0 <= avg0 + add + {11'd0, ps == SHRINK};
			if (ps == MOVE) begin
				// Move every position up by one for the next result
				avg0 <= avg1;
				avg1 <= avg2;
				avg2 <= avg3;
				avg3 <= avg0;
				if (skip != 0) skip <= skip - 3'd1;
				else if (avg2 > avg0) skip <= 3'd5; // Move two
				else if (avg1 > avg0) skip <= 3'd4; // Move one later
				else if (avg3 > avg0) skip <= 3'd2; // Move one earlier
				else skip <= 3'd3; // Stay
			end
		end
	end
endmodule
