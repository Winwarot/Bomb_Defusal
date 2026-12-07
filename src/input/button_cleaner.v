// 2-FF sync + debounce for one button or switch
module button_cleaner #(
    parameter integer DEBOUNCE_MS = 10
)(
    input  wire clk,
    input  wire rst,
    input  wire ms_tick,
    input  wire raw,       // pin from the board
    output reg  clean,     // debounced level
    output reg  rise,      // 1-cycle pulse on press / switch up
    output reg  fall       // 1-cycle pulse on release / switch down
);
    reg sync0, sync1;
    always @(posedge clk) begin
        sync0 <= raw;
        sync1 <= sync0;
    end

    reg [7:0] cnt;
    always @(posedge clk) begin
        rise <= 1'b0;
        fall <= 1'b0;
        if (rst) begin
            clean <= 1'b0;
            cnt   <= 8'd0;
        end else if (sync1 == clean) begin
            cnt <= 8'd0;                       // no change (or it bounced back)
        end else if (ms_tick) begin
            if (cnt == DEBOUNCE_MS - 1) begin  // stable long enough: accept it
                clean <= sync1;
                rise  <=  sync1;
                fall  <= ~sync1;
                cnt   <= 8'd0;
            end else begin
                cnt <= cnt + 1'b1;
            end
        end
    end
endmodule
