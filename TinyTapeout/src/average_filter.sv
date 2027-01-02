// Average filter: averages the last 32 samples, which is one full symbol at 1500 baud, and gives
// out one result for every 8 samples, dropping the rate from 48 kHz to 6 kHz
//
// Adds up 8 samples at a time, and saves the last 3 of these sums. The newest sum and the 3 saved
// ones together cover 32 samples.
//
// I and Q take turns using the same adders. Everything is stored in two halves, a and b. The adders
// always work on a, and the halves swap on every step, so a is I on one clock and Q on the next
module average_filter(clk, reset, take_i, take_q, product, negative, out_valid, out_i, out_q);
	input logic clk, reset;
	input logic take_i, take_q; // Add the product to I, and then to Q on the next clock
	input logic signed [8:0] product;
	input logic negative; // Subtract the product instead
	output logic out_valid; // High for one clock when out_i and out_q are ready
	output logic signed [7:0] out_i, out_q; // Held until the next result starts
	logic signed [11:0] total_a, total_b; // Sum of up to 8 samples
	logic signed [11:0] add, new_total;
	logic signed [7:0] newest; // Finished sum of 8 samples, without the lowest 4 bits
	logic signed [7:0] old1_a, old2_a, old3_a; // The 3 sums before that, old3 is the oldest
	logic signed [7:0] old1_b, old2_b, old3_b;
	logic signed [9:0] sum; // Sum of all 4
	logic [2:0] count; // Counts samples 0 to 7, then wraps
	logic finish_i, finish_q; // Work out the results for I, and then for Q on the next clock

	// To subtract, flip all the bits and add 1
	always_comb begin
		add = product;
		if (negative) add = ~add;
	end
	assign new_total = total_a + add + {11'd0, negative};

	assign newest = total_a[11:4];
	assign sum = newest + old1_a + old2_a + old3_a;

	always_ff @(posedge clk) begin
		if (reset) begin
			total_a <= 0;
			total_b <= 0;
			old1_a <= 0;
			old2_a <= 0;
			old3_a <= 0;
			old1_b <= 0;
			old2_b <= 0;
			old3_b <= 0;
			count <= 0;
			finish_i <= 0;
			finish_q <= 0;
			out_valid <= 0;
			out_i <= 0;
			out_q <= 0;
		end else begin
			if (take_q)
				count <= count + 3'd1;
			finish_i <= take_q & (count == 7);
			finish_q <= finish_i;
			out_valid <= finish_q;

			if (take_i | take_q) begin
				total_a <= total_b;
				total_b <= new_total;
			end else if (finish_i | finish_q) begin
				// Start the next total from 0, and move the sums back by one
				total_a <= total_b;
				total_b <= 0;
				old1_a <= old1_b;
				old2_a <= old2_b;
				old3_a <= old3_b;
				old1_b <= newest;
				old2_b <= old1_a;
				old3_b <= old2_a;
				// I goes into out_q first, and moves to out_i when Q comes in
				out_i <= out_q;
				out_q <= sum[9:2];
			end
		end
	end
endmodule
