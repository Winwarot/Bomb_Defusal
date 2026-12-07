// picks one stored scenario per puzzle
// odometer: w 0-9 every clock, b 0-2 when w wraps, s 0-4 when b wraps
// 10*3*5 = 150 combos, repeats every 150 clocks (6 us), no % or divider
module scenario_picker (
    input  wire        clk,
    input  wire        rst,
    output wire [15:0] picks       // {7'd0, s[2:0], b[1:0], w[3:0]}
);
    reg [3:0] w_idx;
    reg [1:0] b_idx;
    reg [2:0] s_idx;

    wire w_wrap = (w_idx == 4'd9);
    wire b_wrap = (b_idx == 2'd2);

    always @(posedge clk) begin
        if (rst) begin
            w_idx <= 4'd0;
            b_idx <= 2'd0;
            s_idx <= 3'd0;
        end else begin
            w_idx <= w_wrap ? 4'd0 : w_idx + 1'b1;
            if (w_wrap) begin
                b_idx <= b_wrap ? 2'd0 : b_idx + 1'b1;
                if (b_wrap)
                    s_idx <= (s_idx == 3'd4) ? 3'd0 : s_idx + 1'b1;
            end
        end
    end

    assign picks = {7'd0, s_idx, b_idx, w_idx};
endmodule
