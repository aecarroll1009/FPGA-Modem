// Accumulator: a register that holds the FIR's running sum
module accumulator(q, d, clk, reset);
	input logic signed [21:0] d;
	input logic clk, reset;
	output logic signed [21:0] q;

	always_ff @(posedge clk) begin
		if (reset)
			q <= 0;
		else
			q <= d;
	end
endmodule
