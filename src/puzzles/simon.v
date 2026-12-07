// simon says: 5 stored scenarios (table + 3 colours)
module simon #(
    parameter integer STEP_MS        = 900,
    parameter integer ON_MS          = 600,
    parameter integer GAP_MS         = 2500,
    parameter integer START_DELAY_MS = 1500,
    parameter integer NEXT_DELAY_MS  = 1200,
    parameter integer PRESS_DELAY_MS = 3500,
    parameter integer STAGES         = 3
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        ms_tick,
    input  wire        start,       // new_game pulse
    input  wire [2:0]  scen_idx,    // 0-4
    input  wire        restart,     // penalty pulse from game_control
    input  wire [3:0]  press,       // one-hot, already gated by puzzle_switch
    output reg  [1:0]  table_id,
    output reg  [5:0]  seq,
    output reg  [1:0]  stage,       // 0..2 (round - 1)
    output reg  [1:0]  pos,         // how many colours of this round entered
    output reg         solved,
    output reg         mistake,
    output wire        lit_valid,   // a pad is lit right now
    output wire [1:0]  lit_color
);
    // colour -> button for each table (same as the manual)
    function [1:0] map_btn;
        input [1:0] t;
        input [1:0] col;
        begin
            case ({t, col})
                4'b00_00: map_btn = 2'd0;  4'b00_01: map_btn = 2'd1;
                4'b00_10: map_btn = 2'd2;  4'b00_11: map_btn = 2'd3;
                4'b01_00: map_btn = 2'd1;  4'b01_01: map_btn = 2'd3;
                4'b01_10: map_btn = 2'd0;  4'b01_11: map_btn = 2'd2;
                4'b10_00: map_btn = 2'd3;  4'b10_01: map_btn = 2'd2;
                4'b10_10: map_btn = 2'd1;  4'b10_11: map_btn = 2'd0;
                default:  map_btn = 2'd0;
            endcase
        end
    endfunction

    // stored scenarios. colours 0 red 1 blue 2 green 3 yellow, seq[1:0] = 1st
    function [1:0] scen_table;
        input [2:0] idx;
        begin
            case (idx)
                3'd0: scen_table = 2'd0;   // TABLE 1
                3'd1: scen_table = 2'd1;   // TABLE 2
                3'd2: scen_table = 2'd2;   // TABLE 3
                3'd3: scen_table = 2'd0;   // TABLE 1
                3'd4: scen_table = 2'd1;   // TABLE 2
                default: scen_table = 2'd0;
            endcase
        end
    endfunction

    function [5:0] scen_seq;
        input [2:0] idx;
        begin
            case (idx)
                3'd0: scen_seq = 6'b01_10_00;   // red green blue     -> U R L
                3'd1: scen_seq = 6'b00_01_11;   // yellow blue red    -> R D L
                3'd2: scen_seq = 6'b10_11_10;   // green yellow green -> L U L
                3'd3: scen_seq = 6'b11_00_01;   // blue red yellow    -> L U D
                3'd4: scen_seq = 6'b01_11_00;   // red yellow blue    -> L R D
                default: scen_seq = 6'b01_10_00;
            endcase
        end
    endfunction

    wire [1:0] btn = press[0] ? 2'd0 : press[1] ? 2'd1 : press[2] ? 2'd2 : 2'd3;
    wire [1:0] want = map_btn(table_id, seq[2*pos +: 2]);

    // playback
    reg [11:0] delay_ms;   // wait before replay
    reg [11:0] p_ms;       // time inside the current step or gap
    reg [1:0]  p_idx;      // which colour of the round is playing
    reg        in_gap;

    task replay_after;
        input [11:0] d;
        begin
            delay_ms <= d;
            p_ms     <= 12'd0;
            p_idx    <= 2'd0;
            in_gap   <= 1'b0;
        end
    endtask

    always @(posedge clk) begin
        mistake <= 1'b0;
        if (rst) begin
            table_id <= 2'd0;  seq <= 6'd0;  stage <= 2'd0;  pos <= 2'd0;
            solved   <= 1'b0;
            replay_after(12'd0);
        end else if (start) begin
            table_id <= scen_table(scen_idx);
            seq      <= scen_seq(scen_idx);
            stage    <= 2'd0;
            pos      <= 2'd0;
            solved   <= 1'b0;
            replay_after(START_DELAY_MS);
        end else begin
            if (ms_tick) begin
                if (delay_ms != 12'd0) begin
                    delay_ms <= delay_ms - 1'b1;
                end else if (!in_gap) begin
                    if (p_ms == STEP_MS - 1) begin
                        p_ms <= 12'd0;
                        if (p_idx == stage) in_gap <= 1'b1;
                        else                p_idx  <= p_idx + 1'b1;
                    end else p_ms <= p_ms + 1'b1;
                end else begin
                    if (p_ms == GAP_MS - 1) begin
                        p_ms   <= 12'd0;
                        p_idx  <= 2'd0;
                        in_gap <= 1'b0;
                    end else p_ms <= p_ms + 1'b1;
                end
            end

            // input (after playback so it wins)
            if (restart) begin
                pos <= 2'd0;
                replay_after(NEXT_DELAY_MS);
            end else if (press != 4'b0 && !solved) begin
                if (btn == want) begin
                    if (pos == stage) begin              // round complete
                        pos <= 2'd0;
                        if (stage == STAGES - 1) begin
                            solved <= 1'b1;
                        end else begin
                            stage <= stage + 1'b1;
                            replay_after(NEXT_DELAY_MS);
                        end
                    end else begin
                        pos <= pos + 1'b1;
                        replay_after(PRESS_DELAY_MS);
                    end
                end else begin
                    mistake <= 1'b1;
                end
            end
        end
    end

    assign lit_valid = !solved && (delay_ms == 12'd0) && !in_gap && (p_ms < ON_MS);
    assign lit_color = seq[2*p_idx +: 2];
endmodule
