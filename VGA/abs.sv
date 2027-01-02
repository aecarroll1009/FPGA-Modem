// Absolute value of a 12-bit signed number
module abs(negval, posval);
	input logic [11:0] negval;
	output logic signed [11:0] posval;
	always_comb begin
		if (negval[11] == 1)
			posval = negval * -1;
		else
			posval = negval;
	end
endmodule
