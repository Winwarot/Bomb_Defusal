// scenario picker: all 150 combos once per 150 clocks, indices in range, repeats
`timescale 1ns/1ps
module tb_picker;
    reg clk = 0, rst = 1;
    wire [15:0] picks;
    scenario_picker dut (.clk(clk), .rst(rst), .picks(picks));

    always #20 clk = ~clk;

    wire [3:0] w = picks[3:0];
    wire [1:0] b = picks[5:4];
    wire [2:0] s = picks[8:6];

    integer seen [0:149];
    reg [8:0] first [0:149];
    integer n, idx, errors = 0;

    initial begin
        $dumpfile("sim/out/tb_picker.vcd");
        $dumpvars(0, tb_picker);
        for (n = 0; n < 150; n = n + 1) seen[n] = 0;
        repeat (2) @(negedge clk);
        if (picks !== 16'd0) begin errors = errors + 1; $display("not 0 after reset: %h", picks); end
        rst = 0;

        for (n = 0; n < 150; n = n + 1) begin
            if (w > 9 || b > 2 || s > 4 || picks[15:9] !== 0) begin
                errors = errors + 1;
                $display("out of range at clock %0d: w=%0d b=%0d s=%0d", n, w, b, s);
            end else begin
                idx = w + 10 * b + 30 * s;
                seen[idx] = seen[idx] + 1;
            end
            first[n] = picks[8:0];
            @(negedge clk);
        end
        for (n = 0; n < 150; n = n + 1)
            if (seen[n] != 1) begin
                errors = errors + 1;
                if (errors < 10) $display("combo w=%0d b=%0d s=%0d seen %0d times", n % 10, (n / 10) % 3, n / 30, seen[n]);
            end
        $display("[tb_picker] 150 clocks: %0d distinct combos", 150 - errors);

        for (n = 0; n < 150; n = n + 1) begin       // second lap must match the first
            if (picks[8:0] !== first[n]) begin
                errors = errors + 1;
                if (errors < 10) $display("no repeat at clock %0d", 150 + n);
            end
            @(negedge clk);
        end

        if (errors == 0) $display("[tb_picker] PASS (150 combos once each, in range, repeats from clock 150)");
        else             $display("[tb_picker] FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
