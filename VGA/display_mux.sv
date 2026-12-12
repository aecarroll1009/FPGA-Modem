// Display mux: picks which signal gets plotted on the VGA screen
// 0 = input waveform, 1 = symbols before detection, 2 = detector output
// Scales up the det_i/det_q values to make them noticeable on the display
module display_mux(sel, pre_valid, pre_i, sym_valid, sym_i, sym_q, det_valid, det_i, det_q,
	plot_valid, plot_i, plot_q, plot_mode, scale_det);
	input logic [1:0] sel; // Which view to show
	input logic pre_valid; // High for one clock when pre_i is ready
	input logic signed [15:0] pre_i; // Mic In sample going into rx_top (y value amp vs time)
	input logic sym_valid; // High for one clock when sym_i and sym_q are ready
	input logic signed [16:0] sym_i, sym_q; // One IQ sample per symbol (x, y)
	input logic det_valid; // High for one clock when det_i and det_q are ready
	input logic signed [16:0] det_i, det_q; // Detector output (x, y)
	output logic plot_valid; // High for one clock when plot_i and plot_q are ready
	output logic signed [16:0] plot_i, plot_q; // Point to plot
	output logic plot_mode; // 0 = scope (plot_i against time), 1 = I/Q (plot_q against plot_i)
	output logic scale_det; // Takes the switch value to scale even further in x-axis in plotter module
	logic signed [18:0] scaled_i, scaled_q; // 19-bits to account for the possible multiplication number it could be after multipying by 4
	logic signed [16:0] zoom_i, zoom_q; // 17-bits to pass through plot_i and plot_q. Value multiplied by 4 and clamped to max values

	// Multiply in a wider signed signal, doesn't exceed the bit to decimal amount
	assign scaled_i = det_i * 4;
	assign scaled_q = det_q * 4;
	assign zoom_i = (scaled_i > 65535) ? 65535 :
		(scaled_i < -65536) ? -65536 : scaled_i[16:0];
	assign zoom_q = (scaled_q > 65535) ? 65535 :
		(scaled_q < -65536) ? -65536 : scaled_q[16:0];

	assign scale_det = (sel == 2'b10);

	assign plot_valid = (sel == 2'b00) ? pre_valid : ((sel == 2'b01) ? sym_valid : det_valid);
	assign plot_i = (sel == 2'b00) ? pre_i : ((sel == 2'b01) ? sym_i :
		((sel == 2'b10) ? zoom_i : det_i));
	assign plot_q = (sel == 2'b00) ? 0 : ((sel == 2'b01) ? sym_q :
		((sel == 2'b10) ? zoom_q : det_q));
	assign plot_mode = (sel == 2'b01 || sel == 2'b10) ? 1 : 0;
endmodule
