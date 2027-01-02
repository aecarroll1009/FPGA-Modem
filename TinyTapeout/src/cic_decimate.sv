// CIC decimator: averages the last 32 samples, which is one full symbol at 1500 baud, and gives
// out one result for every 8 samples, dropping the rate from 48 kHz to 6 kHz
//
// Keeps a running total of every sample. The sum of the last 32 is the total now minus the total
// 32 samples ago, so it only has to save the total every 8 samples, and not the samples themselves.
// The totals wrap around, but the difference is still right since it always fits in 22 bits
module cic_decimate(clk, reset, in_valid, in_i, in_q, out_valid, out_i, out_q);
	input logic clk, reset, in_valid;
	input logic signed [16:0] in_i, in_q;
	output logic out_valid; // High for one clock when out_i and out_q are ready
	output logic signed [16:0] out_i, out_q;
	logic signed [21:0] total_i, total_q; // Sum of every sample so far
	logic signed [21:0] new_i, new_q; // Totals with this sample added in
	logic signed [21:0] old_i [0:3]; // Totals from 8, 16, 24, and 32 samples ago
	logic signed [21:0] old_q [0:3];
	logic signed [21:0] sum_i, sum_q; // Sum of the last 32 samples
	logic [2:0] count; // Counts samples 0 to 7, then wraps

	assign new_i = total_i + in_i;
	assign new_q = total_q + in_q;
	assign sum_i = new_i - old_i[3];
	assign sum_q = new_q - old_q[3];

	always_ff @(posedge clk) begin
		out_valid <= 0;
		if (reset) begin
			count <= 0;
			total_i <= 0;
			total_q <= 0;
			for (int k = 0; k < 4; k++) begin
				old_i[k] <= 0;
				old_q[k] <= 0;
			end
		end else if (in_valid) begin
			count <= count + 1'b1;
			total_i <= new_i;
			total_q <= new_q;
			if (count == 7) begin
				// Divide the sums by 32 to get the averages
				out_valid <= 1;
				out_i <= sum_i[21:5];
				out_q <= sum_q[21:5];
				old_i[0] <= new_i;
				old_q[0] <= new_q;
				for (int k = 1; k < 4; k++) begin
					old_i[k] <= old_i[k-1];
					old_q[k] <= old_q[k-1];
				end
			end
		end
	end
endmodule
