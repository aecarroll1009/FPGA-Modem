// Display mux testbench: exercises source selection, valid routing, and detector scaling.
`timescale 1ns/1ps

module display_mux_tb();
    logic clk;
    logic [1:0] sel;
    logic pre_valid, sym_valid, det_valid;
    logic signed [15:0] pre_i;
    logic signed [16:0] sym_i, sym_q, det_i, det_q;
    logic plot_valid, plot_mode, scale_det;
    logic signed [16:0] plot_i, plot_q;

    display_mux dut (.*);
    parameter T = 20;

    initial begin
        clk <= 0;
        forever #(T/2) clk <= ~clk;
    end

    initial begin
        // Scope mode sign-extends the waveform sample and sets Q to zero.
        @(posedge clk) sel <= 2'b00; pre_i <= -32768;
                       sym_i <= -45000; sym_q <= 54000;
                       det_i <= 1200; det_q <= -2300;
                       pre_valid <= 1; sym_valid <= 0; det_valid <= 0;
        @(posedge clk) pre_i <= 32767; pre_valid <= 0; sym_valid <= 1; det_valid <= 1;

        // Symbol mode passes both signed channels through at full width.
        @(posedge clk) sel <= 2'b01; det_valid <= 0;
        @(posedge clk) sym_i <= 65535; sym_q <= -65536;
                       pre_valid <= 1; sym_valid <= 0; det_valid <= 1;

        // Detector mode multiplies I and Q by four.
        @(posedge clk) sel <= 2'b10; pre_valid <= 0;
        @(posedge clk) det_i <= 0; det_q <= 0;
                       pre_valid <= 1; sym_valid <= 1; det_valid <= 0;

        // Check the last in-range inputs and the first inputs that clip.
        @(posedge clk) det_valid <= 1; det_i <= 16383; det_q <= -16384;
        @(posedge clk) det_i <= 16384; det_q <= -16385;

        // Each channel clamps independently and supports either polarity.
        @(posedge clk) det_i <= -65536; det_q <= 25;
        @(posedge clk) det_i <= -25; det_q <= 65535;

        // The fourth select code passes through detector data and valid in scope mode.
        @(posedge clk) sel <= 2'b11; pre_valid <= 0; sym_valid <= 0;
        @(posedge clk) det_i <= 65535; det_q <= -65536;
                       pre_valid <= 1; sym_valid <= 1; det_valid <= 0;

        @(posedge clk);
        $stop();
    end
endmodule
