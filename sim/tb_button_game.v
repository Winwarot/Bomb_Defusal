// 3 stored scenarios x tap / hold / double
`timescale 1ns/1ps
module tb_button_game;
    localparam HOLD = 20, DBL = 15;
    reg clk = 0, rst = 1, start = 0, en = 1;
    reg [1:0] scen_idx = 0;
    reg lvl = 0, rise = 0, fall = 0;
    reg ms_tick = 0;
    wire [1:0] color, read_ev; wire solved, mistake, read_show, waiting, pressed, hold_full;
    wire [6:0] hold_bar;

    button_game #(.HOLD_MS(HOLD), .DOUBLE_MS(DBL), .SHOW_MS(30)) dut (
        .clk(clk), .rst(rst), .ms_tick(ms_tick), .start(start), .scen_idx(scen_idx),
        .en(en), .press_lvl(lvl), .press_rise(rise), .press_fall(fall),
        .color(color), .solved(solved), .mistake(mistake), .read_ev(read_ev),
        .read_show(read_show), .waiting(waiting), .pressed(pressed),
        .hold_bar(hold_bar), .hold_full(hold_full));

    always #20 clk = ~clk;
    integer cyc = 0;
    always @(posedge clk) begin cyc = cyc + 1; ms_tick <= (cyc % 4 == 0); end

    integer mistakes_seen = 0, errors = 0;
    always @(posedge clk) if (mistake) mistakes_seen = mistakes_seen + 1;

    task wait_ms(input integer n); begin repeat (n * 4) @(negedge clk); end endtask
    task press;   begin @(negedge clk) begin lvl = 1; rise = 1; end @(negedge clk) rise = 0; end endtask
    task release_btn; begin @(negedge clk) begin lvl = 0; fall = 1; end @(negedge clk) fall = 0; end endtask

    task do_tap;    begin press; wait_ms(3);        release_btn; wait_ms(DBL + 5); end endtask
    task do_hold;   begin press; wait_ms(HOLD + 5); release_btn; wait_ms(5);       end endtask
    task do_double; begin press; wait_ms(3); release_btn; wait_ms(5);
                          press; wait_ms(3); release_btn; wait_ms(5); end endtask

    task new_game(input [1:0] bits);
        begin @(negedge clk) begin scen_idx = bits; start = 1; end @(negedge clk) start = 0; end
    endtask

    // action: 0 tap, 1 hold, 2 double
    task try(input [1:0] bits, input integer action, input expect_solve);
        integer before;
        begin
            new_game(bits);
            before = mistakes_seen;
            case (action) 0: do_tap; 1: do_hold; default: do_double; endcase
            if (expect_solve && (!solved || mistakes_seen != before)) begin
                errors = errors + 1;
                $display("FAIL colour %0d action %0d should solve (solved=%b ev=%0d)", color, action, solved, read_ev);
            end
            if (!expect_solve && (solved || mistakes_seen != before + 1)) begin
                errors = errors + 1;
                $display("FAIL colour %0d action %0d should be a mistake (ev=%0d)", color, action, read_ev);
            end
        end
    endtask

    integer c, a;
    initial begin
        $dumpfile("sim/out/tb_button_game.vcd");
        $dumpvars(0, tb_button_game);
        repeat (4) @(negedge clk);
        rst = 0;
        // scenario 0 red (TAP), 1 blue (HOLD), 2 yellow (DOUBLE)
        for (c = 0; c < 3; c = c + 1) begin
            new_game(c[1:0]);
            if (color !== c[1:0]) begin errors = errors + 1; $display("FAIL scenario %0d gave colour %0d", c, color); end
            for (a = 0; a < 3; a = a + 1)
                try(c[1:0], a, c == a);
        end
        // reader must ignore BTNC while the puzzle is not selected
        new_game(2'd0); en = 0; do_tap; en = 1;
        if (solved || read_show) begin errors = errors + 1; $display("FAIL input accepted while not selected"); end

        if (errors == 0) $display("[tb_button_game] PASS (3 scenarios x 3 actions = 9 cases + disabled check)");
        else             $display("[tb_button_game] FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
