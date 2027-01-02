`timescale 1ns/1ps

// Sends samples from a file into the chip's pins and writes out every stage for check_rtl.py
module rtl_dump_tb;
	logic clk = 0, rst_n = 0, ena = 1;
	logic [7:0] ui_in = 0, uio_in = 0;
	logic [7:0] uo_out, uio_out, uio_oe;
	integer fin, fout, value;
	string in_name, out_name;

	tt_um_aecarroll1009_modem dut (.*);

	always #5 clk = ~clk;

	always @(posedge clk) if (rst_n) begin
		if (dut.avg_valid) $fdisplay(fout, "avg %0d %0d", dut.avg_i, dut.avg_q);
		if (dut.det_valid) $fdisplay(fout, "bit %0d 0", dut.det_bit);
	end

	// uio_out[4] flips for every byte
	always @(uio_out[4]) if (rst_n) $fdisplay(fout, "byte %0d 0", uo_out);

	initial begin
		if (!$value$plusargs("in=%s", in_name)) $fatal(1, "needs +in");
		if (!$value$plusargs("out=%s", out_name)) $fatal(1, "needs +out");
		fin = $fopen(in_name, "r");
		fout = $fopen(out_name, "w");
		repeat (5) @(negedge clk);
		rst_n = 1;
		repeat (10) @(negedge clk);

		// One sample every 16 clocks
		while ($fscanf(fin, "%d", value) == 1) begin
			ui_in = value;
			uio_in[0] = 1;
			repeat (8) @(negedge clk);
			uio_in[0] = 0;
			repeat (8) @(negedge clk);
		end
		repeat (100) @(negedge clk);
		$fclose(fout);
		$finish;
	end
endmodule
