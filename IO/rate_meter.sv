// Rate meter: counts how many samples arrive each second to measure the codec sample rate
module rate_meter(clk, reset, tick, rate);
	input logic clk, reset;
	input logic tick; // High for one clock per sample
	output logic [19:0] rate; // Samples counted in the last full second
	logic [25:0] clocks; // Counts 50,000,000 clocks, one second at 50 MHz
	logic [19:0] count; // Samples so far this second

	always_ff @(posedge clk) begin
		if (reset) begin
			clocks <= 0;
			count <= 0;
			rate <= 0;
		end else if (clocks == 49999999) begin
			clocks <= 0;
			count <= 0;
			rate <= count + tick;
		end else begin
			clocks <= clocks + 1'b1;
			if (tick)
				count <= count + 1'b1;
		end
	end
endmodule
