// Rate meter testbench: ticks every 1000 clocks, so one second should count 50000
module rate_meter_tb();
	logic clk, reset, tick;
	logic [19:0] rate;
	parameter T = 20;
	rate_meter dut (.*);

	initial begin
		clk <= 0;
		forever #(T/2) clk <= ~clk;
	end

	// One tick every 1000 clocks
	initial begin
		tick <= 0;
		forever begin
			repeat(999) @(posedge clk);
			tick <= 1;
			@(posedge clk);
			tick <= 0;
		end
	end

	initial begin
		reset <= 1;
		repeat(3) @(posedge clk);
		reset <= 0;
		// Wait just over two seconds so rate updates twice
		repeat(100000010) @(posedge clk);
		$display("rate = %0d, expected 50000", rate);
		$stop();
	end
endmodule
