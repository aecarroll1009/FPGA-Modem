// Used to prevent multiple detections of the same instance
module userInput (clk, reset, button, pressed);
	output logic pressed;
	input logic button;
	input logic clk, reset;
	logic prev;
	always_ff @(posedge clk) begin
		if (reset)
			prev <= 0;
		else
			prev <= button;
	end // Closes always_ff
	assign pressed = button & ~prev;
endmodule // userInput
