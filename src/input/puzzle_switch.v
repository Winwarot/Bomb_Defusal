// SW15 SW14 pick the puzzle, inputs only reach that one
module puzzle_switch (
    input  wire       armed,
    input  wire       sw15,
    input  wire       sw14,
    input  wire [5:0] sw_rise,        // SW0-SW5 pushed up (= cut)
    input  wire       btnc_lvl,
    input  wire       btnc_rise,
    input  wire       btnc_fall,
    input  wire       btnu_rise,
    input  wire       btnl_rise,
    input  wire       btnr_rise,
    input  wire       btnd_rise,
    output wire [1:0] sel,
    output wire [5:0] wire_cut,       // to wires.v
    output wire       btn_en,         // to button_game.v
    output wire       btn_lvl,
    output wire       btn_rise,
    output wire       btn_fall,
    output wire [3:0] simon_press     // to simon.v
);
    assign sel = {sw15, sw14};

    wire to_wires  = armed && (sel == 2'd0);
    wire to_button = armed && (sel == 2'd1);
    wire to_simon  = armed && (sel == 2'd2);

    assign wire_cut    = to_wires ? sw_rise : 6'b0;

    assign btn_en      = to_button;
    assign btn_lvl     = to_button & btnc_lvl;
    assign btn_rise    = to_button & btnc_rise;
    assign btn_fall    = to_button & btnc_fall;

    assign simon_press = to_simon ? {btnd_rise, btnr_rise, btnl_rise, btnu_rise} : 4'b0;
endmodule
