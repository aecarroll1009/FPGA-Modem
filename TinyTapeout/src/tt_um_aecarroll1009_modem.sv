// Top level of the chip, with the port names Tiny Tapeout needs
//
// ui_in[7:0]    data byte in
// uio_in[0]     write strobe
// uio_in[3:1]   address, see byte_bus.sv
// uo_out[7:0]   decoded byte, or the top 8 bits of the symbol I or Q
// uio_out[4]    flips every time there is a new byte or symbol on uo_out
// uio_out[5]    last received bit
// uio_out[7:6]  receiver state: 0 idle, 1 searching, 2 receiving, 3 done
module tt_um_aecarroll1009_modem(ui_in, uo_out, uio_in, uio_out, uio_oe, ena, clk, rst_n);
	input logic [7:0] ui_in;
	output logic [7:0] uo_out;
	input logic [7:0] uio_in;
	output logic [7:0] uio_out;
	output logic [7:0] uio_oe; // 1 makes that uio pin an output
	input logic ena; // Always 1 when the chip is on, not used
	input logic clk;
	input logic rst_n; // Reset, active low

	logic reset1, reset; // Brings reset in time with clk
	logic sample_ready, sample_valid;
	logic signed [7:0] sample;
	logic [23:0] phase_inc;
	logic arm, test_mode, test_valid, test_bit;
	logic [1:0] view;
	logic iq_valid, sym_valid;
	logic signed [11:0] iq_i, iq_q, sym_i, sym_q;
	logic [7:0] top_i, top_q; // Top 8 bits of the symbol
	logic det_valid, det_bit; // Bits from the detector
	logic bit_valid, rx_bit; // Bits going to the deframer
	logic wr_en;
	logic [7:0] wr_data;
	logic [7:0] last_byte; // Last decoded byte
	logic last_bit;
	logic new_output; // Flips when uo_out changes
	logic [1:0] state;

	always_ff @(posedge clk) begin
		reset1 <= ~rst_n;
		reset <= reset1;
	end

	byte_bus bus (.clk, .reset, .strobe(uio_in[0]), .addr(uio_in[3:1]), .data(ui_in), .sample_ready, .sample_valid,
		.sample, .phase_inc, .arm, .view, .test_mode, .test_valid, .test_bit);

	rx_top rx (.clk, .reset, .phase_inc, .in_valid(sample_valid), .in_ready(sample_ready), .sample,
		.out_valid(iq_valid), .iq_i, .iq_q);

	symbol_timing timing (.clk, .reset, .in_valid(iq_valid), .in_i(iq_i), .in_q(iq_q), .sym_valid, .sym_i, .sym_q);

	diff_detector detector (.clk, .reset, .sym_valid, .sym_i, .sym_q, .bit_valid(det_valid), .rx_bit(det_bit));

	// In test mode the deframer gets its bits from the byte bus
	assign bit_valid = test_mode ? test_valid : det_valid;
	assign rx_bit = test_mode ? test_bit : det_bit;

	// The RAM is off the chip, so the address, length, and count are not used
	deframer defr (.clk, .reset, .arm, .bit_valid, .rx_bit, .wr_addr(), .wr_data, .wr_en, .length(), .done(),
		.state, .count());

	always_ff @(posedge clk) begin
		if (reset) begin
			last_byte <= 0;
			last_bit <= 0;
			new_output <= 0;
		end else begin
			if (wr_en)
				last_byte <= wr_data;
			if (bit_valid)
				last_bit <= rx_bit;
			if (view == 0) begin
				if (wr_en) new_output <= ~new_output;
			end else begin
				if (sym_valid) new_output <= ~new_output;
			end
		end
	end

	assign top_i = sym_i[11:4];
	assign top_q = sym_q[11:4];
	always_comb begin
		case (view)
			1: uo_out = top_i;
			2: uo_out = top_q;
			default: uo_out = last_byte;
		endcase
	end

	assign uio_out = {state, last_bit, new_output, 4'b0000};
	assign uio_oe = 8'b11110000;
endmodule
