// Byte bus: takes bytes written from off the chip and turns them into samples and settings
//
// To write a byte, set data and addr, raise strobe for at least 4 clocks, then lower it for at
// least 4 clocks. data and addr have to stay the same while strobe is high
//
// Address 0: one 8-bit audio sample
// Address 1: low 8 bits of phase_inc
// Address 2: high 4 bits of phase_inc
// Address 3: control
//   bit 0    start searching for a new frame
//   bit 1    test mode, the deframer gets its bits from address 4
// Address 4: one bit for the deframer, in bit 0
module byte_bus(clk, reset, strobe, addr, data, take_i, take_q, phase_inc, arm, test_mode, test_valid);
	input logic clk, reset;
	input logic strobe; // Not in time with clk
	input logic [2:0] addr;
	input logic [7:0] data;
	output logic take_i; // High for one clock to use data as a sample for I
	output logic take_q; // High for one clock after that, to use the same sample for Q
	output logic [11:0] phase_inc; // Carrier frequency, round(f / 48000 * 2^12)
	output logic arm; // High for one clock to start searching
	output logic test_mode;
	output logic test_valid; // High for one clock to use data[0] as a bit for the deframer
	logic strobe1, strobe2, strobe3, strobe4; // Strobe delayed by 1, 2, 3, and 4 clocks
	logic write; // High for one clock per write
	logic write2; // High for one clock after write

	// The first two flip flops bring strobe in time with clk, the others are for finding its rising edge
	always_ff @(posedge clk) begin
		if (reset) begin
			strobe1 <= 0;
			strobe2 <= 0;
			strobe3 <= 0;
			strobe4 <= 0;
		end else begin
			strobe1 <= strobe;
			strobe2 <= strobe1;
			strobe3 <= strobe2;
			strobe4 <= strobe3;
		end
	end
	assign write = strobe2 & ~strobe3;
	assign write2 = strobe3 & ~strobe4;

	assign take_i = write & (addr == 0);
	assign take_q = write2 & (addr == 0);
	assign arm = write & (addr == 3) & data[0];
	assign test_valid = write & (addr == 4);

	always_ff @(posedge clk) begin
		if (reset) begin
			phase_inc <= 12'd913; // 10.7 kHz
			test_mode <= 0;
		end else if (write) begin
			if (addr == 1) phase_inc[7:0] <= data;
			if (addr == 2) phase_inc[11:8] <= data[3:0];
			if (addr == 3) test_mode <= data[1];
		end
	end
endmodule
