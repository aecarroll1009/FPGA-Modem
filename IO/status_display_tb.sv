`timescale 1ns/1ps

// Status display testbench: checks the word for each state, also covers hex7seg
module status_display_tb;
	logic [1:0] state = 0;
	logic [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;

	status_display dut (.*);

	// All 6 displays together, and the segments for each letter, 0 is on
	logic [41:0] word;
	assign word = {HEX5, HEX4, HEX3, HEX2, HEX1, HEX0};
	logic [6:0] A = 7'b0001000, C = 7'b1000110, D = 7'b0100001, E = 7'b0000110, H = 7'b0001001;
	logic [6:0] I = 7'b1111001, L = 7'b1000111, N = 7'b0101011, O = 7'b0100011, R = 7'b0101111;
	logic [6:0] S = 7'b0010010, OFF = 7'b1111111;

	initial begin
		#10;
		if (word !== {I, D, L, E, OFF, OFF}) $fatal(1, "state 0 should say IdLE, got %b", word);

		state = 1; #10;
		if (word !== {S, E, A, R, C, H}) $fatal(1, "state 1 should say SEArCH, got %b", word);

		state = 2; #10;
		if (word !== {R, E, C, E, I, OFF}) $fatal(1, "state 2 should say rECEI, got %b", word);

		state = 3; #10;
		if (word !== {D, O, N, E, OFF, OFF}) $fatal(1, "state 3 should say donE, got %b", word);

		$display("PASS: status_display");
		$finish;
	end
endmodule
