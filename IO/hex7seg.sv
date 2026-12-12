// Seven-segment decoder for the DE1-SoC's HEX displays.
// Segments are active low, so blank is all ones (7'b1111111).
// Bit order is {g, f, e, d, c, b, a}, matching the board's HEXn[6:0].
// value 0-F shows that hex digit, 16-21 show the letters L r H n o u for spelling words.

`timescale 1ns/1ps

module hex7seg (
    input  logic [4:0] value,
    input  logic       blank,
    output logic [6:0] seg
);

    always_comb begin
        if (blank) begin
            seg = 7'b111_1111;
        end else begin
            case (value)
                5'h00: seg = 7'b100_0000;
                5'h01: seg = 7'b111_1001;
                5'h02: seg = 7'b010_0100;
                5'h03: seg = 7'b011_0000;
                5'h04: seg = 7'b001_1001;
                5'h05: seg = 7'b001_0010;
                5'h06: seg = 7'b000_0010;
                5'h07: seg = 7'b111_1000;
                5'h08: seg = 7'b000_0000;
                5'h09: seg = 7'b001_0000;
                5'h0A: seg = 7'b000_1000;
                5'h0B: seg = 7'b000_0011;
                5'h0C: seg = 7'b100_0110;
                5'h0D: seg = 7'b010_0001;
                5'h0E: seg = 7'b000_0110;
                5'h0F: seg = 7'b000_1110;
                5'd16: seg = 7'b100_0111;  // L
                5'd17: seg = 7'b010_1111;  // r
                5'd18: seg = 7'b000_1001;  // H
                5'd19: seg = 7'b010_1011;  // n
                5'd20: seg = 7'b010_0011;  // o
                5'd21: seg = 7'b110_0011;  // u
                default: seg = 7'b111_1111;
            endcase
        end
    end

endmodule
