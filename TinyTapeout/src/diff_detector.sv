// Differential detector: compares each symbol with the one before it,
// the bit is the sign of I*I' + Q*Q', so no carrier phase lock is needed
//
// Does both multiplies with one adder, like long multiplication. It goes through the bits of I
// and Q from the top down: double the sum, then add I' if this bit of I is 1, then add Q' if this
// bit of Q is 1. The top bit is the sign bit, which counts as negative, so that one subtracts
module diff_detector(clk, reset, sym_valid, sym_i, sym_q, bit_valid, rx_bit);
	input logic clk, reset;
	input logic sym_valid; // High for one clock when sym_i and sym_q are ready
	input logic signed [11:0] sym_i, sym_q; // One IQ sample per symbol, held until the next sym_valid
	output logic bit_valid; // High for one clock when rx_bit is ready, 25 clocks after sym_valid
	output logic rx_bit; // Detected bit, 1 when the phase flipped, 0 when it did not

	logic signed [11:0] prev_i, prev_q; // The symbol before this one
	logic busy; // High while going through the bits
	logic [3:0] n; // Which bit of I and Q is being used, 11 down to 0
	logic on_q; // Each bit takes two clocks, first I and then Q
	logic signed [24:0] sum, start, next_sum; // Ends up as I*I' + Q*Q'
	logic signed [11:0] add; // I', Q', or 0
	logic last; // Adding the last one

	assign start = on_q ? sum : sum <<< 1;
	always_comb begin
		if (on_q)
			add = sym_q[n] ? prev_q : 12'sd0;
		else
			add = sym_i[n] ? prev_i : 12'sd0;
	end
	assign next_sum = (n == 11) ? start - add : start + add;
	assign last = busy & on_q & (n == 0);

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
				n <= 4'd11;
				on_q <= 0;
				sum <= 0;
			end else if (busy) begin
				sum <= next_sum;
				on_q <= ~on_q;
				if (on_q)
					n <= n - 4'd1;
			end
			if (last) begin
				busy <= 0;
				rx_bit <= next_sum[24]; // Sign bit, 1 when the sum is negative
				prev_i <= sym_i;
				prev_q <= sym_q;
			end
		end
	end
endmodule
