// countdown, digits, penalty, time up
`timescale 1ns/1ps
module tb_timer;
    reg clk = 0, rst = 1, load = 0, run = 0, penalty = 0;
    wire ms_tick = 1'b1;
    wire [7:0] sec_left; wire time_up; wire [1:0] min; wire [3:0] st, so;

    timer dut (.clk(clk), .rst(rst), .ms_tick(ms_tick), .load(load), .run(run),
               .penalty(penalty), .sec_left(sec_left), .time_up(time_up),
               .min(min), .sec_tens(st), .sec_ones(so));
    always #20 clk = ~clk;

    integer errors = 0;
    task check(input [7:0] s, input [1:0] m, input [3:0] t, input [3:0] o);
        if (sec_left !== s || min !== m || st !== t || so !== o) begin
            errors = errors + 1;
            $display("expected %0d (%0d:%0d%0d) got %0d (%0d:%0d%0d)", s, m, t, o, sec_left, min, st, so);
        end
    endtask
    task seconds(input integer n); begin repeat (n * 1000) @(negedge clk); end endtask
    task pen; begin @(negedge clk) penalty = 1; @(negedge clk) penalty = 0; end endtask

    initial begin
        $dumpfile("sim/out/tb_timer.vcd");
        $dumpvars(0, tb_timer);
        repeat (3) @(negedge clk); rst = 0;
        @(negedge clk) load = 1; @(negedge clk) begin load = 0; run = 1; end
        check(180, 3, 0, 0);
        seconds(1);   check(179, 2, 5, 9);
        seconds(58);  check(121, 2, 0, 1);
        pen;          check(116, 1, 5, 6);              // -5 s
        run = 0; seconds(3); check(116, 1, 5, 6);       // frozen when not running
        run = 1; seconds(110); check(6, 0, 0, 6);
        pen;          check(1, 0, 0, 1);
        pen;          check(0, 0, 0, 0);                // never below zero
        if (!time_up) begin errors = errors + 1; $display("time_up not set"); end
        if (errors == 0) $display("[tb_timer] PASS");
        else             $display("[tb_timer] FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
