// RX chain: mixes the input down to baseband, then averages it and keeps every 8th result
module rx_top(clk, reset, phase_inc, in_valid, in_ready, sample, out_valid, iq_i, iq_q);
	input logic clk, reset;
	input logic [23:0] phase_inc; // Carrier frequency, round(f / fs * 2^24)
	input logic in_valid;
	output logic in_ready; // High when a new sample can be taken
	input logic signed [7:0] sample;
	output logic out_valid; // High for one clock when iq_i and iq_q are ready
	output logic signed [11:0] iq_i, iq_q;
	logic mix_valid;
	logic signed [11:0] mix_i, mix_q;

	mixer_core mixer (.clk, .reset, .phase_inc, .in_valid, .in_ready, .sample,
		.out_valid(mix_valid), .mix_i, .mix_q);

	cic_decimate cic (.clk, .reset, .in_valid(mix_valid), .in_i(mix_i), .in_q(mix_q),
		.out_valid, .out_i(iq_i), .out_q(iq_q));
endmodule
