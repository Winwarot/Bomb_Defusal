// button puzzle: 3 stored scenarios, red = tap, blue = hold, yellow = double press
module button_game #(
    parameter integer HOLD_MS   = 500,
    parameter integer DOUBLE_MS = 400,
    parameter integer SHOW_MS   = 1200
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       ms_tick,
    input  wire       start,        // new_game pulse
    input  wire [1:0] scen_idx,     // 0 red, 1 blue, 2 yellow
    input  wire       en,           // ARMED and Button selected
    input  wire       press_lvl,
    input  wire       press_rise,
    input  wire       press_fall,
    output reg  [1:0] color,        // 0 red, 1 blue, 2 yellow
    output reg        solved,
    output reg        mistake,
    output reg  [1:0] read_ev,      // last event: 1 TAP, 2 HOLD, 3 DOUBLE
    output wire       read_show,    // show "READ: ..." text
    output wire       waiting,      // in WAIT (shows "...")
    output wire       pressed,      // button drawn pushed in
    output wire [6:0] hold_bar,     // 0..127 hold progress bar
    output wire       hold_full     // held long enough for HOLD
);
    localparam [1:0] IDLE = 2'd0, DOWN = 2'd1, WAIT = 2'd2, CONSUMED = 2'd3;
    localparam [1:0] EV_TAP = 2'd1, EV_HOLD = 2'd2, EV_DOUBLE = 2'd3;

    reg [1:0]  st;
    reg [9:0]  t_ms;
    reg [10:0] show_ms;

    wire [1:0] need = (color == 2'd0) ? EV_TAP :
                      (color == 2'd1) ? EV_HOLD : EV_DOUBLE;

    task judge;
        input [1:0] ev;
        begin
            read_ev <= ev;
            show_ms <= SHOW_MS;
            if (!solved) begin
                if (ev == need) solved  <= 1'b1;
                else            mistake <= 1'b1;
            end
        end
    endtask

    always @(posedge clk) begin
        mistake <= 1'b0;
        if (rst || start) begin
            st      <= IDLE;
            t_ms    <= 10'd0;
            solved  <= 1'b0;
            read_ev <= 2'd0;
            show_ms <= 11'd0;
            color   <= rst ? 2'd0 : scen_idx;
        end else begin
            if (ms_tick && show_ms != 11'd0)
                show_ms <= show_ms - 1'b1;

            if (!en || solved) begin
                st <= IDLE;
            end else begin
                case (st)
                    IDLE: if (press_rise) begin
                        st   <= DOWN;
                        t_ms <= 10'd0;
                    end
                    DOWN: if (press_fall) begin
                        if (t_ms >= HOLD_MS) begin
                            judge(EV_HOLD);
                            st <= IDLE;
                        end else begin
                            st   <= WAIT;
                            t_ms <= 10'd0;
                        end
                    end else if (ms_tick && t_ms != 10'h3FF) begin
                        t_ms <= t_ms + 1'b1;
                    end
                    WAIT: if (press_rise) begin
                        judge(EV_DOUBLE);
                        st <= CONSUMED;
                    end else if (ms_tick) begin
                        if (t_ms >= DOUBLE_MS - 1) begin
                            judge(EV_TAP);
                            st <= IDLE;
                        end else begin
                            t_ms <= t_ms + 1'b1;
                        end
                    end
                    CONSUMED: if (press_fall) st <= IDLE;
                endcase
            end
        end
    end

    assign read_show = (show_ms != 11'd0);
    assign waiting   = (st == WAIT);
    assign pressed   = en & press_lvl;
    assign hold_full = (st == DOWN) && (t_ms >= HOLD_MS);
    // 128 px bar, full at 500 ms
    assign hold_bar  = (st != DOWN) ? 7'd0 : (hold_full ? 7'd127 : t_ms[8:2]);
endmodule
