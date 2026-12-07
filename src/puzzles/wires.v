// wires puzzle: 10 stored layouts, answer from the manual rules
module wires (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,        // new_game pulse
    input  wire [3:0]  scen_idx,     // 0-9
    input  wire [5:0]  cut_req,      // switch-up pulses, already gated by puzzle_switch
    output reg  [11:0] colors,
    output reg  [5:0]  cut,
    output reg  [2:0]  answer,
    output reg         solved,
    output reg         mistake
);
    // 00 red, 01 yellow, 10 blue, 11 black; wire 1 (top) = [1:0]
    function [11:0] wire_rom;
        input [3:0] idx;
        begin
            case (idx)
                4'd0: wire_rom = 12'hE79;  // Y B K Y B K  rule 1 -> wire 2
                4'd1: wire_rom = 12'h738;  // R B K R K Y  rule 2 -> wire 4
                4'd2: wire_rom = 12'hC87;  // K Y R B R K  rule 3 -> wire 4
                4'd3: wire_rom = 12'hB73;  // K R K Y K B  rule 3 -> wire 6
                4'd4: wire_rom = 12'hBCE;  // B K R K K B  rule 4 -> wire 2
                4'd5: wire_rom = 12'hDA1;  // Y R B B Y K  rule 5 -> wire 5
                4'd6: wire_rom = 12'h398;  // R B Y B K R  rule 6 -> wire 1
                4'd7: wire_rom = 12'hCD1;  // Y R Y K R K  rule 5 -> wire 3
                4'd8: wire_rom = 12'h12D;  // Y K B R Y R  rule 3 -> wire 3
                4'd9: wire_rom = 12'h4A3;  // K R B B R Y  rule 2 -> wire 5
                default: wire_rom = 12'hE79;
            endcase
        end
    endfunction

    wire [11:0] layout = wire_rom(scen_idx);
    wire [2:0]  answer_next;
    wire_rules u_rules (.colors(layout), .answer(answer_next));

    // first new cut this cycle
    reg       req_valid;
    reg [2:0] req_idx;
    integer k;
    always @* begin
        req_valid = 1'b0;
        req_idx   = 3'd0;
        for (k = 5; k >= 0; k = k - 1)
            if (cut_req[k] && !cut[k]) begin
                req_valid = 1'b1;
                req_idx   = k;
            end
    end

    always @(posedge clk) begin
        mistake <= 1'b0;
        if (rst) begin
            colors <= 12'd0;
            cut    <= 6'd0;
            answer <= 3'd0;
            solved <= 1'b0;
        end else if (start) begin
            colors <= layout;
            answer <= answer_next;
            cut    <= 6'd0;
            solved <= 1'b0;
        end else if (req_valid) begin
            cut[req_idx] <= 1'b1;
            if (!solved) begin
                if (req_idx == answer) solved  <= 1'b1;
                else                   mistake <= 1'b1;
            end
        end
    end
endmodule
