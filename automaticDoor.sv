module automaticDoor (
	input  logic clk,
	input  logic rst_n,
	input  logic echo,

	output logic trig,
	output logic doorOpen
);

logic distanceClose;

// counter for how long door stays open after last detection
logic [31:0] hold_count;

// use small value for simulation, larger value for real FPGA
localparam logic [31:0] HOLD_TIME = 32'd10;

// distance sensor instance
distanceSensor dist_sensor_inst (
	.clk          (clk),
	.rst_n        (rst_n),
	.echo         (echo),
	.trig         (trig),
	.distanceClose(distanceClose)
);

typedef enum logic [1:0] {
	IDLE   = 2'b00,
	OPEN   = 2'b01,
	CLOSING = 2'b10,
	CLOSED = 2'b11
} state_t;

state_t current_state, next_state;


// sequential logic
always_ff @(posedge clk or negedge rst_n) begin
	if(!rst_n) begin
		current_state <= IDLE;
		hold_count <= 32'd0;
	end
	else begin
		current_state <= next_state;

		case(current_state)

			OPEN: begin
				// while open, reset counter every time something is detected
				if(distanceClose)
					hold_count <= 32'd0;
				else if(hold_count < HOLD_TIME)
					hold_count <= hold_count + 32'd1;
				else
					hold_count <= hold_count;
			end

			default: begin
				// counter only matters in OPEN state
				hold_count <= 32'd0;
			end

		endcase
	end
end


// next-state logic
always_comb begin
	next_state = current_state;

	case(current_state)

		IDLE: begin
			// IDLE state: initialize system and move to CLOSED
			next_state = CLOSED;
		end

		CLOSED: begin
			// CLOSED state: constantly poll distance sensor
			// if something is close, open the door instantly
			if(distanceClose)
				next_state = OPEN;
			else
				next_state = CLOSED;
		end

		OPEN: begin
			// OPEN state: keep door open for HOLD_TIME cycles
			// if distanceClose goes high, hold_count resets in sequential logic
			if(hold_count >= HOLD_TIME && !distanceClose)
				next_state = CLOSING;
			else
				next_state = OPEN;
		end

		CLOSING: begin
			// CLOSING state: if something appears, stop closing and reopen
			// otherwise, because door is instant, finish closing immediately
			if(distanceClose)
				next_state = OPEN;
			else
				next_state = CLOSED;
		end

		default: begin
			next_state = IDLE;
		end

	endcase
end


// output logic
always_comb begin
	doorOpen = 1'b0;

	case(current_state)

		IDLE: begin
			// IDLE state: door is not open yet
			doorOpen = 1'b0;
		end

		CLOSED: begin
			// CLOSED state: door is closed
			doorOpen = 1'b0;
		end

		OPEN: begin
			// OPEN state: door is open
			doorOpen = 1'b1;
		end

		CLOSING: begin
			// CLOSING state: door is closing, treated as not fully open
			doorOpen = 1'b0;
		end

		default: begin
			doorOpen = 1'b0;
		end

	endcase
end

endmodule