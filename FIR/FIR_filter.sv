// Moving average FIR: averages the last 32 samples, which is one full symbol at 1500 baud
module FIR_filter(Data_In, Data_Out, clk, reset, in_valid);
	input logic clk, reset, in_valid;
	input logic signed [16:0] Data_In;
	output logic signed [16:0] Data_Out;
	logic signed [16:0] window [0:31]; // Last 32 samples, window[31] is the oldest
	logic signed [21:0] acc_sum, acc_out; // 22 bits holds the sum of 32 17-bit samples

	// Shift each new sample in, so window[31] is always the sample from 32 ago
	always_ff @(posedge clk) begin
		if (reset) begin
			for (int k = 0; k < 32; k++)
				window[k] <= 0;
		end else if (in_valid) begin
			window[0] <= Data_In;
			for (int k = 1; k < 32; k++)
				window[k] <= window[k-1];
		end
	end

	// Add the new sample and subtract the one leaving the window
	assign acc_sum = acc_out + Data_In - window[31];

	// Only update the sum when there is a new sample
	accumulator acc (.q(acc_out), .d(in_valid ? acc_sum : acc_out), .clk, .reset);

	// Divide the sum by 32 to get the average
	assign Data_Out = acc_sum[21:5];
endmodule
