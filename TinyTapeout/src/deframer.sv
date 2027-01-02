// Deframer: finds the sync word, then packs the bits after it into bytes
//
// Frame format, from PC/make_frame.py, each byte sent most significant bit first:
//   preamble  32 bytes of 0xFF
//   sync word 4 bytes, 1A CF FC 1D
//   length    2 bytes, payload length in bytes, high byte first
//   payload   length bytes of 4 kHz 8-bit mu-law audio
//   tail      4 bytes of 0x00, not counted in length
//
// Everything after the sync word comes out, starting with the 2 length bytes. Whatever reads the
// bytes has to count them, and then use arm to start searching for the next frame
module deframer(clk, reset, arm, bit_valid, rx_bit, data, new_byte, receiving);
	input logic clk, reset;
	input logic arm; // Start searching for a new frame, reset does this too
	input logic bit_valid; // High for one clock when rx_bit is ready
	input logic rx_bit;
	output logic [7:0] data; // Last 8 bits received, newest at the bottom
	output logic new_byte; // Flips when data is a full byte, which stays there until the next bit
	output logic receiving; // High once the sync word has been found
	logic [31:0] sync_word;
	logic [4:0] matched; // How many bits of the sync word have arrived so far
	logic [4:0] fallback; // How many still match if the next bit is wrong
	logic [2:0] count; // Bits of this byte received so far

	assign sync_word = 32'h1ACFFC1D;

	// After a wrong bit, the last few bits can still be the start of the sync word. For example,
	// it starts with 00011, so after 000 another 0 is wrong, but the last three bits are still 000
	always_comb begin
		case (matched)
			4, 9, 13, 14, 15, 16, 17, 18, 19, 20, 21, 28: fallback = 1;
			6, 8, 31: fallback = 2;
			3, 12, 27: fallback = 3;
			25, 26: fallback = 4;
			29: fallback = 6;
			default: fallback = 0;
		endcase
	end

	always_ff @(posedge clk) begin
		if (reset) begin
			data <= 0;
			new_byte <= 0;
			receiving <= 0;
			matched <= 0;
			count <= 0;
		end else if (arm) begin
			receiving <= 0;
			matched <= 0;
			count <= 0;
		end else if (bit_valid) begin
			data <= {data[6:0], rx_bit};
			if (receiving) begin
				count <= count + 3'd1;
				if (count == 7) new_byte <= ~new_byte;
			end else if (rx_bit == sync_word[5'd31 - matched]) begin
				matched <= matched + 5'd1;
				if (matched == 31) receiving <= 1;
			end else
				matched <= fallback;
		end
	end
endmodule
