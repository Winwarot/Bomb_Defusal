// 100 MHz -> 25 MHz with an MMCM, reset sync and a 1 ms tick
// build with -DSIM to bypass the MMCM in simulation
module clock_divider #(
    parameter integer CLKS_PER_MS = 25000     // 25 MHz / 1 kHz
)(
    input  wire clk100,      // 100 MHz board clock (25 MHz in SIM)
    input  wire rst_btn_n,   // CPU_RESETN, active low
    output wire clk25,       // system + pixel clock
    output reg  rst,         // synchronous, active high
    output reg  ms_tick      // 1-cycle pulse every 1 ms
);

`ifdef SIM
    assign clk25 = clk100;
    wire locked = 1'b1;
`else
    wire clk_fb, clk25_unbuf, locked;
    // 100 * 10 / 40 = 25 MHz
    MMCME2_BASE #(
        .CLKIN1_PERIOD   (10.0),
        .DIVCLK_DIVIDE   (1),
        .CLKFBOUT_MULT_F (10.0),
        .CLKOUT0_DIVIDE_F(40.0)
    ) u_mmcm (
        .CLKIN1  (clk100),
        .CLKFBIN (clk_fb),
        .CLKFBOUT(clk_fb),
        .CLKOUT0 (clk25_unbuf),
        .LOCKED  (locked),
        .PWRDWN  (1'b0),
        .RST     (1'b0)
    );
    BUFG u_bufg (.I(clk25_unbuf), .O(clk25));
`endif

    // async assert, sync release
    wire arst = ~rst_btn_n | ~locked;
    reg  rst_meta;
    always @(posedge clk25 or posedge arst) begin
        if (arst) begin
            rst_meta <= 1'b1;
            rst      <= 1'b1;
        end else begin
            rst_meta <= 1'b0;
            rst      <= rst_meta;
        end
    end

    // 1 ms tick
    reg [$clog2(CLKS_PER_MS)-1:0] cnt;
    always @(posedge clk25) begin
        if (rst) begin
            cnt     <= 0;
            ms_tick <= 1'b0;
        end else if (cnt == CLKS_PER_MS - 1) begin
            cnt     <= 0;
            ms_tick <= 1'b1;
        end else begin
            cnt     <= cnt + 1'b1;
            ms_tick <= 1'b0;
        end
    end

endmodule
