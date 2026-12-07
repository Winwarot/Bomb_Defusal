// draws all screens pixel by pixel (no frame buffer)
`include "text_defs.vh"

module screen_drawer (
    input  wire        clk,
    input  wire [9:0]  x,
    input  wire [9:0]  y,
    input  wire        video_on,
    // game state
    input  wire [1:0]  state,
    input  wire [1:0]  sel,
    input  wire [2:0]  solved,
    input  wire        msg_switches,
    input  wire        flash,
    input  wire [5:0]  frame_cnt,
    input  wire [1:0]  strikes,
    input  wire        boom_strikes,
    // timer
    input  wire [7:0]  sec_left,
    input  wire [1:0]  min,
    input  wire [3:0]  sec_tens,
    input  wire [3:0]  sec_ones,
    // wires puzzle
    input  wire [11:0] wire_colors,
    input  wire [5:0]  wire_cut,
    // button puzzle
    input  wire [1:0]  btn_color,
    input  wire        btn_pressed,
    input  wire        btn_waiting,
    input  wire        btn_read_show,
    input  wire [1:0]  btn_read_ev,
    input  wire [6:0]  hold_bar,
    input  wire        hold_full,
    // simon puzzle
    input  wire [1:0]  simon_table,
    input  wire [1:0]  simon_stage,
    input  wire [1:0]  simon_pos,
    input  wire        simon_lit,
    input  wire [1:0]  simon_lit_color,
    // VGA colour out (registered)
    output reg  [3:0]  r,
    output reg  [3:0]  g,
    output reg  [3:0]  b
);
    localparam [1:0] S_TITLE = 2'd0, S_ARMED = 2'd1, S_EXPLODED = 2'd2, S_DEFUSED = 2'd3;

    // colours (RGB444)
    localparam [11:0] C_BG     = 12'h012, C_BAR    = 12'h112, C_LINE   = 12'h567,
                      C_PANEL  = 12'h123, C_BORDER = 12'h567, C_SELECT = 12'hFD4,
                      C_WHITE  = 12'hFFF, C_MUTE   = 12'h9BC, C_GREEN  = 12'h7F6,
                      C_RED    = 12'hF65, C_TITLE  = 12'hF43, C_AMBER  = 12'hFD4,
                      C_DARK   = 12'h012, C_BLACK  = 12'h000, C_WIRE_O = 12'h789,
                      C_OK     = 12'h4D5, C_OK_RIM = 12'hBFC,
                      C_BOOM_A = 12'hA10, C_BOOM_B = 12'hE43, C_REASON = 12'hFEA,
                      C_WIN_BG = 12'h031;

    function [11:0] wire_rgb;          // wire / button colours
        input [1:0] code;              // 0 red, 1 yellow, 2 blue, 3 black
        case (code)
            2'd0: wire_rgb = 12'hE43;
            2'd1: wire_rgb = 12'hFC4;
            2'd2: wire_rgb = 12'h48F;
            default: wire_rgb = 12'h000;
        endcase
    endfunction

    function [11:0] simon_rgb;         // 0 red, 1 blue, 2 green, 3 yellow
        input [1:0] code;
        input       bright;
        case ({bright, code})
            3'b1_00: simon_rgb = 12'hE43;  3'b0_00: simon_rgb = 12'h423;
            3'b1_01: simon_rgb = 12'h48F;  3'b0_01: simon_rgb = 12'h236;
            3'b1_10: simon_rgb = 12'h4B5;  3'b0_10: simon_rgb = 12'h243;
            3'b1_11: simon_rgb = 12'hFC4;  3'b0_11: simon_rgb = 12'h443;
        endcase
    endfunction

    wire [1:0] btn_rgb_code = (btn_color == 2'd1) ? 2'd2 : (btn_color == 2'd2) ? 2'd1 : 2'd0;

    // text: TXT = top-left corner, TXTC = centred
    reg        t_hit;
    reg [8:0]  t_addr;
    reg [2:0]  t_gx, t_gy;
    reg [11:0] t_col;
    reg [10:0] t_dx, t_dy;

`define TXT(BASE, LEN, X0, Y0, S, COL) \
    begin if (!t_hit && x >= (X0) && x < (X0) + ((LEN) << (3 + (S))) && \
        y >= (Y0) && y < (Y0) + (8 << (S))) begin \
        t_hit  = 1'b1; \
        t_dx   = (x - (X0)) >> (S); \
        t_dy   = (y - (Y0)) >> (S); \
        t_addr = (BASE) + t_dx[10:3]; \
        t_gx   = t_dx[2:0]; \
        t_gy   = t_dy[2:0]; \
        t_col  = (COL); \
    end end
