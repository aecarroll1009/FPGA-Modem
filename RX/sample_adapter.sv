// Sample adapter: takes each Mic In sample from the codec, keeps the left channel,
// cuts it from 24 to 16 bits with a selectable gain shift, and hands it to rx_top
module sample_adapter(clk, reset, gain_sel, read_ready, readdata_left, read, in_ready, in_valid, sample);
	input logic clk, reset;
	input logic [1:0] gain_sel; // Gain of 1, 2, 4, or 8 (shift left by 0 to 3)
	input logic read_ready; // Codec has a Mic In sample waiting
	input logic signed [23:0] readdata_left; // Mic In left channel from the codec
	output logic read; // Takes the waiting sample from the codec
	input logic in_ready; // rx_top can take a new sample
	output logic in_valid; // High until rx_top takes sample, normally one clock at 48 kHz
	output logic signed [15:0] sample; // Mic In sample after the gain shift
	logic new_sample; // High for one clock per Mic In sample
	logic signed [26:0] shifted; // 24-bit sample shifted left by up to 3
	logic signed [15:0] scaled; // Top 16 bits of shifted, stopped at the 16-bit max and min

	assign read = read_ready;

	// read_ready stays high one extra clock after each read, so a new sample is its rising edge
	userInput sampleEdge (.clk, .reset, .button(read_ready), .pressed(new_sample));

	// Apply the gain, then keep the top 16 bits, stopping at the max and min instead of wrapping
	assign shifted = readdata_left <<< gain_sel;
	always_comb begin
		if (shifted > 27'sd8388607) scaled = 16'sd32767;
		else if (shifted < -27'sd8388608) scaled = 16'sh8000; // -32768
		else scaled = shifted[23:8];
	end

	// Hold each sample until rx_top takes it, a newer sample replaces the one waiting
	always_ff @(posedge clk) begin
		if (reset) begin
			in_valid <= 0;
			sample <= 0;
		end else if (new_sample) begin
			in_valid <= 1;
			sample <= scaled;
		end else if (in_ready)
			in_valid <= 0;
	end
endmodule
