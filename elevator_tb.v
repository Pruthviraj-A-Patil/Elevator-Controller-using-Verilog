`timescale 1ns/1ps
// elevator_tb.v
// Testbench for 'elevator' module (4-floor controller)
// - simulates travel between floors using TRAVEL_CYCLES clock ticks
// - prints human-readable floor names (Ground/First/Second/Third)
// - prints DUT internal pending_req for debugging

module elevator_tb;
    // Clock / reset
    reg clk;
    reg rst;

    // Inputs to DUT (declared as regs in TB)
    reg [3:0] req_buttons;     // pulse to request floors (latched by DUT)
    reg [3:0] floor_sensors;   // one-hot floor sensors (TB drives to simulate position)

    // Outputs from DUT (wires in TB)
    wire up;
    wire down;
    wire door_open;
    wire [1:0] current_floor;

    // Instantiate the elevator DUT (assumes elevator.v in same directory)
    elevator dut (
        .clk(clk),
        .rst(rst),
        .req_buttons(req_buttons),
        .floor_sensors(floor_sensors),
        .up(up),
        .down(down),
        .door_open(door_open),
        .current_floor(current_floor)
    );

    // ----------------------
    // Simulation parameters
    // ----------------------
    parameter CLK_PERIOD = 10;       // ns (used for timescale only)
    parameter TRAVEL_CYCLES = 5;     // clock cycles to move one floor
    reg [31:0] travel_ticks;         // cycle counter for travel between floors

    // one-hot helper
    function [3:0] onehot;
        input integer idx;
        begin
            onehot = 4'b0001 << idx;
        end
    endfunction

    // ----------------------
    // Clock generation
    // ----------------------
    initial clk = 0;
    always #(CLK_PERIOD/2) clk = ~clk;

    // ----------------------
    // Test scenarios
    // ----------------------
    initial begin
        // Initialize
        rst = 1;
        req_buttons = 4'b0000;
        floor_sensors = onehot(0); // start at ground (verilog index 0)
        travel_ticks = 0;
        #(2*CLK_PERIOD);
        rst = 0;

        // ---------- TEST 1 ----------
        $display("\n=== Test 1: Request from floor 1 -> floor 4 ===");
        // Place elevator at verilog index 1 (First Floor)
        floor_sensors = onehot(1);
        #(5*CLK_PERIOD);
        // Request top floor (verilog index 3)
        @(posedge clk); req_buttons = onehot(3);
        @(posedge clk); req_buttons = 4'b0000;
        #(400*CLK_PERIOD);

        // ---------- TEST 2 ----------
        $display("\n=== Test 2: Request from floor 3 -> floor 2 ===");
        floor_sensors = onehot(3);
        #(5*CLK_PERIOD);
        @(posedge clk); req_buttons = onehot(1); // verilog index 1 = Second floor
        @(posedge clk); req_buttons = 4'b0000;
        #(250*CLK_PERIOD);

        // ---------- TEST 3 ----------
        $display("\n=== Test 3: Request same floor (open door) ===");
        floor_sensors = onehot(2);
        #(5*CLK_PERIOD);
        @(posedge clk); req_buttons = onehot(2);
        @(posedge clk); req_buttons = 4'b0000;
        #(100*CLK_PERIOD);

        // ---------- TEST 4 ----------
        $display("\n=== Test 4: Multiple requests at once ===");
        floor_sensors = onehot(0);
        #(5*CLK_PERIOD);
        @(posedge clk); req_buttons = 4'b1011; // requests for indexes 0,1,3
        @(posedge clk); req_buttons = 4'b0000;
        #(500*CLK_PERIOD);

        $display("\nSimulation finished.");
        $stop;
    end

    // ----------------------
    // Movement simulation:
    // TB will increment travel_ticks while up/down asserted.
    // When travel_ticks >= TRAVEL_CYCLES, move one floor (update one-hot sensors).
    // ----------------------
    always @(posedge clk) begin
        if (rst) begin
            travel_ticks <= 0;
            floor_sensors <= onehot(0);
        end else begin
            if (up) begin
                travel_ticks <= travel_ticks + 1;
                if (travel_ticks >= TRAVEL_CYCLES) begin
                    travel_ticks <= 0;
                    // move up one floor (saturate at top)
                    if (floor_sensors == onehot(0)) floor_sensors <= onehot(1);
                    else if (floor_sensors == onehot(1)) floor_sensors <= onehot(2);
                    else if (floor_sensors == onehot(2)) floor_sensors <= onehot(3);
                end
            end else if (down) begin
                travel_ticks <= travel_ticks + 1;
                if (travel_ticks >= TRAVEL_CYCLES) begin
                    travel_ticks <= 0;
                    // move down one floor (saturate at bottom)
                    if (floor_sensors == onehot(3)) floor_sensors <= onehot(2);
                    else if (floor_sensors == onehot(2)) floor_sensors <= onehot(1);
                    else if (floor_sensors == onehot(1)) floor_sensors <= onehot(0);
                end
            end else begin
                travel_ticks <= 0;
                // keep floor_sensors unchanged while stopped
            end
        end
    end

    // ----------------------
    // Helper task: print human floor names
    // ----------------------
    task print_floor_name;
        input [1:0] floor_idx;
        begin
            case (floor_idx)
                2'd0: $write("Ground Floor");
                2'd1: $write("First Floor");
                2'd2: $write("Second Floor");
                2'd3: $write("Third Floor");
                default: $write("Unknown Floor");
            endcase
        end
    endtask

    // ----------------------
    // Monitor: print compact, readable events with human floor names
    // ----------------------
    reg [1:0] prev_floor;
    reg prev_up, prev_down, prev_door;
    initial begin
        prev_floor = 2'bxx;
        prev_up = 1'bx;
        prev_down = 1'bx;
        prev_door = 1'bx;
    end

    always @(posedge clk) begin
        if (!rst) begin
            // arrival event
            if (current_floor !== prev_floor) begin
                $write("[%0t] Arrived at ", $time);
                print_floor_name(current_floor);
                $display("  (index=%0d)  up=%b down=%b door=%b pending_req=%b sensors=%b",
                         current_floor, up, down, door_open, dut.pending_req, floor_sensors);
                prev_floor <= current_floor;
            end
            // direction change
            if ((up !== prev_up) || (down !== prev_down)) begin
                $display("[%0t] Direction change: up=%b down=%b", $time, up, down);
                prev_up <= up;
                prev_down <= down;
            end
            // door open/close events
            if (door_open !== prev_door) begin
                $write("[%0t] Doors ", $time);
                if (door_open) $write("opened at ");
                else $write("closed at ");
                print_floor_name(current_floor);
                $display("  (index=%0d) pending_req=%b", current_floor, dut.pending_req);
                prev_door <= door_open;
            end
        end
    end

endmodule
