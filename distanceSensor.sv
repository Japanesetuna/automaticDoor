 
module distanceSensor (
    input  logic clk,
    input  logic rst_n,
    input  logic echo,

    output logic trig,
    output logic distanceClose
);

typedef enum logic [2:0] {
    IDLE,
    TRIGGER,
    WAIT_ECHO_HIGH,
    COUNT_ECHO,
    COMPARE,
    DONE
} state_t;

state_t current_state, next_state;

logic [31:0] echo_count;
logic [31:0] wait_count;

//localparam logic [31:0] TRIG_TIME       = 32'd800;      // example for 10 us at 80 MHz
//localparam logic [31:0] MEASURE_DELAY   = 32'd4_000_000; // example 50 ms at 80 MHz
//localparam logic [31:0] CLOSE_THRESHOLD = 32'd80_000;   // tune this

localparam logic [31:0] TRIG_TIME       = 32'd5;
localparam logic [31:0] MEASURE_DELAY   = 32'd20;
localparam logic [31:0] CLOSE_THRESHOLD = 32'd100;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        current_state <= IDLE;
        echo_count    <= 32'd0;
        wait_count    <= 32'd0;
        distanceClose <= 1'b0;
    end
    else begin
        current_state <= next_state;

        case (current_state)

            IDLE: begin
                echo_count <= 32'd0;
                wait_count <= 32'd0;
            end

            TRIGGER: begin
                wait_count <= wait_count + 32'd1;
            end

            WAIT_ECHO_HIGH: begin
                echo_count <= 32'd0;
            end

            COUNT_ECHO: begin
                if (echo)
                    echo_count <= echo_count + 32'd1;
            end

            COMPARE: begin
                if (echo_count < CLOSE_THRESHOLD)
                    distanceClose <= 1'b1;
                else
                    distanceClose <= 1'b0;
            end

            DONE: begin
                wait_count <= wait_count + 32'd1;
            end

        endcase
    end
end

always_comb begin
    next_state = current_state;
    trig       = 1'b0;

    case (current_state)

        IDLE: begin
            // Start a new distance measurement.
            next_state = TRIGGER;
        end

        TRIGGER: begin
            // Send trigger pulse.
            trig = 1'b1;

            if (wait_count >= TRIG_TIME)
                next_state = WAIT_ECHO_HIGH;
            else
                next_state = TRIGGER;
        end

        WAIT_ECHO_HIGH: begin
            // Wait for echo pulse to start.
            if (echo)
                next_state = COUNT_ECHO;
            else
                next_state = WAIT_ECHO_HIGH;
        end

        COUNT_ECHO: begin
            // Count while echo is high.
            if (!echo)
                next_state = COMPARE;
            else
                next_state = COUNT_ECHO;
        end

        COMPARE: begin
            // Decide if object is close or far.
            next_state = DONE;
        end

        DONE: begin
            // Wait before measuring again so the sensor has time to settle.
            if (wait_count >= MEASURE_DELAY)
                next_state = IDLE;
            else
                next_state = DONE;
        end

        default: begin
            next_state = IDLE;
        end

    endcase
end

endmodule