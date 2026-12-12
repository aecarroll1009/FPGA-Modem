// Two flip-flop synchronizer for button inputs
module twodFF (q, d, clk);
	output logic q;
	input logic d, clk;
	logic q1;
	always_ff @(posedge clk) begin
		q1 <= d;
	end
	always_ff @(posedge clk) begin
		q <= q1;
	end
endmodule
