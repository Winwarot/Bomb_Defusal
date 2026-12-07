# Bomb Defusal — CPE222 Final Project (Group G16)

A two-player bomb-defusing game in Verilog for the **Digilent Nexys A7-100T**, inspired by *Keep Talking and Nobody Explodes*.
The board is the bomb. The **Defuser** watches the VGA monitor and works the switches and buttons; the **Expert** reads the printed defusal manual and cannot see the screen. They have **3:00** to solve three puzzles by talking. Each mistake costs **5 seconds** and a strike; **3 strikes** and the bomb explodes.

![Game screen](docs/images/screen_armed_wires.png)

## Team

| Member | Student ID | Responsibilities |
|---|---|---|
| Kamonsit Pungprawat | 68070503409 | Display and pixel clock (`vga_output.v`, `screen_drawer.v`, `font_rom.v`, `text_rom.v`, `clock_divider.v`) |
| Nicharee Surakavanichakorn | 68070503423 | Wires, timer, LEDs (`wires.v`, `wire_rules.v`, `timer.v`, `timer_display.v`, `led_display.v`) |
| Pakornyos Siriakaravin | 68070503435 | Game core and integration (`top.v`, `scenario_picker.v`, `game_control.v`, XDC) |
| Panyaphat Pipatsaraphan | 68070503438 | Button, Simon Says, input (`button_cleaner.v`, `puzzle_switch.v`, `button_game.v`, `simon.v`) |

## How to play

1. Push **SW0–SW5 down**, then press **BTNC** on the title screen. At that moment a free-running counter picks one stored scenario for each puzzle (10 Wires layouts, 3 Button colours, 5 Simon sequences).
2. Choose a puzzle with **SW15 SW14**: `00` Wires, `01` Button, `10` Simon Says. A yellow frame marks the selected puzzle.
3. Solve all three before the clock (monitor + 7-segment) reaches 0:00. LED0–LED2 light as each puzzle is solved; LED3–LED5 count strikes.

| Puzzle | Controls | Rule summary (full rules in the manual) |
|---|---|---|
| Wires | SW0–SW5 (push **up** = cut) | One of 10 stored layouts of six wires (red/yellow/blue/black). Six ordered rules decide which wire to cut. |
| Button | BTNC | One of 3 colours. Red = tap, blue = hold (≥ 0.5 s), yellow = double press (within 0.4 s). |
| Simon Says | BTNU/L/R/D | One of 5 stored sequences. Colours flash; the screen shows TABLE 1–3; the manual table maps each colour to a button. 3 rounds, 1–3 colours. |

**CPU_RESET** returns to the title screen at any time.

## Board I/O

| Resource | Use |
|---|---|
| CLK100MHZ | MMCM → 25 MHz system/pixel clock |
| CPU_RESETN | reset to title screen |
| BTNC | start / Button puzzle / return to title |
| BTNU, BTNL, BTNR, BTND | Simon Says answers |
| SW0–SW5 | the six wires |
| SW14, SW15 | puzzle select |
| VGA | 640×480 @ 60 Hz, 12-bit colour |
| 7-segment | solved count (left digit) and M.SS time |
| LED0–LED2 | puzzle solved |
| LED3–LED5 | strikes (mistakes this game) |
| LED15 | blinks while armed |

## Repository layout

```
src/
  top.v                 top level, wires everything together
  core/  clock_divider.v  scenario_picker.v  game_control.v  timer.v
  input/ button_cleaner.v  puzzle_switch.v
  puzzles/ wires.v  wire_rules.v  button_game.v  simon.v
  output/ vga_output.v  screen_drawer.v  font_rom.v  text_rom.v  text_defs.vh  timer_display.v  led_display.v
constraints/nexys_a7.xdc
sim/   tb_picker.v  tb_wires.v  tb_button_game.v  tb_simon.v  tb_timer.v  tb_top.v  tb_start.v  tb_screens.v  run_all.sh
tools/ build.tcl
docs/images/            simulated screen capture
```

## Build and program (Vivado)

**GUI**
1. Create an RTL project for part `xc7a100tcsg324-1` (Nexys A7-100T).
2. Add every `.v` file under `src/` (and `src/output/text_defs.vh`) as design sources, and `constraints/nexys_a7.xdc` as the constraint.
3. Set `top` as the top module. If Vivado cannot find `text_defs.vh`, add `src/output` under *Settings → General → Verilog options → Include directories*.
4. Run Synthesis → Implementation → Generate Bitstream, then *Open Hardware Manager → Program Device*.

