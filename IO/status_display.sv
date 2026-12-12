// Status display: spells the receiver state across HEX5-HEX0,
// IdLE, SEArCH, rECEI, or donE
module status_display(state, HEX0, HEX1, HEX2, HEX3, HEX4, HEX5);
	input logic [1:0] state; // Receiver state from the deframer, 0 idle, 1 searching, 2 receiving, 3 done
	output logic [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
	logic [5:0][4:0] code; // hex7seg value for each display, code[5] is HEX5
	logic [5:0] blank; // Displays left blank

	// hex7seg codes: 0-F hex digits (1 = I, 5 = S), 16 L, 17 r, 18 H, 19 n, 20 o, 21 u
	always_comb begin
		case (state)
			2'd0: begin code = {5'h1, 5'hD, 5'd16, 5'hE, 5'h0, 5'h0}; blank = 6'b000011; end // IdLE
			2'd1: begin code = {5'h5, 5'hE, 5'hA, 5'd17, 5'hC, 5'd18}; blank = 6'b000000; end // SEArCH
			2'd2: begin code = {5'd17, 5'hE, 5'hC, 5'hE, 5'h1, 5'h0}; blank = 6'b000001; end // rECEI
			default: begin code = {5'hD, 5'd20, 5'd19, 5'hE, 5'h0, 5'h0}; blank = 6'b000011; end // donE
		endcase
	end

	hex7seg h5 (.value(code[5]), .blank(blank[5]), .seg(HEX5));
	hex7seg h4 (.value(code[4]), .blank(blank[4]), .seg(HEX4));
	hex7seg h3 (.value(code[3]), .blank(blank[3]), .seg(HEX3));
	hex7seg h2 (.value(code[2]), .blank(blank[2]), .seg(HEX2));
	hex7seg h1 (.value(code[1]), .blank(blank[1]), .seg(HEX1));
	hex7seg h0 (.value(code[0]), .blank(blank[0]), .seg(HEX0));
endmodule
