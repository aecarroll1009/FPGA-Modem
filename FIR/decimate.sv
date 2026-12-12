// Decimator: keeps every 8th sample, dropping the rate from 48 kHz to 6 kHz
module decimate(clk, reset, in_valid, in_i, in_q, out_valid, out_i, out_q);
	input logic clk, reset, in_valid;
	input logic signed [16:0] in_i, in_q;
	output logic out_valid; // High for one clock when out_i and out_q are ready
	output logic signed [16:0] out_i, out_q;
	logic [2:0] count; // Counts samples 0 to 7, then wraps

	always_ff @(posedge clk) begin
		out_valid <= 0;
		if (reset)
			count <= 0;
		else if (in_valid) begin
			count <= count + 1'b1;
			if (count == 7) begin
				out_valid <= 1;
				out_i <= in_i;
				out_q <= in_q;
			end
		end
	end
endmodule
