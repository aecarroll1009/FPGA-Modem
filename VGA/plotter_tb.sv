// Plotter testbench: draws scope waveforms and I/Q points on the VGA display.
`timescale 1ns/1ps

module plotter_tb();
    logic clk, reset, clear, start, scale_det;
    logic plot_valid, plot_mode;
    logic signed [16:0] plot_i, plot_q;
    logic signed [10:0] x, y;
    logic pixel_color, pixel_write;

    plotter dut (.*);
    parameter T = 20;

    initial begin
        clk <= 0;
        forever #(T/2) clk <= ~clk;
    end

    initial begin
        // Shorten the automatic refresh delay for this simulation.
        force dut.fourthSecond.count = 600;

        @(posedge clk) reset <= 1; clear <= 0; start <= 0; scale_det <= 0;
                       plot_mode <= 0; plot_valid <= 0; plot_i <= 0; plot_q <= 0;
        @(posedge clk) reset <= 0;
        repeat (307205) @(posedge clk); // Wait for the full-screen reset clear.

        // Draw the axes and the first flat segment at the center.
        @(posedge clk) start <= 1;
        @(posedge clk) start <= 0;
        repeat (1200) @(posedge clk);

        // Change the amplitude with valid low. No scope segment should start.
        @(posedge clk) plot_i <= 32767;
        repeat (20) @(posedge clk);

        // In-bounds waveform with positive, negative, and zero amplitudes.
        @(posedge clk) plot_i <= 4096; plot_valid <= 1;  // Y = 256
        @(posedge clk) plot_valid <= 0;
        repeat (40) @(posedge clk);

        @(posedge clk) plot_i <= -4096; plot_valid <= 1; // Y = 224
        @(posedge clk) plot_valid <= 0;
        repeat (50) @(posedge clk);

        @(posedge clk) plot_i <= 0; plot_valid <= 1;         // Y = 240
        @(posedge clk) plot_valid <= 0;
        repeat (40) @(posedge clk);

        // Exact bottom edge, then one scaled unit beyond it. Both give Y = 479.
        @(posedge clk) plot_i <= 61184; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (260) @(posedge clk);

        @(posedge clk) plot_i <= 61440; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (20) @(posedge clk);

        // Exact top edge, then one scaled unit beyond it. Both give Y = 0.
        @(posedge clk) plot_i <= -61440; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (500) @(posedge clk);

        @(posedge clk) plot_i <= -61696; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (20) @(posedge clk);

        // Largest and smallest signed inputs clip to opposite edges.
        @(posedge clk) plot_i <= 65535; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (500) @(posedge clk);

        @(posedge clk) plot_i <= -65536; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (500) @(posedge clk);

        // Return to center, then finish the first waveform at X = 639.
        @(posedge clk) plot_i <= 0; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (260) @(posedge clk);

        repeat (69) begin
            @(posedge clk) plot_i <= 0; plot_valid <= 1;
            @(posedge clk) plot_valid <= 0;
            repeat (20) @(posedge clk);
        end

        // Extra sample during the hold at X = 639.
        @(posedge clk) plot_i <= 8192; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (700) @(posedge clk);

        // Sample during automatic clear, then wait for the sweep to finish.
        @(posedge clk) plot_i <= 32767; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (307000) @(posedge clk);

        // Second waveform starts at the left edge with different amplitudes.
        @(posedge clk) plot_i <= -2048; plot_valid <= 1; // Y = 232
        @(posedge clk) plot_valid <= 0;
        repeat (30) @(posedge clk);

        @(posedge clk) plot_i <= 2048; plot_valid <= 1;  // Y = 248
        @(posedge clk) plot_valid <= 0;
        repeat (40) @(posedge clk);

        @(posedge clk) plot_i <= 2048; plot_valid <= 1;  // Flat segment
        @(posedge clk) plot_valid <= 0;
        repeat (20) @(posedge clk);

        // Switch to I/Q mode. I moves X and Q moves Y.
        @(posedge clk) plot_mode <= 1; plot_i <= 0; plot_q <= 0;
        @(posedge clk) plot_valid <= 1;                                      // (320, 240)
        @(posedge clk) plot_i <= 2560; plot_q <= -5120;            // (330, 220)
        @(posedge clk) plot_i <= -2560; plot_q <= 5120;            // (310, 260)
        @(posedge clk) plot_i <= 4096; plot_q <= 4096; plot_valid <= 0;
        repeat (10) @(posedge clk); // No pixel during the valid gap.

        // Signed quantization, then exact and clipped Q edges.
        @(posedge clk) plot_i <= 255; plot_q <= -1; plot_valid <= 1; // (320, 239)
        @(posedge clk) plot_i <= 0; plot_q <= -61440;                    // (320, 0)
        @(posedge clk) plot_q <= -61696;                                 // (320, 0)
        @(posedge clk) plot_q <= 61184;                                  // (320, 479)
        @(posedge clk) plot_q <= 61440;                                  // (320, 479)

        // Signed extrema in both channels.
        @(posedge clk) plot_i <= -65536; plot_q <= 65535;            // (64, 479)
        @(posedge clk) plot_i <= 65535; plot_q <= -65536;             // (575, 0)

        // Toggle scale_det with a fixed point.
        @(posedge clk) plot_i <= 2560; plot_q <= -5120;             // (330, 220)
        @(posedge clk) scale_det <= 1;
        @(posedge clk) scale_det <= 0; plot_valid <= 0;

        // Manual clear while I/Q samples are valid. The point resumes after clear.
        @(posedge clk) clear <= 1; plot_valid <= 1;
        @(posedge clk) clear <= 0;
        repeat (307000) @(posedge clk);

        // Return to scope mode and draw from the last scope endpoint.
        @(posedge clk) plot_mode <= 0; plot_valid <= 0;
        @(posedge clk) plot_i <= 0; plot_valid <= 1;
        @(posedge clk) plot_valid <= 0;
        repeat (40) @(posedge clk);

        release dut.fourthSecond.count;
        $stop();
    end
endmodule
