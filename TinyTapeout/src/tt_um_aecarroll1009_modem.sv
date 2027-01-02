// Top level of the chip, with the port names Tiny Tapeout needs
//
// ui_in[7:0]    data byte in
// uio_in[0]     write strobe
// uio_in[3:1]   address, see byte_bus.sv
// uo_out[7:0]   decoded byte. While the address is 6 or 7, the last symbol's I or Q instead
// uio_out[4]    flips every time there is a new decoded byte, which has to be read before the next bit
// uio_out[5]    last received bit
// uio_out[6]    flips every time there is a new bit
// uio_out[7]    high once the sync word has been found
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
	logic [2:0] addr;
	logic take_i, take_q; // Use the sample for I, and then for Q
	logic [11:0] phase_inc;
	logic arm, test_mode, test_valid;
	logic signed [8:0] product;
	logic negative;
	logic avg_valid, sym_valid;
	logic signed [7:0] avg_i, avg_q; // Filter results, 4 per symbol
	logic signed [7:0] sym_i, sym_q; // Last symbol
	logic det_valid, det_bit; // Bits from the detector
	logic bit_valid, rx_bit; // Bits going to the deframer
	logic [7:0] data;
	logic new_byte, new_bit, receiving;

	always_ff @(posedge clk) begin
		reset1 <= ~rst_n;
		reset <= reset1;
	end

	assign addr = uio_in[3:1];
	byte_bus bus (.clk, .reset, .strobe(uio_in[0]), .addr, .data(ui_in), .take_i, .take_q, .phase_inc,
		.arm, .test_mode, .test_valid);

	mixer_core mixer (.clk, .reset, .phase_inc, .take_i, .take_q, .sample(ui_in), .product, .negative);

	average_filter filter (.clk, .reset, .take_i, .take_q, .product, .negative,
		.out_valid(avg_valid), .out_i(avg_i), .out_q(avg_q));

	symbol_timing timing (.clk, .reset, .in_valid(avg_valid), .in_i(avg_i), .in_q(avg_q), .sym_valid);

	// The filter holds its results long enough for the detector to use them
	diff_detector detector (.clk, .reset, .sym_valid, .sym_i(avg_i), .sym_q(avg_q),
		.bit_valid(det_valid), .rx_bit(det_bit), .prev_i(sym_i), .prev_q(sym_q));

	// In test mode the deframer gets its bits from the byte bus
	assign bit_valid = test_mode ? test_valid : det_valid;
	assign rx_bit = test_mode ? ui_in[0] : det_bit;

	deframer defr (.clk, .reset, .arm, .bit_valid, .rx_bit, .data, .new_byte, .receiving);

	always_ff @(posedge clk)
		if (reset)
			new_bit <= 0;
		else if (bit_valid)
			new_bit <= ~new_bit;

	always_comb begin
		case (addr)
			6: uo_out = sym_i;
			7: uo_out = sym_q;
			default: uo_out = data;
		endcase
	end

	assign uio_out = {receiving, new_bit, data[0], new_byte, 4'b0000};
	assign uio_oe = 8'b11110000;
endmodule
