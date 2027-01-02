`timescale 1ns/1ps

// Top level testbench: only uses the chip's pins, like the microcontroller on the demo board will.
// Sends whole frames as audio samples and reads the decoded bytes back
module tt_um_aecarroll1009_modem_tb;
	logic clk = 0, rst_n = 0, ena = 1;
	logic [7:0] ui_in = 0, uio_in = 0;
	logic [7:0] uo_out, uio_out, uio_oe;

	tt_um_aecarroll1009_modem dut (.*);

	always #5 clk = ~clk;

	logic new_output, last_bit;
	logic [1:0] state;
	assign new_output = uio_out[4];
	assign last_bit = uio_out[5];
	assign state = uio_out[7:6];

	// Read uo_out a little after every flip of new_output
	logic signed [7:0] got [0:63];
	int reads = 0;
	always @(new_output)
		if (rst_n) begin
			#20;
			got[reads % 64] = uo_out;
			reads = reads + 1;
		end

	// 32 preamble bytes, sync word, length of 5, 5 payload bytes, 4 tail bytes
	logic [375:0] frame = {{32{8'hFF}}, 32'h1ACFFC1D, 16'd5, 40'hDE00FF5A81, 32'd0};
	logic [39:0] payload = 40'hDE00FF5A81;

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
	real amp = 100.0;
	task send_frame(input real freq);
		for (int k = 375; k >= 0; k--) begin
			if (frame[k]) amp = -amp;
			repeat (32) send_sample(freq, amp);
		end
	endtask

	// Checks that the payload came out and nothing else
	task check_payload(input string name);
		if (reads !== 5) $fatal(1, "%s: expected 5 bytes, got %0d", name, reads);
		for (int k = 0; k < 5; k++)
			if (got[k] !== $signed(payload[39 - 8 * k -: 8]))
				$fatal(1, "%s: byte %0d: expected %h, got %h", name, k, payload[39 - 8 * k -: 8], got[k]);
		if (state !== 3) $fatal(1, "%s: expected state=3, got %0d", name, state);
	endtask

	int size, view_i, view_q;

	initial begin
		repeat (5) @(posedge clk);
		#2 rst_n = 1;
		repeat (10) @(posedge clk);
		if (uio_oe !== 8'hF0) $fatal(1, "expected uio_oe=F0, got %h", uio_oe);
		if (state !== 1) $fatal(1, "reset: expected it to be searching, got state=%0d", state);

		// a frame with no setup, starting half a symbol late, the case the FPGA version can lose
		repeat (16) send_sample(10700.0, amp);
		send_frame(10700.0);
		check_payload("first frame");

		// start again with the carrier moved to 9 kHz, which is 300000 in hex
		write(1, 8'h00);
		write(2, 8'h00);
		write(3, 8'h30);
		write(4, 8'b00000001);
		if (state !== 1) $fatal(1, "restart: expected state=1, got %0d", state);
		reads = 0;
		send_frame(9000.0);
		check_payload("9 kHz frame");

		// test mode: send the bits straight to the deframer, with no audio
		write(4, 8'b00001001);
		reads = 0;
		for (int k = 375; k >= 0; k--) begin
			write(5, frame[k]);
			if (last_bit !== frame[k]) $fatal(1, "test mode: expected last_bit=%b, got %b", frame[k], last_bit);
		end
		check_payload("test mode");

		// symbol I and then Q on the output pins, from a plain carrier
		write(4, 8'b00000010);
		repeat (640) send_sample(9000.0, 100.0);
		view_i = $signed(uo_out);
		reads = 0;
		repeat (320) send_sample(9000.0, 100.0);
		if (reads !== 10) $fatal(1, "symbol view: expected 10 symbols, got %0d", reads);
		write(4, 8'b00000100);
		view_q = $signed(uo_out);

		// 100 * 8 * 1.647 / 2 / 16 is 41
		size = view_i * view_i + view_q * view_q;
		if (size < 38 * 38 || size > 44 * 44) $fatal(1, "symbol view: expected a size of 41, got I=%0d Q=%0d", view_i, view_q);

		$display("PASS: tt_um_aecarroll1009_modem");
		$finish;
	end
endmodule
