// 640x480 @ 60 Hz VGA timing
module vga_output (
    input  wire       clk,
    input  wire       rst,
    output reg  [9:0] x,          // 0..799
    output reg  [9:0] y,          // 0..524
    output wire       video_on,   // (x, y) is a visible pixel
    output reg        hsync,
    output reg        vsync,
    output reg  [5:0] frame_cnt
);
    localparam H_VIS = 640, H_FP = 16, H_SYNC = 96, H_TOTAL = 800;
    localparam V_VIS = 480, V_FP = 10, V_SYNC = 2,  V_TOTAL = 525;

    always @(posedge clk) begin
        if (rst) begin
            x <= 10'd0;
            y <= 10'd0;
            frame_cnt <= 6'd0;
        end else if (x == H_TOTAL - 1) begin
            x <= 10'd0;
            if (y == V_TOTAL - 1) begin
                y <= 10'd0;
                frame_cnt <= frame_cnt + 1'b1;
            end else begin
                y <= y + 1'b1;
            end
        end else begin
            x <= x + 1'b1;
        end
    end

    assign video_on = (x < H_VIS) && (y < V_VIS);

    always @(posedge clk) begin
        hsync <= ~((x >= H_VIS + H_FP) && (x < H_VIS + H_FP + H_SYNC));
        vsync <= ~((y >= V_VIS + V_FP) && (y < V_VIS + V_FP + V_SYNC));
    end
endmodule
