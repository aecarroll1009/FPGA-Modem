// Differential detector: compares each symbol with the one before it,
// the bit is the sign of I*I' + Q*Q', so no carrier phase lock is needed
//
// Does both multiplies with one adder, like long multiplication. It goes through the bits of I
// and Q from the bottom up: add I' if this bit of I is 1, add Q' if this bit of Q is 1, then halve
// the sum. Halving drops the lowest bit, which is fine since only the sign is needed.
// The top bit is the sign bit, which counts as negative, so that one subtracts
module diff_detector(clk, reset, sym_valid, sym_i, sym_q, bit_valid, rx_bit, prev_i, prev_q);
	input logic clk, reset;
	input logic sym_valid; // High for one clock when sym_i and sym_q are ready
	input logic signed [7:0] sym_i, sym_q; // Have to be held for the next 16 clocks
	output logic bit_valid; // High for one clock when rx_bit is ready, 17 clocks after sym_valid
	output logic rx_bit; // Detected bit, 1 when the phase flipped, 0 when it did not
	output logic signed [7:0] prev_i, prev_q; // The last symbol that was finished

	logic busy; // High while going through the bits
	logic [2:0] n; // Which bit of I and Q is being used, 0 up to 7
	logic on_q; // Each bit takes two clocks, first I and then Q
	logic signed [9:0] sum, next_sum;
	logic signed [9:0] add; // I', Q', or 0
	logic subtract;
	logic last; // Adding the last one

	// To subtract, flip all the bits and add 1
	assign subtract = (n == 7);
	always_comb begin
		add = 0;
		if (on_q) begin
			if (sym_q[n]) add = prev_q;
		end else begin
			if (sym_i[n]) add = prev_i;
		end
		if (subtract) add = ~add;
	end
	assign next_sum = sum + add + {9'd0, subtract};
	assign last = busy & on_q & (n == 7);

	// The first symbol after reset is compared with 0, so its bit means nothing,
	// the deframer is still in the preamble then
	always_ff @(posedge clk) begin
		if (reset) begin
			prev_i <= 0;
			prev_q <= 0;
			busy <= 0;
			n <= 0;
			on_q <= 0;
			sum <= 0;
			bit_valid <= 0;
			rx_bit <= 0;
		end else begin
			bit_valid <= last;
			if (sym_valid) begin
				busy <= 1;
				n <= 0;
				on_q <= 0;
				sum <= 0;
			end else if (busy) begin
				on_q <= ~on_q;
				if (on_q) begin
					sum <= next_sum >>> 1;
					n <= n + 3'd1;
				end else
					sum <= next_sum;
			end
			if (last) begin
				busy <= 0;
				rx_bit <= next_sum[9]; // Sign bit, 1 when the sum is negative
				prev_i <= sym_i;
				prev_q <= sym_q;
			end
		end
	end
endmodule
