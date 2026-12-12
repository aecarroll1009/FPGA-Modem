// Pulses count_move high for one clock every 12,500,001 clocks, holding each scope trace for 1/4 second
module counter (count_move, reset, clk, start_counter, stop_drawing);
	input logic reset, clk, start_counter;
	output logic count_move, stop_drawing;
	int count = 12500000;
	logic [25:0] counter; // 26-bits to hold all values of count
	// The plotter releases start_counter after seeing count_move.
	assign stop_drawing = start_counter && !count_move;

	always_ff @(posedge clk) begin
		if (reset || !start_counter || count_move) begin
			counter <= '0;
			count_move <= 0;
		end
		else if (counter == count) begin
			count_move <= 1;
			counter <= 0;
		end
		else if (start_counter)begin
			counter <= counter + 1;
			count_move <= 0;
		end
		else begin
			count_move <= 0;
		end
	end
endmodule
			
