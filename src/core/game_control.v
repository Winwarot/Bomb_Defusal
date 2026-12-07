// main game FSM: TITLE -> ARMED -> DEFUSED or EXPLODED
module game_control #(
    parameter integer FLASH_MS    = 900,
    parameter integer MAX_STRIKES = 3      // mistakes allowed = MAX_STRIKES - 1
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        ms_tick,
    input  wire        btnc_rise,
    input  wire        wires_all_down,  // SW0-SW5 all down
    input  wire [15:0] lfsr,
    input  wire [2:0]  solved,          // {simon, button, wires}
    input  wire [2:0]  mistakes,        // 1-cycle pulses from the puzzles
    input  wire        time_up,
    output reg  [1:0]  state,
    output reg         new_game,        // 1-cycle pulse
    output reg  [15:0] seed,
    output reg         msg_switches,    // show "SET SW0-SW5 DOWN FIRST"
    output reg         penalty,         // 1-cycle pulse to timer and Simon
    output wire        flash,           // red screen flash active
    output reg  [1:0]  strikes,         // mistakes so far this game (0..3)
    output reg         boom_strikes     // 1 = exploded because of strikes
);
    localparam [1:0] S_TITLE    = 2'd0,
                     S_ARMED    = 2'd1,
                     S_EXPLODED = 2'd2,
                     S_DEFUSED  = 2'd3;

    reg [9:0] flash_ms;
    assign flash = (flash_ms != 10'd0);

    always @(posedge clk) begin
        new_game <= 1'b0;
        penalty  <= 1'b0;
        if (rst) begin
            state        <= S_TITLE;
            seed         <= 16'd0;
            msg_switches <= 1'b0;
            flash_ms     <= 10'd0;
            strikes      <= 2'd0;
            boom_strikes <= 1'b0;
        end else begin
            if (ms_tick && flash_ms != 10'd0)
                flash_ms <= flash_ms - 1'b1;

            case (state)
                S_TITLE: begin
                    if (wires_all_down) msg_switches <= 1'b0;
                    if (btnc_rise) begin
                        if (wires_all_down) begin
                            seed     <= lfsr;
                            new_game <= 1'b1;
                            flash_ms <= 10'd0;
                            strikes      <= 2'd0;
                            boom_strikes <= 1'b0;
                            state    <= S_ARMED;
                        end else begin
                            msg_switches <= 1'b1;
                        end
                    end
                end

                S_ARMED: begin
                    if (!new_game) begin
                        if (&solved) begin
                            state <= S_DEFUSED;
                        end else if (|mistakes) begin
                            penalty  <= 1'b1;          // also restarts the Simon round
                            flash_ms <= FLASH_MS;
                            if (strikes == MAX_STRIKES - 1) begin
                                strikes      <= MAX_STRIKES;
                                boom_strikes <= 1'b1;
                                state        <= S_EXPLODED;   // last strike
                            end else begin
                                strikes <= strikes + 1'b1;
                            end
                        end else if (time_up) begin
                            state <= S_EXPLODED;
                        end
                    end
                end

                S_EXPLODED, S_DEFUSED: begin
                    if (btnc_rise) begin
                        state        <= S_TITLE;
                        msg_switches <= 1'b0;
                    end
                end
            endcase
        end
    end
endmodule
