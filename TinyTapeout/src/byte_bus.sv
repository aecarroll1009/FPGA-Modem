// Byte bus: takes bytes written from off the chip and turns them into samples and settings
//
// To write a byte, set data and addr, raise strobe for at least 3 clocks, then lower it for at
// least 3 clocks. data and addr have to stay the same while strobe is high
//
// Address 0: one 8-bit audio sample
// Address 1, 2, 3: low, middle, and high byte of phase_inc
// Address 4: control
//   bit 0    start searching for a new frame
//   bit 2:1  what the output pins show: 0 decoded bytes, 1 symbol I, 2 symbol Q
//   bit 3    test mode, the deframer gets its bits from address 5
// Address 5: one bit for the deframer, in bit 0
module byte_bus(clk, reset, strobe, addr, data, sample_ready, sample_valid, sample, phase_inc,
	arm, view, test_mode, test_valid, test_bit);
	input logic clk, reset;
	input logic strobe; // Not in time with clk
	input logic [2:0] addr;
	input logic [7:0] data;
	input logic sample_ready; // The mixer can take a sample
	output logic sample_valid; // High until the mixer takes the sample
	output logic signed [7:0] sample;
	output logic [23:0] phase_inc; // Carrier frequency, round(f / 48000 * 2^24)
	output logic arm; // High for one clock to start searching
	output logic [1:0] view;
	output logic test_mode;
	output logic test_valid; // High for one clock when test_bit is ready
	output logic test_bit;
	logic strobe1, strobe2, strobe3; // Strobe delayed by 1, 2, and 3 clocks
	logic write; // High for one clock per write

	// The first two flip flops bring strobe in time with clk, the third is for finding its rising edge
	always_ff @(posedge clk) begin
		if (reset) begin
			strobe1 <= 0;
			strobe2 <= 0;
			strobe3 <= 0;
		end else begin
			strobe1 <= strobe;
			strobe2 <= strobe1;
			strobe3 <= strobe2;
		end
	end
	assign write = strobe2 & ~strobe3;

	always_ff @(posedge clk) begin
		if (reset) begin
			sample_valid <= 0;
			sample <= 0;
			phase_inc <= 24'h391111; // 10.7 kHz
			arm <= 1; // Start searching right after reset
			view <= 0;
			test_mode <= 0;
			test_valid <= 0;
			test_bit <= 0;
		end else begin
			arm <= 0;
			test_valid <= 0;
			if (sample_ready)
				sample_valid <= 0;
			if (write) begin
				case (addr)
					0: begin
						sample <= data;
						sample_valid <= 1;
					end
					1: phase_inc[7:0] <= data;
					2: phase_inc[15:8] <= data;
					3: phase_inc[23:16] <= data;
					4: begin
						arm <= data[0];
						view <= data[2:1];
						test_mode <= data[3];
					end
					5: begin
						test_bit <= data[0];
						test_valid <= 1;
					end
					default: ; // Nothing at 6 and 7
				endcase
			end
		end
	end
endmodule
