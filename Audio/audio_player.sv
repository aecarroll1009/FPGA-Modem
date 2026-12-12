// Audio player: reads the received u-law bytes from audio_ram, expands each to 24-bit PCM,
// and holds each sample for 12 codec samples to play 4 kHz audio at 48 kHz out Line Out
module audio_player(clk, reset, play, length, rd_addr, rd_data,
	write_ready, write, writedata_left, writedata_right);
	input logic clk, reset;
	input logic play; // Start playing from the first byte, nothing plays until this is pressed
	input logic [13:0] length; // Number of bytes to play
	output logic [13:0] rd_addr; // RAM address of the byte being played
	input logic [7:0] rd_data; // u-law byte from audio_ram
	input logic write_ready; // Codec can take a Line Out sample
	output logic write; // Sends writedata to the codec
	output logic signed [23:0] writedata_left, writedata_right; // Line Out sample, same on both channels

	// IDLE: silent. FETCH: RAM reads rd_addr. LOAD: rd_data is ready to decode. PLAY: write the sample 12 times
	enum logic [1:0] {IDLE, FETCH, LOAD, PLAY} ps, ns;
	logic last_write; // Writing the sample for the 12th time
	logic last_byte; // Playing the last byte of the payload
	logic [3:0] rep; // Times the current sample has been written, 0 to 11
	logic wrote; // Wrote last clock, write_ready takes 1 clock to catch up
	logic [7:0] u; // rd_data with its bits flipped, u-law stores them inverted
	logic [15:0] mag; // Size of the decoded sample
	logic signed [15:0] decoded; // rd_data as a 16-bit sample
	logic signed [15:0] sample; // Sample being written

	// u-law to 16 bits
	assign u = ~rd_data;
	assign mag = ((({12'd0, u[3:0]} << 3) + 16'd132) << u[6:4]) - 16'd132;
	assign decoded = u[7] ? -$signed(mag) : $signed(mag);

	// The codec's FIFO breaks if written while full, so skip a clock after each write
	assign write = (ps == PLAY) & write_ready & ~wrote;
	assign writedata_left = {sample, 8'd0};
	assign writedata_right = {sample, 8'd0};

	assign last_write = write & (rep == 4'd11);
	assign last_byte = (rd_addr == length - 14'd1);

	// Next state, play starts over from the first byte
	always_comb begin
		case (ps)
			IDLE: ns = IDLE;
			FETCH: ns = LOAD;
			LOAD: ns = PLAY;
			PLAY: if (last_write) ns = last_byte ? IDLE : FETCH;
				else ns = PLAY;
			default: ns = IDLE;
		endcase
		if (play) ns = (length != 0) ? FETCH : IDLE;
	end

	always_ff @(posedge clk) begin
		if (reset) begin
			ps <= IDLE;
			rd_addr <= 0;
			rep <= 0;
			wrote <= 0;
			sample <= 0;
		end else begin
			ps <= ns;
			wrote <= write;
			if (ps == LOAD)
				sample <= decoded;
			if (play) begin
				rd_addr <= 0;
				rep <= 0;
			end 
			else if (last_write) begin
				rep <= 0;
				if (!last_byte) rd_addr <= rd_addr + 14'd1;
			end
			else if (write)
				rep <= rep + 4'd1;
		end
	end
endmodule
