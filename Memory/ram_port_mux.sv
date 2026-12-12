// RAM port mux: audio_ram has one port, so the deframer drives it while receiving
// and the audio player reads from it once the frame is done
module ram_port_mux(sel, wr_addr, wr_data, wr_en, rd_addr, address, data, wren);
	input logic sel; // 0 = deframer writes, 1 = audio player reads
	input logic [13:0] wr_addr; // Deframer write address
	input logic [7:0] wr_data; // Deframer write data
	input logic wr_en; // Deframer write enable
	input logic [13:0] rd_addr; // Audio player read address
	output logic [13:0] address; // To audio_ram
	output logic [7:0] data; // To audio_ram
	output logic wren; // To audio_ram

	// The audio player only reads the RAM, so the RAM is never written while sel = 1
	assign address = sel ? rd_addr : wr_addr;
	assign data = wr_data;
	assign wren = sel ? 1'b0 : wr_en;
endmodule
