`timescale 1ns/1ps

// Audio player testbench: plays 3 bytes and checks that each one is decoded and written 12 times
module audio_player_tb;
	logic clk = 0, reset = 1, play = 0, write_ready = 1;
	logic [13:0] length = 3, rd_addr;
	logic [7:0] rd_data;
	logic write;
	logic signed [23:0] writedata_left, writedata_right;

	audio_player dut (.*);

	always #5 clk = ~clk;

	// Pretend RAM with 3 u-law bytes, the biggest positive, zero, and the biggest negative
	logic [7:0] ram [0:2] = '{8'h80, 8'hFF, 8'h00};
	int expected [0:2] = '{32124, 0, -32124};
	always @(posedge clk) rd_data <= ram[rd_addr];

	// Every time the player writes, check the sample
	int writes = 0;
	logic last_write = 0;
	always @(posedge clk) begin
		if (write) begin
			if (!write_ready) $fatal(1, "wrote while the codec was not ready");
			if (last_write) $fatal(1, "wrote two clocks in a row");
			if (writes >= 36) $fatal(1, "wrote more than 36 times");
			if (writedata_left !== expected[writes / 12] * 256)
				$fatal(1, "write %0d: expected %0d, got %0d", writes, expected[writes / 12] * 256, writedata_left);
			if (writedata_right !== writedata_left) $fatal(1, "write %0d: left and right are different", writes);
			writes = writes + 1;
		end
		last_write = write;
	end

	initial begin
		repeat (1000) @(posedge clk);
		$fatal(1, "TIMEOUT before the test finished");
	end

	initial begin
		// silent until play
		repeat (2) @(posedge clk);
		@(negedge clk) reset = 0;
		repeat (20) @(negedge clk);
		if (writes !== 0) $fatal(1, "wrote before play was pressed");

		// a length of 0 plays nothing
		length = 0; play = 1;
		@(negedge clk) play = 0;
		repeat (20) @(negedge clk);
		if (writes !== 0) $fatal(1, "wrote with a length of 0");

		// play all 3 bytes, 12 writes each
		length = 3; play = 1;
		@(negedge clk) play = 0;
		repeat (30) @(negedge clk);

		// pause while the codec is full
		write_ready = 0;
		repeat (20) @(negedge clk);
		write_ready = 1;
		repeat (100) @(negedge clk);
		if (writes !== 36) $fatal(1, "expected 36 writes, got %0d", writes);

		// play again, then press play partway through to start over
		writes = 0; play = 1;
		@(negedge clk) play = 0;
		repeat (40) @(negedge clk);
		writes = 0; play = 1;
		@(negedge clk) play = 0; writes = 0;
		repeat (150) @(negedge clk);
		if (writes !== 36) $fatal(1, "start over: expected 36 writes, got %0d", writes);

		$display("PASS: audio_player");
		$finish;
	end
endmodule
