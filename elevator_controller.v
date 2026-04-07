// elevator.v
// 4-floor elevator controller (Verilog-2001 compatible)
// Inputs:
//  clk, rst            : clock and synchronous reset (active high)
//  req_buttons[3:0]    : floor request buttons (bit i -> request floor i)
//  floor_sensors[3:0]  : one-hot sensors (bit i = 1 when at floor i)
// Outputs:
//  up, down            : movement direction outputs
//  door_open           : door open signal
//  current_floor[1:0]  : binary encoded current floor (0..3)

module elevator (
    input  wire        clk,
    input  wire        rst,
    input  wire [3:0]  req_buttons,
    input  wire [3:0]  floor_sensors,
    output reg         up,
    output reg         down,
    output reg         door_open,
    output reg  [1:0]  current_floor
);

    // Parameters
    parameter DOOR_OPEN_TIME = 20; // number of clock cycles doors stay open

    // State encoding
    localparam S_IDLE       = 2'd0;
    localparam S_MOVING_UP  = 2'd1;
    localparam S_MOVING_DOWN= 2'd2;
    localparam S_DOOR_OPEN  = 2'd3;

    reg [1:0] state, next_state;
    reg [3:0] pending_req;      // latched requests until served
    reg [7:0] door_timer;       // simple timer (big enough for DOOR_OPEN_TIME)
    reg [1:0] prev_state;

    // Helpers: detect if any sensor is active and convert one-hot to binary floor
    wire any_floor_valid = |floor_sensors;
    wire [1:0] detected_floor;
    assign detected_floor =
        floor_sensors[0] ? 2'd0 :
        floor_sensors[1] ? 2'd1 :
        floor_sensors[2] ? 2'd2 : 2'd3;

    // Helper functions (plain Verilog) to check requests above/below a given floor
    function any_req_above;
        input [3:0] reqs;
        input integer floor;
        integer i;
        begin
            any_req_above = 0;
            for (i = floor + 1; i < 4; i = i + 1) begin
                if (reqs[i]) any_req_above = 1;
            end
        end
    endfunction

    function any_req_below;
        input [3:0] reqs;
        input integer floor;
        integer i;
        begin
            any_req_below = 0;
            for (i = 0; i < floor; i = i + 1) begin
                if (reqs[i]) any_req_below = 1;
            end
        end
    endfunction

    // -------------------------------------------------------------------------
    // Combinational: compute next state based on current state, pending_req, sensors
    // -------------------------------------------------------------------------
    integer cf;
    always @(*) begin
        // default
        next_state = state;

        // choose current floor index (prefer real sensor when available)
        if (any_floor_valid) cf = detected_floor;
        else cf = current_floor;

        case (state)
            S_IDLE: begin
                if (pending_req[cf]) begin
                    next_state = S_DOOR_OPEN;
                end else if (any_req_above(pending_req, cf)) begin
                    next_state = S_MOVING_UP;
                end else if (any_req_below(pending_req, cf)) begin
                    next_state = S_MOVING_DOWN;
                end else begin
                    next_state = S_IDLE;
                end
            end

            S_MOVING_UP: begin
                // if we arrive at a floor that has a pending request -> open doors
                if ((floor_sensors[0] && pending_req[0]) ||
                    (floor_sensors[1] && pending_req[1]) ||
                    (floor_sensors[2] && pending_req[2]) ||
                    (floor_sensors[3] && pending_req[3])) begin
                    next_state = S_DOOR_OPEN;
                end else if (!any_req_above(pending_req, cf) && any_req_below(pending_req, cf)) begin
                    // no more requests above -> switch direction if there are requests below
                    next_state = S_MOVING_DOWN;
                end else begin
                    next_state = S_MOVING_UP;
                end
            end

            S_MOVING_DOWN: begin
                if ((floor_sensors[0] && pending_req[0]) ||
                    (floor_sensors[1] && pending_req[1]) ||
                    (floor_sensors[2] && pending_req[2]) ||
                    (floor_sensors[3] && pending_req[3])) begin
                    next_state = S_DOOR_OPEN;
                end else if (!any_req_below(pending_req, cf) && any_req_above(pending_req, cf)) begin
                    next_state = S_MOVING_UP;
                end else begin
                    next_state = S_MOVING_DOWN;
                end
            end

            S_DOOR_OPEN: begin
                // remain in door-open until timer expires; when timer == 0, decide next direction
                if (door_timer == 0) begin
                    if (any_req_above(pending_req, cf)) next_state = S_MOVING_UP;
                    else if (any_req_below(pending_req, cf)) next_state = S_MOVING_DOWN;
                    else next_state = S_IDLE;
                end else begin
                    next_state = S_DOOR_OPEN;
                end
            end

            default: next_state = S_IDLE;
        endcase
    end

    // -------------------------------------------------------------------------
    // Sequential: update state, pending requests, outputs, and timers on clock edge
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            state <= S_IDLE;
            pending_req <= 4'b0000;
            door_timer <= 8'd0;
            up <= 1'b0;
            down <= 1'b0;
            door_open <= 1'b0;
            current_floor <= 2'd0;
            prev_state <= S_IDLE;
        end else begin
            // latch any button presses into pending requests
            pending_req <= pending_req | req_buttons;

            // update current floor from sensors if valid
            if (any_floor_valid) current_floor <= detected_floor;

            // update state and prev_state
            prev_state <= state;
            state <= next_state;

            // door timer decrement only while in DOOR_OPEN
            if (state == S_DOOR_OPEN) begin
                if (door_timer != 0) door_timer <= door_timer - 1'b1;
            end else begin
                door_timer <= 8'd0;
            end

            // Detect entry into DOOR_OPEN: initialize timer and clear pending request for that floor
            if ((prev_state != S_DOOR_OPEN) && (next_state == S_DOOR_OPEN)) begin
                // initialize timer
                door_timer <= DOOR_OPEN_TIME - 1;
                // clear the pending request for the floor where we're stopping (if sensor is valid)
                if (any_floor_valid) pending_req <= pending_req & ~(4'b0001 << detected_floor);
            end

            // outputs depend on the (updated) state; assign them here so there is a single driver
            up <= 1'b0;
            down <= 1'b0;
            door_open <= 1'b0;

            case (next_state)
                S_IDLE: begin
                    up <= 1'b0; down <= 1'b0; door_open <= 1'b0;
                end
                S_MOVING_UP: begin
                    up <= 1'b1; down <= 1'b0; door_open <= 1'b0;
                end
                S_MOVING_DOWN: begin
                    up <= 1'b0; down <= 1'b1; door_open <= 1'b0;
                end
                S_DOOR_OPEN: begin
                    up <= 1'b0; down <= 1'b0; door_open <= 1'b1;
                end
            endcase
        end
    end

endmodule
