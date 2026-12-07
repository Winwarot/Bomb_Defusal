// Bomb Defusal - top level for the Nexys A7-100T
module top #(
    parameter integer CLKS_PER_MS = 25000,
    parameter integer DEBOUNCE_MS = 10
)(
    input  wire        CLK100MHZ,
    input  wire        CPU_RESETN,
    input  wire        BTNC,
    input  wire        BTNU,
    input  wire        BTNL,
    input  wire        BTNR,
    input  wire        BTND,
    input  wire [15:0] SW,
    output wire [15:0] LED,
    output wire        CA, CB, CC, CD, CE, CF, CG, DP,
    output wire [7:0]  AN,
    output wire [3:0]  VGA_R,
    output wire [3:0]  VGA_G,
    output wire [3:0]  VGA_B,
    output wire        VGA_HS,
    output wire        VGA_VS
);
    localparam [1:0] S_TITLE = 2'd0, S_ARMED = 2'd1;

    // clock, reset, 1 ms tick
    wire clk, rst, ms_tick;
    clock_divider #(.CLKS_PER_MS(CLKS_PER_MS)) u_clk (
        .clk100(CLK100MHZ), .rst_btn_n(CPU_RESETN),
        .clk25(clk), .rst(rst), .ms_tick(ms_tick));

    // scenario picker (free-running odometer, sampled on start)
    wire [15:0] picks;
    scenario_picker u_pick (.clk(clk), .rst(rst), .picks(picks));

    // Latch the pick on the raw (synchronised) BTNC edge. The debounced edge always
    // lands on ms_tick, which is locked to the picker, so sampling there would only
    // ever reach 3 of the 150 combinations.
    reg        btnc_s0, btnc_s1, btnc_s2;
    reg [15:0] picks_held;
    always @(posedge clk) begin
        btnc_s0 <= BTNC;
        btnc_s1 <= btnc_s0;
        btnc_s2 <= btnc_s1;
        if (rst)                      picks_held <= 16'd0;
        else if (btnc_s1 && !btnc_s2) picks_held <= picks;
    end

    // input cleaning
    // 0 BTNC, 1-4 BTNU/L/R/D, 5-10 SW0-5, 11 SW14, 12 SW15
    wire [12:0] raw_in = {SW[15], SW[14], SW[5:0], BTND, BTNR, BTNL, BTNU, BTNC};
    wire [12:0] lvl, rise, fall;
    genvar gi;
    generate
        for (gi = 0; gi < 13; gi = gi + 1) begin : g_clean
            button_cleaner #(.DEBOUNCE_MS(DEBOUNCE_MS)) u_bc (
                .clk(clk), .rst(rst), .ms_tick(ms_tick), .raw(raw_in[gi]),
                .clean(lvl[gi]), .rise(rise[gi]), .fall(fall[gi]));
        end
    endgenerate

    wire [5:0] sw_lvl  = lvl[10:5];
    wire [5:0] sw_rise = rise[10:5];

    // game fsm
    wire [1:0]  state;
    wire        new_game, msg_switches, penalty, flash;
    wire [15:0] seed;
    wire [2:0]  solved, mistakes;
    wire [1:0]  strikes;
    wire        boom_strikes;
    wire        time_up;
    wire        armed = (state == S_ARMED);

    game_control u_game (
        .clk(clk), .rst(rst), .ms_tick(ms_tick),
        .btnc_rise(rise[0]), .wires_all_down(sw_lvl == 6'b0), .lfsr(picks_held),   // port name kept, carries the scenario picks
        .solved(solved), .mistakes(mistakes), .time_up(time_up),
        .state(state), .new_game(new_game), .seed(seed),
        .msg_switches(msg_switches), .penalty(penalty), .flash(flash),
        .strikes(strikes), .boom_strikes(boom_strikes));

    // timer
    wire [7:0] sec_left;
    wire [1:0] t_min;
    wire [3:0] t_tens, t_ones;
    timer u_timer (
        .clk(clk), .rst(rst), .ms_tick(ms_tick),
        .load(new_game), .run(armed), .penalty(penalty),
        .sec_left(sec_left), .time_up(time_up),
        .min(t_min), .sec_tens(t_tens), .sec_ones(t_ones));

    // route inputs to the selected puzzle
    wire [1:0] sel;
    wire [5:0] wire_cut_req;
    wire       btn_en, btn_lvl, btn_rise, btn_fall;
    wire [3:0] simon_press;
    puzzle_switch u_route (
        .armed(armed), .sw15(lvl[12]), .sw14(lvl[11]), .sw_rise(sw_rise),
        .btnc_lvl(lvl[0]), .btnc_rise(rise[0]), .btnc_fall(fall[0]),
        .btnu_rise(rise[1]), .btnl_rise(rise[2]), .btnr_rise(rise[3]), .btnd_rise(rise[4]),
        .sel(sel), .wire_cut(wire_cut_req),
        .btn_en(btn_en), .btn_lvl(btn_lvl), .btn_rise(btn_rise), .btn_fall(btn_fall),
        .simon_press(simon_press));

    // puzzles
    wire [11:0] wire_colors;
    wire [5:0]  wire_cut;
    wire [2:0]  wire_answer;
    wires u_wires (
        .clk(clk), .rst(rst), .start(new_game), .scen_idx(seed[3:0]),
        .cut_req(wire_cut_req), .colors(wire_colors), .cut(wire_cut),
        .answer(wire_answer), .solved(solved[0]), .mistake(mistakes[0]));

    wire [1:0] btn_color, btn_read_ev;
    wire       btn_read_show, btn_waiting, btn_pressed, hold_full;
    wire [6:0] hold_bar;
    button_game u_button (
        .clk(clk), .rst(rst), .ms_tick(ms_tick), .start(new_game),
        .scen_idx(seed[5:4]), .en(btn_en),
        .press_lvl(btn_lvl), .press_rise(btn_rise), .press_fall(btn_fall),
        .color(btn_color), .solved(solved[1]), .mistake(mistakes[1]),
        .read_ev(btn_read_ev), .read_show(btn_read_show), .waiting(btn_waiting),
        .pressed(btn_pressed), .hold_bar(hold_bar), .hold_full(hold_full));

    wire [1:0] simon_table, simon_stage, simon_pos, simon_lit_color;
    wire [5:0] simon_seq;
    wire       simon_lit;
    simon u_simon (
        .clk(clk), .rst(rst), .ms_tick(ms_tick), .start(new_game), .scen_idx(seed[8:6]),
        .restart(penalty), .press(simon_press),
        .table_id(simon_table), .seq(simon_seq), .stage(simon_stage), .pos(simon_pos),
        .solved(solved[2]), .mistake(mistakes[2]),
        .lit_valid(simon_lit), .lit_color(simon_lit_color));

    // vga
    wire [9:0] vx, vy;
    wire       video_on;
    wire [5:0] frame_cnt;
    vga_output u_vga (
        .clk(clk), .rst(rst), .x(vx), .y(vy), .video_on(video_on),
        .hsync(VGA_HS), .vsync(VGA_VS), .frame_cnt(frame_cnt));

    screen_drawer u_draw (
        .clk(clk), .x(vx), .y(vy), .video_on(video_on),
        .state(state), .sel(sel), .solved(solved), .msg_switches(msg_switches),
        .flash(flash), .frame_cnt(frame_cnt),
        .strikes(strikes), .boom_strikes(boom_strikes),
        .sec_left(sec_left), .min(t_min), .sec_tens(t_tens), .sec_ones(t_ones),
        .wire_colors(wire_colors), .wire_cut(wire_cut),
        .btn_color(btn_color), .btn_pressed(btn_pressed), .btn_waiting(btn_waiting),
        .btn_read_show(btn_read_show), .btn_read_ev(btn_read_ev),
        .hold_bar(hold_bar), .hold_full(hold_full),
        .simon_table(simon_table), .simon_stage(simon_stage), .simon_pos(simon_pos),
        .simon_lit(simon_lit), .simon_lit_color(simon_lit_color),
        .r(VGA_R), .g(VGA_G), .b(VGA_B));

    // 7-segment and leds
    wire [6:0] seg;
    wire [1:0] n_solved = solved[0] + solved[1] + solved[2];
    timer_display u_7seg (
        .clk(clk), .rst(rst), .ms_tick(ms_tick), .title(state == S_TITLE),
        .solved_count(n_solved),
        .min(t_min), .sec_tens(t_tens), .sec_ones(t_ones),
        .an(AN), .seg(seg), .dp(DP));
    assign {CG, CF, CE, CD, CC, CB, CA} = seg;

    led_display u_led (
        .clk(clk), .title(state == S_TITLE), .armed(armed),
        .solved(solved), .strikes(strikes), .frame_cnt(frame_cnt), .led(LED));

endmodule