`define TXTC(BASE, LEN, CX, CY, S, COL) \
    `TXT(BASE, LEN, (CX) - ((LEN) << (2 + (S))), (CY) - (4 << (S)), S, COL)

    reg [11:0] c;
    integer    m, i, px, yy, dx, dy, d2, rad;
    reg [1:0]  wc;
    reg        lit;

    always @* begin
        c = C_BG;
        t_hit = 1'b0; t_addr = 9'd0; t_gx = 3'd0; t_gy = 3'd0; t_col = C_WHITE;
        t_dx = 11'd0; t_dy = 11'd0;
        wc = 2'd0; lit = 1'b0; px = 0; yy = 0; dx = 0; dy = 0; d2 = 0; rad = 0;

        case (state)
        // title
        S_TITLE: begin
            `TXTC(`T_TITLE_BIG, `L_TITLE_BIG, 320, 170, 2, C_TITLE)
            `TXTC(`T_TITLE_SUB, `L_TITLE_SUB, 320, 222, 1, C_MUTE)
            if (!frame_cnt[5])
                `TXTC(`T_PRESS_START, `L_PRESS_START, 320, 300, 1, C_WHITE)
            if (msg_switches)
                `TXTC(`T_MSG_SW, `L_MSG_SW, 320, 350, 1, C_AMBER)
        end

        // exploded
        S_EXPLODED: begin
            c = frame_cnt[3] ? C_BOOM_A : C_BOOM_B;
            `TXTC(`T_BOOM,    `L_BOOM,    320, 200, 3, C_WHITE)
            if (boom_strikes)
                `TXTC(`T_BOOM_3X, `L_BOOM_3X, 320, 290, 2, C_REASON)
            else
                `TXTC(`T_TIME_UP, `L_TIME_UP, 320, 290, 2, C_REASON)
            `TXTC(`T_PRESS,   `L_PRESS,   320, 400, 1, C_WHITE)
        end

        // defused
        S_DEFUSED: begin
            c = C_WIN_BG;
            `TXTC(`T_DEFUSED,  `L_DEFUSED,  320, 190, 2, C_GREEN)
            `TXTC(`T_LEFT_END, `L_LEFT_END, 320, 270, 1, C_WHITE)
            `TXTC(`T_PRESS,    `L_PRESS,    320, 400, 1, C_WHITE)
        end

        // armed
        default: begin
            // top bar
            if (y < 46)      c = C_BAR;
            else if (y < 48) c = C_LINE;

            // 3 panels
            for (m = 0; m < 3; m = m + 1) begin
                px = 12 + 209 * m;
                if (x >= px && x < px + 198 && y >= 58 && y < 468) begin
                    rad = (sel == m) ? 4 : 2;          // border width
                    if (x < px + rad || x >= px + 198 - rad || y < 58 + rad || y >= 468 - rad)
                        c = (sel == m) ? C_SELECT : C_BORDER;
                    else
                        c = C_PANEL;
                    // solved lamp, top-right corner
                    dx = x - (px + 184);  dy = y - 80;  d2 = dx * dx + dy * dy;
                    if (d2 <= 64) c = (d2 <= 36) ? (solved[m] ? C_OK : C_DARK)
                                                 : (solved[m] ? C_OK_RIM : C_BORDER);
                end
            end

            // wires
            for (i = 0; i < 6; i = i + 1) begin
                yy = 148 + 50 * i;
                wc = wire_colors[2*i +: 2];
                if (x >= 84 && x < 194 && !(wire_cut[i] && x >= 129 && x < 149)) begin
                    if (wc == 2'd3) begin                  // black: grey outline
                        if (y + 5 >= yy && y <= yy + 5) c = C_WIRE_O;
                        if (y + 3 >= yy && y <= yy + 3) c = C_BLACK;
                    end else if (y + 3 >= yy && y <= yy + 3) begin
                        c = wire_rgb(wc);
                    end
                end
            end

            // button
            dx = x - 320;  dy = y - 258;  d2 = dx * dx + dy * dy;
            if (d2 >= 4900 && d2 <= 6084) c = C_DARK;      // ring r 70..78
            rad = btn_pressed ? 58 : 62;
            if (d2 <= rad * rad)
                c = (d2 >= (rad - 4) * (rad - 4)) ? C_DARK : wire_rgb(btn_rgb_code);
            // hold progress bar
            if (y >= 340 && y < 348 && x >= 256 && x < 384)
                c = (x < 256 + hold_bar) ? (hold_full ? C_WHITE : C_MUTE) : C_DARK;

            // simon
            for (i = 0; i < 4; i = i + 1) begin
                px = 529 + (i[0] ? 29 : -29) - 25;   // pad left
                yy = 180 + (i[1] ? 29 : -29) - 25;   // pad top
                if (x >= px && x < px + 50 && y >= yy && y < yy + 50) begin
                    lit = solved[2] || (simon_lit && simon_lit_color == i);
                    if (lit)
                        c = (x < px + 3 || x >= px + 47 || y < yy + 3 || y >= yy + 47)
                            ? C_WHITE : simon_rgb(i, 1'b1);
                    else
                        c = (x == px || x == px + 49 || y == yy || y == yy + 49)
                            ? simon_rgb(i, 1'b1) : simon_rgb(i, 1'b0);
                end
            end
            // table box
            if (x >= 448 && x < 611 && y >= 240 && y < 348)
                c = (x == 448 || x == 610 || y == 240 || y == 347) ? C_BORDER : C_DARK;

            // text
            `TXT(`T_STRIKES, `L_STRIKES, 14, 16, 1,
                 (strikes == 2'd0) ? C_MUTE : (strikes == 2'd1) ? C_AMBER : C_RED)
            if (sel == 2'd3)
                `TXTC(`T_NO_PUZZLE, `L_NO_PUZZLE, 300, 24, 1, C_AMBER)
            else
                `TXTC(`T_SOLVED, `L_SOLVED, 320, 24, 1, C_WHITE)
            if (flash)
                `TXT(`T_PENALTY, `L_PENALTY, 418, 16, 1, C_RED)
            `TXT(`T_CLOCK, `L_CLOCK, 466, 8, 2, (flash || sec_left < 8'd30) ? C_RED : C_GREEN)

            `TXT(`T_WIRES,  `L_WIRES,  20,  70, 1, C_WHITE)
            `TXT(`T_BUTTON, `L_BUTTON, 229, 70, 1, C_WHITE)
            `TXT(`T_SIMON,  `L_SIMON,  438, 70, 1, C_WHITE)
            `TXT(`T_C00, `L_C00, 20,  94, 0, C_MUTE)
            `TXT(`T_C01, `L_C01, 229, 94, 0, C_MUTE)
            `TXT(`T_C10, `L_C10, 438, 94, 0, C_MUTE)

            for (i = 0; i < 6; i = i + 1)
                `TXT(`T_SW0 + 3 * i, 3, 20, 140 + 50 * i, 1, C_MUTE)
            `TXTC(`T_SW_CUT, `L_SW_CUT, 111, 446, 1, C_MUTE)

            `TXTC(`T_BTNC, `L_BTNC, 320, 258, 1, (btn_color == 2'd2) ? C_BLACK : C_WHITE)
            if (btn_read_show) begin
                case (btn_read_ev)
                    2'd1:    `TXTC(`T_READ_TAP,  `L_READ_TAP,  320, 378, 1, C_AMBER)
                    2'd2:    `TXTC(`T_READ_HOLD, `L_READ_HOLD, 320, 378, 1, C_AMBER)
                    default: `TXTC(`T_READ_DBL,  `L_READ_DBL,  320, 378, 1, C_AMBER)
                endcase
            end else if (btn_waiting)
                `TXTC(`T_DOTS, `L_DOTS, 320, 378, 1, C_MUTE)
            `TXTC(`T_BTNC, `L_BTNC, 320, 446, 1, C_MUTE)

            `TXTC(`T_TABLE, `L_TABLE, 529, 284, 1, C_GREEN)
            `TXTC(`T_SEE,   `L_SEE,   529, 318, 0, C_MUTE)
            if (solved[2])
                `TXTC(`T_DONE,  `L_DONE,  529, 380, 1, C_WHITE)
            else
                `TXTC(`T_ROUND, `L_ROUND, 529, 380, 1, C_WHITE)
            `TXTC(`T_INPUT, `L_INPUT, 529, 404, 1, C_MUTE)
            `TXTC(`T_DIRS,  `L_DIRS,  529, 446, 1, C_MUTE)
        end
        endcase
    end

    // text rom -> live digits -> font rom
    wire [6:0] ch_raw;
    text_rom u_text (.addr(t_addr), .ch(ch_raw));

    wire [1:0] n_solved = solved[0] + solved[1] + solved[2];
    reg  [6:0] ch;
    always @* begin
        case (ch_raw)
            7'h01: ch = 7'h30 + min;
            7'h02: ch = 7'h30 + sec_tens;
            7'h03: ch = 7'h30 + sec_ones;
            7'h04: ch = 7'h30 + n_solved;
            7'h05: ch = 7'h31 + simon_table;
            7'h06: ch = 7'h31 + simon_stage;
            7'h07: ch = 7'h30 + simon_pos;
            7'h08: ch = 7'h31 + simon_stage;
            7'h09: ch = 7'h30 + strikes;
            default: ch = ch_raw;
        endcase
    end

    wire [7:0] glyph;
    font_rom u_font (.ch(ch), .row(t_gy), .bits(glyph));
    wire text_on = t_hit && glyph[3'd7 - t_gx];

    reg [11:0] pix;
    always @* begin
        pix = text_on ? t_col : c;
        if (state == S_ARMED && flash && y >= 48)           // red mistake tint
            pix = {pix[11:8] | 4'h8, 1'b0, pix[7:5], 1'b0, pix[3:1]};
        if (!video_on)
            pix = 12'h000;
    end

    always @(posedge clk) {r, g, b} <= pix;

`undef TXT
`undef TXTC
endmodule
