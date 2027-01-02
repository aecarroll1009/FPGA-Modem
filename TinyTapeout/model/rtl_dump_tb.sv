`timescale 1ns/1ps

// Runs samples from a file through the receive chain and writes out every stage for check_rtl.py
module rtl_dump_tb;
	logic clk = 0, reset = 1, arm = 0, in_valid = 0;
	logic in_ready, rx_valid, sym_valid, bit_valid, rx_bit, wr_en, done;
	logic signed [15:0] sample = 0;
	logic signed [16:0] iq_i, iq_q, sym_i, sym_q;
	logic [7:0] wr_data;
	integer fin, fout, value;
	string in_name, out_name;

	rx_top rx (.clk, .reset, .phase_inc(24'h391111), .in_valid, .in_ready, .adc_i(sample), .adc_q(16'sd0),
		.out_valid(rx_valid), .iq_i, .iq_q);
	symbol_timing st (.clk, .reset, .in_valid(rx_valid), .in_i(iq_i), .in_q(iq_q), .sym_valid, .sym_i, .sym_q);
	diff_detector det (.clk, .reset, .sym_valid, .sym_i, .sym_q, .bit_valid, .rx_bit, .det_valid(), .det_i(), .det_q());
	deframer defr (.clk, .reset, .arm, .bit_valid, .rx_bit, .wr_addr(), .wr_data, .wr_en, .length(), .done, .state(), .count());

	always #5 clk = ~clk;

	always @(posedge clk) if (!reset) begin
		if (rx.mix_valid) $fdisplay(fout, "mix %0d %0d", rx.mix_i, rx.mix_q);
		if (rx_valid) $fdisplay(fout, "iq %0d %0d", iq_i, iq_q);
		if (sym_valid) $fdisplay(fout, "sym %0d %0d", sym_i, sym_q);
		if (bit_valid) $fdisplay(fout, "bit %0d 0", rx_bit);
		if (wr_en) $fdisplay(fout, "byte %0d 0", wr_data);
	end

	initial begin
		if (!$value$plusargs("in=%s", in_name) || !$value$plusargs("out=%s", out_name)) $fatal(1, "needs +in and +out");
		fin = $fopen(in_name, "r");
		fout = $fopen(out_name, "w");
		repeat (2) @(negedge clk);
		reset = 0;
		arm = 1;
		@(negedge clk) arm = 0;
		while ($fscanf(fin, "%d", value) == 1) begin
			while (!in_ready) @(negedge clk);
			sample = value;
			in_valid = 1;
			@(negedge clk) in_valid = 0;
		end
		repeat (40) @(negedge clk);
		$fclose(fout);
		$finish;
	end
endmodule
