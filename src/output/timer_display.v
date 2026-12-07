// 7-segment: solved count on the left, M.SS on the right
module timer_display (
    input  wire       clk,
    input  wire       rst,
    input  wire       ms_tick,
    input  wire       title,          // show "----"
    input  wire [1:0] solved_count,
    input  wire [1:0] min,
    input  wire [3:0] sec_tens,
    input  wire [3:0] sec_ones,
    output reg  [7:0] an,
    output reg  [6:0] seg,
    output reg        dp
);
    localparam [4:0] BLANK = 5'h10, DASH = 5'h11;

    reg [2:0] digit;
    always @(posedge clk) begin
        if (rst)          digit <= 3'd0;
        else if (ms_tick) digit <= digit + 1'b1;
    end

    reg [4:0] code;
    always @* begin
        if (title) begin
            code = (digit <= 3'd3) ? DASH : BLANK;
        end else begin
            case (digit)
                3'd0: code = {1'b0, sec_ones};
                3'd1: code = {1'b0, sec_tens};
                3'd2: code = {3'b000, min};
                3'd3: code = 5'd0;                  // minutes tens is always 0
                3'd7: code = {3'b000, solved_count};
                default: code = BLANK;
            endcase
        end
    end

    reg [6:0] pattern;   // active high {g,f,e,d,c,b,a}
    always @* begin
        case (code)
            5'd0: pattern = 7'b0111111;  5'd1: pattern = 7'b0000110;
            5'd2: pattern = 7'b1011011;  5'd3: pattern = 7'b1001111;
            5'd4: pattern = 7'b1100110;  5'd5: pattern = 7'b1101101;
            5'd6: pattern = 7'b1111101;  5'd7: pattern = 7'b0000111;
            5'd8: pattern = 7'b1111111;  5'd9: pattern = 7'b1101111;
            DASH: pattern = 7'b1000000;
            default: pattern = 7'b0000000;
        endcase
    end

    always @(posedge clk) begin
        an  <= ~(8'b1 << digit);
        seg <= ~pattern;
        dp  <= ~(!title && digit == 3'd2);     // dot between minutes and seconds
    end
endmodule
