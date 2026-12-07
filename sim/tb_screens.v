// renders full frames to sim/out/*.ppm
`timescale 1ns/1ps
module tb_screens;
    reg clk = 0, rst = 1;
    always #20 clk = ~clk;

    wire [9:0] x, y; wire video_on, hs, vs; wire [5:0] fc_unused;
    vga_output u_vga (.clk(clk), .rst(rst), .x(x), .y(y), .video_on(video_on),
                      .hsync(hs), .vsync(vs), .frame_cnt(fc_unused));

    // drawer inputs (set per scene)
    reg [1:0] state = 0, sel = 0, btn_color = 0, btn_read_ev = 0;
    reg [1:0] simon_table = 0, simon_stage = 0, simon_pos = 0, simon_lit_color = 0;
    reg [2:0] solved = 0;
    reg msg = 0, flash = 0, btn_pressed = 0, btn_waiting = 0, btn_read_show = 0, hold_full = 0, simon_lit = 0;
    reg [5:0] frame_cnt = 0;
    reg [1:0] strikes = 0; reg boom_strikes = 0;
    reg [7:0] sec_left = 180;
    reg [1:0] min = 3; reg [3:0] st = 0, so = 0;
    reg [11:0] wire_colors = 0; reg [5:0] wire_cut = 0;
    reg [6:0] hold_bar = 0;
    wire [3:0] r, g, b;

    screen_drawer dut (
        .clk(clk), .x(x), .y(y), .video_on(video_on),
        .state(state), .sel(sel), .solved(solved), .msg_switches(msg), .flash(flash),
        .frame_cnt(frame_cnt), .strikes(strikes), .boom_strikes(boom_strikes), .sec_left(sec_left), .min(min), .sec_tens(st), .sec_ones(so),
        .wire_colors(wire_colors), .wire_cut(wire_cut),
        .btn_color(btn_color), .btn_pressed(btn_pressed), .btn_waiting(btn_waiting),
        .btn_read_show(btn_read_show), .btn_read_ev(btn_read_ev),
        .hold_bar(hold_bar), .hold_full(hold_full),
        .simon_table(simon_table), .simon_stage(simon_stage), .simon_pos(simon_pos),
        .simon_lit(simon_lit), .simon_lit_color(simon_lit_color),
        .r(r), .g(g), .b(b));

    task set_time(input [7:0] s);
        begin
            sec_left = s; min = s / 60; st = (s % 60) / 10; so = s % 10;
        end
    endtask

    // capture one frame; output is registered, so pair it with last cycle's (x, y)
    integer f, n;
    reg [9:0] px, py; reg pv;
    task capture(input [8*32-1:0] name);
        reg [8*64-1:0] path;
        begin
            $sformat(path, "sim/out/%0s.ppm", name);
            f = $fopen(path, "w");
            $fwrite(f, "P3\n640 480\n15\n");          // plain PPM header, 4 bits per colour
            @(posedge clk); while (!(x == 0 && y == 0)) @(posedge clk);
            pv = 0;
            for (n = 0; n < 800 * 525 + 1; n = n + 1) begin
                @(posedge clk);
                #1;
                if (pv) $fwrite(f, "%0d %0d %0d\n", r, g, b);
                pv = video_on; px = x; py = y;
            end
            $fclose(f);
            $display("[tb_screens] wrote %0s", path);
        end
    endtask

    initial begin
        repeat (3) @(posedge clk); rst = 0;

        // 1. title screen, start refused because a wire switch is up
        state = 0; msg = 1; frame_cnt = 0;
        capture("screen_title");

        // 2. armed, Wires selected, nothing cut yet, Simon showing yellow (scenarios: wires 2, button 1, simon 1)
        state = 1; msg = 0; sel = 0; solved = 3'b000; set_time(154);
        wire_colors = 12'hC87; wire_cut = 6'b000000;
        btn_color = 1; btn_pressed = 0; hold_bar = 0;
        simon_table = 1; simon_stage = 0; simon_pos = 0; simon_lit = 1; simon_lit_color = 3;
        capture("screen_armed_wires");

        // 3. armed, Button selected right after a mistake (red flash, -5)
        sel = 1; flash = 1; solved = 3'b001; strikes = 1; set_time(141); wire_cut = 6'b001000;
        btn_pressed = 0; hold_bar = 0; btn_read_show = 1; btn_read_ev = 1; simon_lit = 0;
        capture("screen_armed_mistake");

        // 4. armed, Simon selected in round 2, timer under 30 s (red)
        sel = 2; flash = 0; solved = 3'b011; strikes = 2; set_time(25); btn_read_show = 0;
        simon_stage = 1; simon_pos = 1; simon_lit = 1; simon_lit_color = 1;
        capture("screen_armed_simon");

        // 5. explosion caused by the third strike
        state = 2; set_time(38); frame_cnt = 0; strikes = 3; boom_strikes = 1;
        capture("screen_exploded");

        // 6. defused
        state = 3; solved = 3'b111; set_time(97);
        capture("screen_defused");
        $finish;
    end
endmodule
