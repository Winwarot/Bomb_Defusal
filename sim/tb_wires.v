// wire_rules on all 4096 patterns + wires on the 10 stored scenarios
// expected answers come from a reference model written here in the testbench
`timescale 1ns/1ps
module tb_wires;
    reg clk = 0, rst = 1, start = 0;
    reg [3:0]  scen_idx = 0;
    reg [5:0]  cut_req = 0;
    wire [11:0] colors; wire [5:0] cut; wire [2:0] answer; wire solved, mistake;

    wires dut (.clk(clk), .rst(rst), .start(start), .scen_idx(scen_idx),
               .cut_req(cut_req), .colors(colors), .cut(cut), .answer(answer),
               .solved(solved), .mistake(mistake));

    // rules module on its own, for the exhaustive check
    reg  [11:0] pattern = 0;
    wire [2:0]  rule_answer;
    wire_rules u_rules (.colors(pattern), .answer(rule_answer));

    always #20 clk = ~clk;   // 25 MHz

    // ---------- reference model (written separately from wire_rules.v) ----------
    localparam RED = 0, YELLOW = 1, BLUE = 2, BLACK = 3;

    function integer count_of(input [11:0] c, input integer col);
        integer i;
        begin
            count_of = 0;
            for (i = 0; i < 6; i = i + 1)
                if (c[2*i +: 2] == col) count_of = count_of + 1;
        end
    endfunction

    function integer first_of(input [11:0] c, input integer col);   // top-most, -1 if none
        integer i;
        begin
            first_of = -1;
            for (i = 5; i >= 0; i = i - 1)
                if (c[2*i +: 2] == col) first_of = i;
        end
    endfunction

    function integer last_of(input [11:0] c, input integer col);    // bottom-most, -1 if none
        integer i;
        begin
            last_of = -1;
            for (i = 0; i < 6; i = i + 1)
                if (c[2*i +: 2] == col) last_of = i;
        end
    endfunction

    // returns which rule fires (1-6) in [6:4] and the wire index (0-5) in [2:0]
    function [6:0] ref_model(input [11:0] c);
        integer rule, w;
        begin
            if (count_of(c, RED) == 0)                           begin rule = 1; w = 1;                 end
            else if (c[11:10] == YELLOW && count_of(c, RED) > 1) begin rule = 2; w = last_of(c, RED);   end
            else if (count_of(c, BLUE) == 1)                     begin rule = 3; w = first_of(c, BLUE); end
            else if (count_of(c, BLACK) > 2)                     begin rule = 4; w = first_of(c, BLACK);end
            else if (count_of(c, YELLOW) > 1)                    begin rule = 5; w = last_of(c, YELLOW);end
            else                                                 begin rule = 6; w = first_of(c, RED);  end
            ref_model = {rule[2:0], 1'b0, w[2:0]};
        end
    endfunction

    // the 10 scenarios as designed: {code, rule, cut as wire number 1-6}
    function [18:0] scenario(input integer i);
        case (i)
            0: scenario = {12'hE79, 3'd1, 4'd2};
            1: scenario = {12'h738, 3'd2, 4'd4};
            2: scenario = {12'hC87, 3'd3, 4'd4};
            3: scenario = {12'hB73, 3'd3, 4'd6};
            4: scenario = {12'hBCE, 3'd4, 4'd2};
            5: scenario = {12'hDA1, 3'd5, 4'd5};
            6: scenario = {12'h398, 3'd6, 4'd1};
            7: scenario = {12'hCD1, 3'd5, 4'd3};
            8: scenario = {12'h12D, 3'd3, 4'd3};
            default: scenario = {12'h4A3, 3'd2, 4'd5};
        endcase
    endfunction
    // ------------------------------------------------------------------------------

    integer n, errors = 0, mistakes_seen = 0, hits [1:6];
    reg [6:0]  r;
    reg [18:0] sc;

    always @(posedge clk) if (mistake) mistakes_seen = mistakes_seen + 1;

    task new_game(input [3:0] idx);
        begin
            @(negedge clk) scen_idx = idx; start = 1;
            @(negedge clk) start = 0;
        end
    endtask

    task cut_wire(input [2:0] i);
        begin
            @(negedge clk) cut_req = 6'b1 << i;
            @(negedge clk) cut_req = 0;
            @(negedge clk);
        end
    endtask

    initial begin
        for (n = 1; n <= 6; n = n + 1) hits[n] = 0;
        repeat (3) @(negedge clk);
        rst = 0;

        // 1. rules, all 4096 patterns vs the reference model
        for (n = 0; n < 4096; n = n + 1) begin
            pattern = n[11:0];
            #1;
            r = ref_model(pattern);
            hits[r[6:4]] = hits[r[6:4]] + 1;
            if (rule_answer !== r[2:0]) begin
                errors = errors + 1;
                if (errors < 10) $display("RULE MISMATCH colours=%03h dut=%0d ref=%0d", n, rule_answer, r[2:0]);
            end
        end
        $display("[tb_wires] rule check: 4096 patterns, %0d mismatches (rule use %0d %0d %0d %0d %0d %0d)",
                 errors, hits[1], hits[2], hits[3], hits[4], hits[5], hits[6]);

        // 2. the 10 stored scenarios: table agrees with the rules, DUT loads it
        for (n = 0; n < 10; n = n + 1) begin
            sc = scenario(n);
            r  = ref_model(sc[18:7]);
            if (r[6:4] !== sc[6:4] || r[2:0] + 1 !== sc[3:0]) begin
                errors = errors + 1;
                $display("scenario %0d table disagrees with rules: rule %0d cut %0d, table rule %0d cut %0d",
                         n, r[6:4], r[2:0] + 1, sc[6:4], sc[3:0]);
            end
            new_game(n[3:0]);
            if (colors !== sc[18:7] || answer + 1 !== sc[3:0]) begin
                errors = errors + 1;
                $display("scenario %0d: colours %03h/%03h cut %0d/%0d", n, colors, sc[18:7], answer + 1, sc[3:0]);
            end
        end
        $display("[tb_wires] scenario check: 10 layouts, %0d errors so far", errors);

        // 3. cut behaviour (waveform dumped from here)
        $dumpfile("sim/out/tb_wires.vcd");
        $dumpvars(0, tb_wires);
        // scenario 2: black yellow red blue red black -> one blue -> rule 3 -> wire 4 (SW3)
        new_game(4'd2);
        if (answer !== 3'd3) begin errors = errors + 1; $display("expected answer 3, got %0d", answer); end
        mistakes_seen = 0;
        cut_wire(0);                                  // wrong
        if (mistakes_seen !== 1 || solved) begin errors = errors + 1; $display("wrong cut not punished"); end
        cut_wire(0);                                  // same wire again: no effect
        if (mistakes_seen !== 1) begin errors = errors + 1; $display("double cut punished twice"); end
        cut_wire(3);                                  // right
        if (!solved || mistakes_seen !== 1) begin errors = errors + 1; $display("right cut did not solve"); end
        cut_wire(5);                                  // after solved: no mistake
        if (mistakes_seen !== 1 || cut !== 6'b101001) begin errors = errors + 1; $display("cut after solve wrong, cut=%b", cut); end

        if (errors == 0) $display("[tb_wires] PASS (4096 rule patterns, 10 scenarios, cut behaviour)");
        else             $display("[tb_wires] FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
