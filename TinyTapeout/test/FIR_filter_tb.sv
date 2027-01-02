`timescale 1ns/1ps

// FIR testbench: checks that the output is the average of the last 32 samples
module FIR_filter_tb;
	logic clk = 0, reset = 1, in_valid = 0;
	logic signed [16:0] Data_In = 0, Data_Out;

	FIR_filter dut (.*);

	always #5 clk = ~clk;

	initial begin
		repeat (500) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	// Data_Out is ready the same clock as Data_In, so it is checked before the rising edge
	initial begin
		repeat (2) @(posedge clk);

		// one sample of 3200 gives 3200 / 32 = 100 for 32 samples, then 0
		for (int k = 0; k < 34; k++) begin
			@(negedge clk) reset = 0; in_valid = 1;
			Data_In = (k == 0) ? 3200 : 0;
			#1;
			if (k < 32 && Data_Out !== 100) $fatal(1, "impulse sample %0d: expected 100, got %0d", k, Data_Out);
			if (k >= 32 && Data_Out !== 0) $fatal(1, "impulse sample %0d: expected 0, got %0d", k, Data_Out);
		end

		// constant 320 goes up by 10 each sample until the window is full
		for (int k = 1; k <= 40; k++) begin
			@(negedge clk) Data_In = 320;
			#1;
			if (k <= 32 && Data_Out !== 10 * k) $fatal(1, "ramp sample %0d: expected %0d, got %0d", k, 10 * k, Data_Out);
			if (k > 32 && Data_Out !== 320) $fatal(1, "constant: expected 320, got %0d", Data_Out);
		end

		// samples are ignored when in_valid is low
		@(negedge clk) in_valid = 0; Data_In = 32000;
		repeat (10) @(negedge clk);
		in_valid = 1; Data_In = 320;
		#1;
		if (Data_Out !== 320) $fatal(1, "in_valid low: expected 320, got %0d", Data_Out);

		// biggest negative number should not overflow
		Data_In = -65536;
		repeat (33) @(negedge clk);
		if (Data_Out !== -65536) $fatal(1, "min: expected -65536, got %0d", Data_Out);

		// reset clears the window
		@(negedge clk) reset = 1; in_valid = 0; Data_In = 0;
		@(negedge clk) reset = 0;
		#1;
		if (Data_Out !== 0) $fatal(1, "reset: expected 0, got %0d", Data_Out);

		$display("PASS: FIR_filter");
		$finish;
	end
endmodule