**Batch**
```
vivado -mode batch -source tools/build.tcl     # writes build/bomb_defusal.bit
```

Keep the top-level parameters at their defaults (`CLKS_PER_MS = 25000`, `DEBOUNCE_MS = 10`) for the board; the testbenches override them only to make simulation fast.

## Simulation

The testbenches need only Icarus Verilog (`iverilog`). Every expected answer is computed by a reference model written in Verilog inside the testbench, separately from the design.

```
bash sim/run_all.sh            # 7 testbenches, prints PASS/FAIL
bash sim/run_all.sh screens    # also renders the VGA frames to sim/out/*.ppm
```

| Testbench | What it checks |
|---|---|
| `tb_picker` | 150 clocks from reset: every (wires, button, simon) combination appears exactly once, indices stay in range, pattern repeats from clock 150 |
| `tb_wires` | `wire_rules` on all 4096 colour patterns against a reference model in the testbench (count/first/last helpers); the 10 stored layouts and answers; wrong/right/repeat cuts |
| `tb_button_game` | 3 scenarios × 3 press styles (only the matching one solves); input ignored when not selected |
| `tb_simon` | all 5 scenarios: table and sequence vs the testbench's copy of the scenarios and manual tables, wrong press → mistake + restart, 3 rounds → solved |
| `tb_timer` | 3:00 countdown, M:SS digits, −5 s penalty, freeze, never below 0 |
| `tb_top` | three full games through the board pins: refused start, mistake, defuse, time-up explosion, 3-strikes explosion; picked scenarios checked against an independent copy of the tables; 7-segment value; VGA sync periods |
| `tb_start` | 2,000 games started at random times: all 150 scenario combinations are reached |
| `tb_screens` | renders title / armed / mistake / Simon / explosion / defused frames |

`clock_divider.v` uses the Xilinx `MMCME2_BASE` primitive. Compile with `-DSIM` and it passes the clock straight through instead.

## Scenarios

| Puzzle | Scenarios | Stored in | Picked by |
|---|---|---|---|
| Wires | 10 layouts, every rule used, answers on all six wires | `wire_rom()` in `wires.v` | `seed[3:0]` |
| Button | red / blue / yellow (⅓ each) | index = colour in `button_game.v` | `seed[5:4]` |
| Simon Says | 5 (table + 3 colours) | `scen_table()` / `scen_seq()` in `simon.v` | `seed[8:6]` |

`tb_wires` and `tb_simon` hold their own copy of these tables, check each stored answer against the rules / manual first, and then check that the hardware loads the same values.

## Third-party code and references

No third-party HDL is copied into this repository. The following were used as references:

1. *Keep Talking and Nobody Explodes*, Steel Crate Games, 2015 — the original game idea. Our puzzles, rules and manual are our own.
2. "Keep Talking and Nobody's FPGA Explodes", MIT 6.111 final project, 2016 — https://fpga.mit.edu/videos/2016/team11/report.pdf
3. "Kaboom", MIT 6.111 final project, 2020 — https://fpga.mit.edu/videos/2020/team21/report.pdf
4. Digilent, *Nexys A7 Reference Manual* and *Nexys-A7-100T-Master.xdc* (pin names and numbers in `constraints/nexys_a7.xdc`).
5. P. P. Chu, *FPGA Prototyping by Verilog Examples*, Wiley, 2008 — VGA synchronisation and text-display technique.
6. AMD Xilinx, *7 Series FPGAs Clocking Resources User Guide* (UG472) — `MMCME2_BASE` settings.

The 5×7 font in `font_rom.v` was drawn by the team.

## Differences from the references

- Our own rules and manual; no extra hardware, only the Nexys A7's switches, buttons, LEDs, 7-segment and VGA.
- Each puzzle has a fixed list of hand-designed scenarios (10 + 3 + 5) stored in the FPGA. A mixed-radix counter (wires 0–9, button 0–2, simon 0–4) runs every clock and is latched on the BTNC press that starts the game, giving 150 equally likely, independent combinations. The player's press timing is the random source; there is no LFSR, `%` or divider.
- The Wires answer is still computed in hardware by the six manual rules (`wire_rules.v`), not stored.
- The Simon Says scenarios use all three colour tables, so the answer depends on the table shown on screen.
- A mistake costs 5 seconds and a strike; 3 strikes explode the bomb.
- The whole screen is drawn per pixel from logic and two small ROMs (no frame buffer, no images).
