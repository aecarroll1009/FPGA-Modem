// RX chain: mixes the input down to baseband, averages it, then keeps every 8th sample
module rx_top(clk, reset, phase_inc, in_valid, in_ready, adc_i, adc_q, out_valid, iq_i, iq_q);
	input logic clk, reset;
	input logic [23:0] phase_inc; // Carrier frequency, round(f / fs * 2^24)
	input logic in_valid;
	output logic in_ready; // High when a new sample can be taken
	input logic signed [15:0] adc_i, adc_q;
	output logic out_valid; // High for one clock when iq_i and iq_q are ready
	output logic signed [16:0] iq_i, iq_q;
	logic mix_valid;
	logic signed [16:0] mix_i, mix_q, avg_i, avg_q;

	mixer_core mixer (.clk, .reset, .phase_inc, .in_valid, .in_ready, .xi(adc_i), .xq(adc_q),
		.out_valid(mix_valid), .mix_i, .mix_q);

	FIR_filter fir_i (.Data_In(mix_i), .Data_Out(avg_i), .clk, .reset, .in_valid(mix_valid));
	FIR_filter fir_q (.Data_In(mix_q), .Data_Out(avg_q), .clk, .reset, .in_valid(mix_valid));

	decimate dec (.clk, .reset, .in_valid(mix_valid), .in_i(avg_i), .in_q(avg_q),
		.out_valid, .out_i(iq_i), .out_q(iq_q));
endmodule
