// Differential detector: compares each symbol with the one before it,
// the bit is the sign of I*I' + Q*Q', so no carrier phase lock is needed
module diff_detector(clk, reset, sym_valid, sym_i, sym_q, bit_valid, rx_bit, det_valid, det_i, det_q);
	input logic clk, reset;
	input logic sym_valid; // High for one clock when sym_i and sym_q are ready
	input logic signed [16:0] sym_i, sym_q; // One IQ sample per symbol
	output logic bit_valid; // High for one clock when rx_bit is ready
	output logic rx_bit; // Detected bit, 1 when the phase flipped, 0 when it did not
	output logic det_valid; // High for one clock when det_i and det_q are ready, for the display
	output logic signed [16:0] det_i, det_q; // Detector output for the display

	logic signed [16:0] prev_i, prev_q; // The symbol before this one
	logic signed [34:0] dot; // I*I' + Q*Q', positive when the phase stayed, negative when it flipped
	logic signed [34:0] crs; // Q*I' - I*Q', how far the phase turned past 0 or 180 degrees

	// Symbol times the previous symbol's conjugate, the same as Differential Phasor in PC/dbpsk_demod.grc
	assign dot = sym_i * prev_i + sym_q * prev_q;
	assign crs = sym_q * prev_i - sym_i * prev_q;

	// Outputs are ready the clock after sym_valid. The first symbol after reset is compared
	// with 0, so its bit means nothing, the deframer is still in the preamble then
	always_ff @(posedge clk) begin
		if (reset) begin
			prev_i <= 0;
			prev_q <= 0;
			bit_valid <= 0;
			rx_bit <= 0;
			det_valid <= 0;
			det_i <= 0;
			det_q <= 0;
		end else begin
			bit_valid <= sym_valid;
			det_valid <= sym_valid;
			if (sym_valid) begin
				rx_bit <= dot[34]; // Sign bit, 1 when dot is negative
				det_i <= dot[34:18]; // Top 17 bits so the display ports never overflow
				det_q <= crs[34:18];
				prev_i <= sym_i;
				prev_q <= sym_q;
			end
		end
	end
endmodule
