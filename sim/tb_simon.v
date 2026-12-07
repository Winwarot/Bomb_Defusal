// simon on the 5 stored scenarios; expected values written here in the testbench
`timescale 1ns/1ps
module tb_simon;
    reg clk = 0, rst = 1, start = 0;
    reg [2:0]  scen_idx = 0;
    reg [3:0]  press = 0;
    reg        ms_tick = 0;
    reg        restart = 0;
    wire [1:0] table_id, stage, pos, lit_color; wire [5:0] seq;
    wire solved, mistake, lit_valid;

    simon #(.STEP_MS(9), .ON_MS(6), .GAP_MS(25), .START_DELAY_MS(15),
            .NEXT_DELAY_MS(12), .PRESS_DELAY_MS(35)) dut (
        .clk(clk), .rst(rst), .ms_tick(ms_tick), .start(start), .scen_idx(scen_idx),
        .restart(restart), .press(press),
        .table_id(table_id), .seq(seq), .stage(stage), .pos(pos),
        .solved(solved), .mistake(mistake), .lit_valid(lit_valid), .lit_color(lit_color));

    always #20 clk = ~clk;
    integer cyc = 0;
    always @(posedge clk) begin cyc = cyc + 1; ms_tick <= cyc[0]; end
    always @(posedge clk) restart <= mistake;          // same loop as game_control

    // ---------- reference (written separately from simon.v) ----------
    localparam U = 0, L = 1, R = 2, D = 3;              // button codes
    localparam RED = 0, BLUE = 1, GREEN = 2, YELLOW = 3;

    // the printed manual, row by row
    function [1:0] manual(input integer t, input integer col);
        case (t)
            0: case (col) RED: manual = U; BLUE: manual = L; GREEN: manual = R; default: manual = D; endcase
            1: case (col) RED: manual = L; BLUE: manual = D; GREEN: manual = U; default: manual = R; endcase
            default:
               case (col) RED: manual = D; BLUE: manual = R; GREEN: manual = L; default: manual = U; endcase
        endcase
    endfunction

    // scenarios as designed: table, colour 1, 2, 3, expected buttons 1, 2, 3
    integer s_tab [0:4], s_col [0:4][0:2], s_btn [0:4][0:2];
    task set_scen(input integer i, input integer t, input integer c0, input integer c1, input integer c2,
                  input integer b0, input integer b1, input integer b2);
        begin
            s_tab[i] = t;
            s_col[i][0] = c0; s_col[i][1] = c1; s_col[i][2] = c2;
            s_btn[i][0] = b0; s_btn[i][1] = b1; s_btn[i][2] = b2;
        end
    endtask
    // ------------------------------------------------------------------

    integer k, r, j, errors = 0, mistakes_seen = 0;
    always @(posedge clk) if (mistake) mistakes_seen = mistakes_seen + 1;

    task push(input [1:0] b);
        begin
            @(negedge clk) press = 4'b1 << b;
            @(negedge clk) press = 0;
            repeat (3) @(negedge clk);
        end
    endtask

    initial begin
        set_scen(0, 0, RED,    GREEN,  BLUE,   U, R, L);
        set_scen(1, 1, YELLOW, BLUE,   RED,    R, D, L);
        set_scen(2, 2, GREEN,  YELLOW, GREEN,  L, U, L);
        set_scen(3, 0, BLUE,   RED,    YELLOW, L, U, D);
        set_scen(4, 1, RED,    YELLOW, BLUE,   L, R, D);

        $dumpfile("sim/out/tb_simon.vcd");
        $dumpvars(0, tb_simon);
        repeat (4) @(negedge clk);
        rst = 0;
        for (k = 0; k < 5; k = k + 1) begin
            if (k == 1) $dumpoff;            // keep the waveform to the first case
            for (j = 0; j < 3; j = j + 1)    // scenario table must agree with the manual
                if (manual(s_tab[k], s_col[k][j]) != s_btn[k][j]) begin
                    errors = errors + 1;
                    $display("scenario %0d colour %0d: manual says %0d, table says %0d",
                             k, j + 1, manual(s_tab[k], s_col[k][j]), s_btn[k][j]);
                end

            @(negedge clk) begin scen_idx = k; start = 1; end
            @(negedge clk) start = 0;
            if (table_id !== s_tab[k] || seq[1:0] !== s_col[k][0] ||
                seq[3:2] !== s_col[k][1] || seq[5:4] !== s_col[k][2]) begin
                errors = errors + 1;
                $display("scenario %0d: table %0d/%0d seq %b", k, table_id, s_tab[k], seq);
            end
            repeat (40) @(negedge clk);      // let round 1 play once (shows lit pads in VCD)
            mistakes_seen = 0;               // wrong press: a button that is not the answer
            push(s_btn[k][0] + 1);
            if (mistakes_seen != 1 || pos != 0 || stage != 0) begin
                errors = errors + 1; $display("scenario %0d: wrong press not handled", k);
            end
            for (r = 0; r < 3; r = r + 1)     // round r+1 needs r+1 presses
                for (j = 0; j <= r; j = j + 1)
                    push(s_btn[k][j]);
            if (!solved) begin
                errors = errors + 1; $display("scenario %0d: not solved after 3 rounds (stage %0d pos %0d)", k, stage, pos);
            end
        end
        if (errors == 0) $display("[tb_simon] PASS (5 scenarios: table, sequence, wrong press, 3 rounds)");
        else             $display("[tb_simon] FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
