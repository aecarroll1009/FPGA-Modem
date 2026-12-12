`timescale 1ns/1ps

// RAM port mux testbench: checks who controls the RAM for each value of sel
module ram_port_mux_tb;
	logic sel = 0, wr_en = 1, wren;
	logic [13:0] wr_addr = 14'h0123, rd_addr = 14'h3ABC, address;
	logic [7:0] wr_data = 8'hA5, data;

	ram_port_mux dut (.*);

	initial begin
		// deframer is writing
		#10;
		if (address !== 14'h0123) $fatal(1, "deframer: expected address=0123, got %h", address);
		if (data !== 8'hA5) $fatal(1, "deframer: expected data=A5, got %h", data);
		if (wren !== 1) $fatal(1, "deframer: expected wren=1, got %b", wren);

		// deframer is waiting
		wr_en = 0;
		#10;
		if (wren !== 0) $fatal(1, "deframer waiting: expected wren=0, got %b", wren);

		// audio player has the RAM, so nothing can be written
		sel = 1; wr_en = 1;
		#10;
		if (address !== 14'h3ABC) $fatal(1, "player: expected address=3ABC, got %h", address);
		if (wren !== 0) $fatal(1, "player: expected wren=0, got %b", wren);

		$display("PASS: ram_port_mux");
		$finish;
	end
endmodule
