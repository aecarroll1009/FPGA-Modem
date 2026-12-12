// Level meter: shows how loud the input is on the LEDs, 6 dB per LED
// Takes the biggest |sample| over each 0.1 s (4800 samples) and holds it for the next 0.1 s
module level_meter(clk, reset, in_valid, sample, bar, clip);
	input logic clk, reset;
	input logic in_valid; // One clock per codec sample
	input logic signed [15:0] sample; // Input after the gain shift
	output logic [7:0] bar; // bar[k] lights when the peak is at least 128 << k
	output logic clip; // The peak hit full scale
	logic [15:0] mag; // |sample|, -32768 becomes 32768
	logic [15:0] peak; // Biggest |sample| so far this window
	logic [15:0] shown; // Peak of the last full window, drives the LEDs
	logic [12:0] n; // Samples so far this window

	assign mag = sample[15] ? -sample : sample;

	always_comb begin
		for (int k = 0; k < 8; k++)
			bar[k] = shown >= (16'd128 << k);
	end
	assign clip = shown >= 16'd32767;

	always_ff @(posedge clk) begin
		if (reset) begin
			peak <= 0;
			shown <= 0;
			n <= 0;
		end else if (in_valid) begin
			if (n == 4799) begin
				shown <= (mag > peak) ? mag : peak;
				peak <= 0;
				n <= 0;
			end else begin
				if (mag > peak) peak <= mag;
				n <= n + 1'b1;
			end
		end
	end
endmodule
