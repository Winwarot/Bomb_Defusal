// 3:00 countdown, loses 5 s on each penalty
module timer #(
    parameter integer START_SEC   = 180,
    parameter integer PENALTY_SEC = 5
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       ms_tick,
    input  wire       load,       // new game: reload START_SEC
    input  wire       run,        // count only in the ARMED state
    input  wire       penalty,    // 1-cycle pulse on a mistake
    output reg  [7:0] sec_left,
    output wire       time_up,
    output reg  [1:0] min,        // 0..3
    output reg  [3:0] sec_tens,   // 0..5
    output reg  [3:0] sec_ones    // 0..9
);
    reg [9:0] ms_cnt;             // 0..999

    always @(posedge clk) begin
        if (rst || load) begin
            sec_left <= START_SEC;
            ms_cnt   <= 10'd0;
        end else if (run) begin
            if (penalty) begin
                sec_left <= (sec_left > PENALTY_SEC) ? sec_left - PENALTY_SEC : 8'd0;
            end else if (ms_tick && sec_left != 8'd0) begin
                if (ms_cnt == 10'd999) begin
                    ms_cnt   <= 10'd0;
                    sec_left <= sec_left - 1'b1;
                end else begin
                    ms_cnt <= ms_cnt + 1'b1;
                end
            end
        end
    end

    assign time_up = (sec_left == 8'd0);

    // seconds -> M:SS (range is small, so just compare)
    reg [7:0] rem;
    always @* begin
        if      (sec_left >= 8'd180) begin min = 2'd3; rem = sec_left - 8'd180; end
        else if (sec_left >= 8'd120) begin min = 2'd2; rem = sec_left - 8'd120; end
        else if (sec_left >= 8'd60)  begin min = 2'd1; rem = sec_left - 8'd60;  end
        else                         begin min = 2'd0; rem = sec_left;          end

        if      (rem >= 8'd50) begin sec_tens = 4'd5; sec_ones = rem - 8'd50; end
        else if (rem >= 8'd40) begin sec_tens = 4'd4; sec_ones = rem - 8'd40; end
        else if (rem >= 8'd30) begin sec_tens = 4'd3; sec_ones = rem - 8'd30; end
        else if (rem >= 8'd20) begin sec_tens = 4'd2; sec_ones = rem - 8'd20; end
        else if (rem >= 8'd10) begin sec_tens = 4'd1; sec_ones = rem - 8'd10; end
        else                   begin sec_tens = 4'd0; sec_ones = rem[3:0];    end
    end
endmodule
