// Deframer: once armed, waits for the preamble and sync word, reads the 16-bit length,
// then packs the payload bits into bytes and writes them to audio_ram
//
// Frame format, from PC/make_frame.py, each byte sent most significant bit first:
//   preamble  32 bytes of 0xFF
//   sync word 4 bytes, 1A CF FC 1D
//   length    2 bytes, payload length in bytes, high byte first, at most 16383
//   payload   length bytes of 4 kHz 8-bit mu-law audio
//   tail      4 bytes of 0x00, not counted in length
module deframer(clk, reset, arm, bit_valid, rx_bit, wr_addr, wr_data, wr_en, length, done, state, count);
	input logic clk, reset;
	input logic arm; // Start looking for a new frame
	input logic bit_valid; // High for one clock when rx_bit is ready
	input logic rx_bit; // Detected bit from diff_detector
	output logic [13:0] wr_addr; // RAM address of the byte being written
	output logic [7:0] wr_data; // Payload byte to write
	output logic wr_en; // High for one clock to write wr_data to wr_addr
	output logic [13:0] length; // Payload length in bytes, from the frame header
	output logic done; // High once the whole payload has been received
	output logic [1:0] state; // Receiver state, for the status display
	output logic [13:0] count; // Payload bytes received so far

	// IDLE: waiting for arm. HUNT: looking for the sync word. LEN: reading the length.
	// DATA: writing payload bytes. DONE: whole payload is in the RAM
	enum logic [2:0] {IDLE, HUNT, LEN, DATA, DONE} ps, ns;
	logic [30:0] sr; // Last 31 bits received, newest at the bottom
	logic [31:0] next_sr; // sr with rx_bit shifted in
	logic [13:0] new_length; // Payload length, once the 16th bit of the length arrives
	logic [3:0] bitcnt; // Bits of the length or of the current byte received so far
	logic sync_found; // The last 32 bits are the sync word
	logic len_done; // 16th bit of the length is arriving
	logic byte_done; // 8th bit of a payload byte is arriving
	logic last_byte; // The byte being received is the last one

	assign next_sr = {sr, rx_bit};
	assign new_length = next_sr[13:0];
	assign sync_found = (ps == HUNT) & bit_valid & (next_sr == 32'h1ACFFC1D);
	assign len_done = (ps == LEN) & bit_valid & (bitcnt == 4'd15);
	assign byte_done = (ps == DATA) & bit_valid & (bitcnt == 4'd7);
	assign last_byte = (count == length - 14'd1);

	// Each payload byte is written the clock its 8th bit arrives, before done hands the RAM to the player
	assign wr_en = byte_done;
	assign wr_data = next_sr[7:0];
	assign wr_addr = count;
	assign done = (ps == DONE);

	// Next state, arm starts a new search from any state
	always_comb begin
		case (ps)
			IDLE: ns = IDLE;
			HUNT: if (sync_found) ns = LEN;
				else ns = HUNT;
			LEN: if (!len_done) ns = LEN;
				else if (new_length == 0) ns = DONE;
				else ns = DATA;
			DATA: if (byte_done & last_byte) ns = DONE;
				else ns = DATA;
			DONE: ns = DONE;
			default: ns = IDLE;
		endcase
		if (arm) ns = HUNT;
	end

	// State for the status display: 0 idle, 1 searching, 2 receiving, 3 done
	always_comb begin
		case (ps)
			IDLE: state = 2'd0;
			HUNT, LEN: state = 2'd1;
			DATA: state = 2'd2;
			default: state = 2'd3;
		endcase
	end

	always_ff @(posedge clk) begin
		if (reset) begin
			ps <= IDLE;
			sr <= 0;
			bitcnt <= 0;
			length <= 0;
			count <= 0;
		end else begin
			ps <= ns;
			if (arm) begin
				sr <= 0;
				length <= 0;
				count <= 0;
			end else if (bit_valid)
				sr <= next_sr[30:0];
			if (ns != ps || byte_done)
				bitcnt <= 0;
			else if (bit_valid)
				bitcnt <= bitcnt + 4'd1;
			if (len_done)
				length <= new_length;
			if (byte_done)
				count <= count + 14'd1;
		end
	end
endmodule
