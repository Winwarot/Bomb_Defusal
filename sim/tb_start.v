// start randomness: BTNC pressed at random times must reach all 150 scenario combinations
// CLKS_PER_MS = 50 shares the same factor with the 150-clock picker as the board's 25000
`timescale 1ns/1ps
module tb_start;
    localparam CPM = 50, GAMES = 2000;
    reg clk = 0, resetn = 0, btnc = 0;
    always #20 clk = ~clk;

    top #(.CLKS_PER_MS(CPM), .DEBOUNCE_MS(2)) dut (
        .CLK100MHZ(clk), .CPU_RESETN(resetn),
        .BTNC(btnc), .BTNU(1'b0), .BTNL(1'b0), .BTNR(1'b0), .BTND(1'b0), .SW(16'd0));

    integer g, n = 0, games = 0, seed = 1, seen [0:511];
    reg [9:0] layouts = 0;

    task tap; begin btnc = 1; repeat (4 * CPM) @(negedge clk); btnc = 0; repeat (4 * CPM) @(negedge clk); end endtask

    initial begin
        for (g = 0; g < 512; g = g + 1) seen[g] = 0;
        repeat (5) @(negedge clk); resetn = 1; repeat (5) @(negedge clk);
        for (g = 0; g < GAMES; g = g + 1) begin
            repeat ($unsigned($random(seed)) % 307) @(negedge clk);   // random press time
            tap;
            if (dut.state !== 2'd1) begin $display("[tb_start] FAIL (game did not start)"); $finish; end
            games = games + 1;
            layouts[dut.seed[3:0]] = 1'b1;
            if (seen[dut.seed[8:0]] == 0) n = n + 1;
            seen[dut.seed[8:0]] = 1;
            force dut.u_game.state = 2'd0; @(negedge clk); release dut.u_game.state;   // back to title
        end
        $display("[tb_start] %0d games: %0d of 150 combinations, wires layouts seen %b", games, n, layouts);
        if (n == 150) $display("[tb_start] PASS");
        else          $display("[tb_start] FAIL (only %0d combinations)", n);
        $finish;
    end
endmodule
