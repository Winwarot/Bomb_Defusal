// full game test through the board pins (compile with -DSIM)
`timescale 1ns/1ps
module tb_top;
    localparam CPM = 4;                 // clocks per ms in this test
    reg clk = 0, resetn = 0;
    reg btnc = 0, btnu = 0, btnl = 0, btnr = 0, btnd = 0;
    reg [15:0] sw = 0;
    wire [15:0] led; wire [7:0] an; wire [3:0] vr, vg, vb;
    wire ca, cb, cc, cd, ce, cf, cg, dp, hs, vs;

    top #(.CLKS_PER_MS(CPM), .DEBOUNCE_MS(3)) dut (
        .CLK100MHZ(clk), .CPU_RESETN(resetn),
        .BTNC(btnc), .BTNU(btnu), .BTNL(btnl), .BTNR(btnr), .BTND(btnd),
        .SW(sw), .LED(led),
        .CA(ca), .CB(cb), .CC(cc), .CD(cd), .CE(ce), .CF(cf), .CG(cg), .DP(dp), .AN(an),
        .VGA_R(vr), .VGA_G(vg), .VGA_B(vb), .VGA_HS(hs), .VGA_VS(vs));

    always #20 clk = ~clk;              // 25 MHz (SIM bypasses the MMCM)

    integer errors = 0;
    task fail(input [8*60-1:0] msg); begin errors = errors + 1; $display("FAIL @%0t: %0s", $time, msg); end endtask
    task wait_ms(input integer n); begin repeat (n * CPM) @(negedge clk); end endtask

    // board actions
    task tap_c;    begin btnc = 1; wait_ms(20); btnc = 0; wait_ms(20); end endtask
    task set_sw(input integer i, input v); begin sw[i] = v; wait_ms(10); end endtask
    task press_dir(input [1:0] b);      // 0 U, 1 L, 2 R, 3 D
        begin
            case (b) 0: btnu = 1; 1: btnl = 1; 2: btnr = 1; 3: btnd = 1; endcase
            wait_ms(20);
            btnu = 0; btnl = 0; btnr = 0; btnd = 0;
            wait_ms(20);
        end
    endtask

    // manual tables, written again here (independent of simon.v)
    function [1:0] manual_btn(input [1:0] t, input [1:0] col);
        reg [7:0] row;
        begin
            case (t) 2'd0: row = 8'b11_10_01_00;   // yellow green blue red -> D R L U
                     2'd1: row = 8'b10_00_11_01;   // -> R U D L
                     default: row = 8'b00_01_10_11; // -> U L R D
            endcase
            manual_btn = row[2*col +: 2];
        end
    endfunction

    // scenario tables, written again here (independent of the puzzle ROMs)
    function [14:0] wire_scen(input [3:0] i);     // {code[11:0], answer[2:0]}
        case (i)
            0: wire_scen = {12'hE79, 3'd1};  1: wire_scen = {12'h738, 3'd3};
            2: wire_scen = {12'hC87, 3'd3};  3: wire_scen = {12'hB73, 3'd5};
            4: wire_scen = {12'hBCE, 3'd1};  5: wire_scen = {12'hDA1, 3'd4};
            6: wire_scen = {12'h398, 3'd0};  7: wire_scen = {12'hCD1, 3'd2};
            8: wire_scen = {12'h12D, 3'd2};  default: wire_scen = {12'h4A3, 3'd4};
        endcase
    endfunction
    function [7:0] simon_scen(input [2:0] i);     // {table[1:0], seq[5:0]}
        case (i)
            0: simon_scen = {2'd0, 6'b011000};  1: simon_scen = {2'd1, 6'b000111};
            2: simon_scen = {2'd2, 6'b101110};  3: simon_scen = {2'd0, 6'b110001};
            default: simon_scen = {2'd1, 6'b011100};
        endcase
    endfunction

    task check_picks;
        reg [3:0] wi; reg [1:0] bi; reg [2:0] si;
        begin
            wi = dut.seed[3:0]; bi = dut.seed[5:4]; si = dut.seed[8:6];
            $display("[tb_top]   scenarios: wires %0d, button %0d, simon %0d", wi, bi, si);
            if (wi > 9 || bi > 2 || si > 4 || dut.seed[15:9] !== 0) fail("scenario index out of range");
            if ({dut.u_wires.colors, dut.wire_answer} !== wire_scen(wi)) fail("wires layout/answer not from scenario table");
            if (dut.btn_color !== bi) fail("button colour not from scenario table");
            if ({dut.simon_table, dut.u_simon.seq} !== simon_scen(si)) fail("simon table/sequence not from scenario table");
        end
    endtask

    // 7-segment decoder (reads the multiplexed display)
    reg [4:0] shown [0:7];
    function [4:0] seg2num(input [6:0] s);     // s = active-low {g..a}
        case (~s)
            7'b0111111: seg2num = 0; 7'b0000110: seg2num = 1; 7'b1011011: seg2num = 2;
            7'b1001111: seg2num = 3; 7'b1100110: seg2num = 4; 7'b1101101: seg2num = 5;
            7'b1111101: seg2num = 6; 7'b0000111: seg2num = 7; 7'b1111111: seg2num = 8;
            7'b1101111: seg2num = 9; 7'b1000000: seg2num = 5'h11; default: seg2num = 5'h10;
        endcase
    endfunction
    integer d;
    always @(posedge clk)
        for (d = 0; d < 8; d = d + 1)
            if (an == ~(8'b1 << d)) shown[d] <= seg2num({cg, cf, ce, cd, cc, cb, ca});

    // VGA sync period check
    integer hs_last = 0, vs_last = 0, hs_bad = 0, vs_bad = 0, hs_n = 0, vs_n = 0, now = 0;
    reg hs_d = 1, vs_d = 1;
    always @(posedge clk) begin
        now = now + 1;
        hs_d <= hs; vs_d <= vs;
        if (hs_d && !hs) begin if (hs_n > 0 && now - hs_last != 800)    hs_bad = hs_bad + 1; hs_last = now; hs_n = hs_n + 1; end
        if (vs_d && !vs) begin if (vs_n > 0 && now - vs_last != 420000) vs_bad = vs_bad + 1; vs_last = now; vs_n = vs_n + 1; end
    end

    integer r, j, before, t0;
    reg [2:0] right_wire; reg [1:0] col, tbl; reg [5:0] seq;

    initial begin
        $dumpfile("sim/out/tb_top.vcd");
        $dumpvars(1, tb_top);
        $dumpvars(1, dut.u_game);
        wait_ms(5); resetn = 1; wait_ms(5);
        if (dut.state !== 0) fail("not in TITLE after reset");

        // game 1
        set_sw(3, 1);                         // a wire switch is up
        tap_c;
        if (dut.state !== 0 || !dut.msg_switches) fail("start not refused with SW3 up");
        set_sw(3, 0);
        if (dut.msg_switches) fail("message not cleared");
        tap_c;
        if (dut.state !== 1) fail("game did not start");
        $display("[tb_top] game 1 seed = %04h", dut.seed);
        check_picks;
        wait_ms(1500);                        // let the clock run a little
        if (shown[3] !== 0 || shown[2] !== dut.t_min || shown[1] !== dut.t_tens || shown[0] !== dut.t_ones)
            fail("7-segment does not match timer");
        if (shown[7] !== 0) fail("7-segment solved count wrong");

        // Wires (SW15 SW14 = 00)
        right_wire = dut.wire_answer;
        before = dut.sec_left;
        set_sw((right_wire + 1) % 6, 1);      // wrong wire first
        if (dut.sec_left > before - 5) fail("wrong wire did not cost 5 s");
        if (!dut.flash) fail("no red flash after mistake");
        set_sw(right_wire, 1);
        if (!led[0]) fail("LED0 not on after right wire");
        if (dut.strikes !== 1 || led[5:3] !== 3'b001) fail("strike 1 not counted / LED3");
        $display("[tb_top] wires solved (right wire SW%0d), time left %0d s", right_wire, dut.sec_left);

        // Button (01)
        set_sw(14, 1);
        case (dut.btn_color)
            2'd0: begin btnc = 1; wait_ms(50);  btnc = 0; wait_ms(600); end           // TAP
            2'd1: begin btnc = 1; wait_ms(700); btnc = 0; wait_ms(100); end           // HOLD
            2'd2: begin btnc = 1; wait_ms(40); btnc = 0; wait_ms(60);                 // DOUBLE
                        btnc = 1; wait_ms(40); btnc = 0; wait_ms(100); end
        endcase
        if (!led[1]) fail("LED1 not on after button");
        $display("[tb_top] button solved (colour %0d)", dut.btn_color);

        // Simon (10)
        set_sw(14, 0); set_sw(15, 1);
        tbl = dut.simon_table; seq = dut.u_simon.seq;
        for (r = 0; r < 3; r = r + 1) begin
            wait_ms(1500);                    // watch the round
            for (j = 0; j <= r; j = j + 1)
                press_dir(manual_btn(tbl, seq[2*j +: 2]));
        end
        wait_ms(5);
        if (!led[2]) fail("LED2 not on after Simon");
        if (dut.state !== 3) fail("not DEFUSED after 3 puzzles");
        $display("[tb_top] simon solved (table %0d), state DEFUSED, time left %0d s", tbl + 1, dut.sec_left);
        t0 = dut.sec_left; wait_ms(3000);
        if (dut.sec_left !== t0) fail("timer not frozen after defuse");
        if (shown[7] !== 3) fail("7-segment does not show 3 solved");

        // game 2
        tap_c;
        if (dut.state !== 0) fail("BTNC did not return to TITLE");
        for (j = 0; j < 6; j = j + 1) sw[j] = 0;
        sw[15] = 0; wait_ms(10);
        repeat (3) @(negedge clk);            // shift the press so another scenario is picked
        tap_c;
        if (dut.state !== 1) fail("game 2 did not start");
        if (dut.sec_left !== 180 || led[2:0] !== 0) fail("game 2 not reset");
        $display("[tb_top] game 2 seed = %04h, waiting for time out...", dut.seed);
        check_picks;
        wait_ms(181000);
        if (dut.state !== 2) fail("not EXPLODED after 3:00");
        else $display("[tb_top] timer reached 0:00 -> EXPLODED");
        if (dut.boom_strikes) fail("time-out explosion marked as strikes");
        tap_c;
        if (dut.state !== 0) fail("BTNC did not return to TITLE after explosion");

        // game 3: three strikes
        repeat (7) @(negedge clk);
        tap_c;
        if (dut.state !== 1 || dut.strikes !== 0) fail("game 3 did not start clean");
        $display("[tb_top] game 3 seed = %04h, cutting three wrong wires...", dut.seed);
        check_picks;
        right_wire = dut.wire_answer;
        r = 0;
        for (j = 0; j < 6; j = j + 1)
            if (j != right_wire && r < 3) begin
                set_sw(j, 1);
                r = r + 1;
                if (r < 3 && dut.state !== 1) fail("exploded before the third strike");
            end
        if (dut.state !== 2 || !dut.boom_strikes) fail("third strike did not explode the bomb");
        else $display("[tb_top] third wrong wire -> EXPLODED by strikes, LEDs %b", led[5:3]);
        if (led[5:3] !== 3'b111) fail("LED3-5 not all on after 3 strikes");
        tap_c;
        if (dut.state !== 0) fail("BTNC did not return to TITLE after strikes");
        for (j = 0; j < 6; j = j + 1) sw[j] = 0;
        wait_ms(10);

        repeat (900000) @(negedge clk);       // make sure at least 2 whole frames were seen
        $display("[tb_top] VGA: %0d lines, %0d frames checked, %0d bad line periods, %0d bad frame periods",
                 hs_n, vs_n, hs_bad, vs_bad);
        if (hs_bad || vs_bad || vs_n < 2) fail("VGA sync timing wrong");

        if (errors == 0) $display("[tb_top] PASS");
        else             $display("[tb_top] FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
