// LED0-2 solved, LED3-5 strikes, LED15 blinks while armed
module led_display (
    input  wire        clk,
    input  wire        title,
    input  wire        armed,
    input  wire [2:0]  solved,     // {simon, button, wires}
    input  wire [1:0]  strikes,    // 0..3
    input  wire [5:0]  frame_cnt,
    output reg  [15:0] led
);
    always @(posedge clk) begin
        led        <= 16'd0;
        led[2:0]   <= title ? 3'b000 : solved;
        led[5:3]   <= title          ? 3'b000 :
                      (strikes == 0) ? 3'b000 :
                      (strikes == 1) ? 3'b001 :
                      (strikes == 2) ? 3'b011 : 3'b111;
        led[15]    <= armed & frame_cnt[3];
    end
endmodule
