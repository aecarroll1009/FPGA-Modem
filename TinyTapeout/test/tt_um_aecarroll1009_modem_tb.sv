`timescale 1ns/1ps

// Top level testbench: only uses the chip's pins, like the microcontroller on the demo board will.
// Sends whole frames as audio samples and reads the decoded bytes back
module tt_um_aecarroll1009_modem_tb;
	logic clk = 0, rst_n = 0, ena = 1;
	logic [7:0] ui_in = 0, uio_in = 0;
	logic [7:0] uo_out, uio_out, uio_oe;

	tt_um_aecarroll1009_modem dut (.*);

	always #5 clk = ~clk;

	logic new_byte, last_bit, new_bit, receiving;
	assign new_byte = uio_out[4];
	assign last_bit = uio_out[5];
	assign new_bit = uio_out[6];
	assign receiving = uio_out[7];

	// Read uo_out a little after every flip of new_byte
	logic [7:0] got [0:63];
	int bytes = 0, bits = 0;
	always @(new_byte)
		if (rst_n) begin
			#20;
			got[bytes % 64] = uo_out;
			bytes = bytes + 1;
		end
	always @(new_bit)
		if (rst_n) bits = bits + 1;

	// 32 preamble bytes, sync word, length of 5, 5 payload bytes, 4 tail bytes
	logic [375:0] frame = {{32{8'hFF}}, 32'h1ACFFC1D, 16'd5, 40'hDE00FF5A81, 32'd0};
	logic [55:0] expected = {16'd5, 40'hDE00FF5A81};

	// One write takes 16 clocks, which is 768 kHz for 48000 samples per second
	task write(input int addr, input int data);
		#3;
		ui_in = data;
		uio_in[3:1] = addr;
		#10 uio_in[0] = 1;
		#60 uio_in[0] = 0;
		#87;
	endtask

	real pi = 3.14159265;
	int n = 0; // Counts samples, so the carrier never jumps
	task send_sample(input real freq, input real amp);
		write(0, $rtoi(amp * $cos(2.0 * pi * freq * n / 48000.0)));
		n = n + 1;
	endtask

	// Sends the frame, 32 samples per bit, flipping the phase for every 1
	real amp = 60.0;
	task send_frame(input real freq);
		for (int k = 375; k >= 0; k--) begin
			if (frame[k]) amp = -amp;
			repeat (32) send_sample(freq, amp);
		end
	endtask

	// Checks the length and payload. Part of the tail comes out after them
	task check_bytes(input string name);
		if (receiving !== 1) $fatal(1, "%s: sync word not found", name);
		if (bytes < 7) $fatal(1, "%s: expected at least 7 bytes, got %0d", name, bytes);
		for (int k = 0; k < 7; k++)
			if (got[k] !== expected[55 - 8 * k -: 8])
				$fatal(1, "%s: byte %0d: expected %h, got %h", name, k, expected[55 - 8 * k -: 8], got[k]);
	endtask

	int size, view_i, view_q;

	initial begin
		repeat (5) @(posedge clk);
		#2 rst_n = 1;
		repeat (10) @(posedge clk);
		if (uio_oe !== 8'hF0) $fatal(1, "expected uio_oe=F0, got %h", uio_oe);
		if (receiving !== 0) $fatal(1, "reset: expected receiving=0, got %b", receiving);

		// a frame with no setup, starting half a symbol late, the case the FPGA version can lose
		repeat (16) send_sample(10700.0, amp);
		send_frame(10700.0);
		check_bytes("first frame");

		// start again with the carrier moved to 9 kHz, which is 300 in hex
		write(1, 8'h00);
		write(2, 8'h03);
		write(3, 8'b00000001);
		if (receiving !== 0) $fatal(1, "restart: expected receiving=0, got %b", receiving);
		bytes = 0;
		send_frame(9000.0);
		check_bytes("9 kHz frame");

		// test mode: send the bits straight to the deframer, with no audio
		write(3, 8'b00000011);
		bytes = 0;
		bits = 0;
		for (int k = 375; k >= 0; k--) begin
			write(4, frame[k]);
			if (last_bit !== frame[k]) $fatal(1, "test mode: expected last_bit=%b, got %b", frame[k], last_bit);
		end
		check_bytes("test mode");
		if (bits !== 376) $fatal(1, "test mode: expected new_bit to flip 376 times, got %0d", bits);

		// last symbol's I and Q on the output pins, from a plain carrier
		write(3, 8'b00000000);
		bits = 0;
		repeat (640) send_sample(9000.0, 100.0);
		if (bits < 19 || bits > 21) $fatal(1, "symbols: expected about 20 bits, got %0d", bits);
		uio_in[3:1] = 6;
		#20 view_i = $signed(uo_out);
		uio_in[3:1] = 7;
		#20 view_q = $signed(uo_out);

		// 32 samples of 100, times 2 for the mixer's scale, times about 0.54 for the rough wave, over 64
		size = view_i * view_i + view_q * view_q;
		if (size < 48 * 48 || size > 58 * 58) $fatal(1, "symbol view: expected a size of 54, got I=%0d Q=%0d", view_i, view_q);

		$display("PASS: tt_um_aecarroll1009_modem");
		$finish;
	end
endmodule
