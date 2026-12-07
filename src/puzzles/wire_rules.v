// manual rules: which wire to cut (0 = top, SW0). first match wins
module wire_rules (
    input  wire [11:0] colors,     // 2 bits per wire, wire 1 = [1:0]
    output reg  [2:0]  answer
);
    localparam [1:0] RED = 2'd0, YELLOW = 2'd1, BLUE = 2'd2, BLACK = 2'd3;

    integer i;
    reg [2:0] n_red, n_yel, n_blu, n_blk;
    reg [2:0] first_red, last_red, first_blu, first_blk, last_yel;

    always @* begin
        n_red = 0; n_yel = 0; n_blu = 0; n_blk = 0;
        first_red = 0; last_red = 0; first_blu = 0; first_blk = 0; last_yel = 0;
        for (i = 0; i < 6; i = i + 1) begin
            case (colors[2*i +: 2])
                RED:    begin if (n_red == 0) first_red = i; last_red = i; n_red = n_red + 1; end
                YELLOW: begin last_yel = i; n_yel = n_yel + 1; end
                BLUE:   begin if (n_blu == 0) first_blu = i; n_blu = n_blu + 1; end
                BLACK:  begin if (n_blk == 0) first_blk = i; n_blk = n_blk + 1; end
            endcase
        end
        if      (n_red == 0)                           answer = 3'd1;
        else if (colors[11:10] == YELLOW && n_red > 1) answer = last_red;
        else if (n_blu == 1)                           answer = first_blu;
        else if (n_blk > 2)                            answer = first_blk;
        else if (n_yel > 1)                            answer = last_yel;
        else                                           answer = first_red;
    end
endmodule
