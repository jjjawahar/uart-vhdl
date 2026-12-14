# UART core in VHDL

UART transmitter and receiver (8N1, 115200 baud) in VHDL, running on a Digilent Nexys A7-100T. The demo echoes every byte typed in a serial terminal and shows it on the LEDs.

![Block diagram](docs/block_diagram.png)

## Files

- `rtl/baud_gen.vhd`: makes a one-clock tick at 16x the baud rate
- `rtl/uart_tx.vhd`: sends a byte as start bit, 8 data bits (LSB first), stop bit
- `rtl/uart_rx.vhd`: samples each bit at its midpoint, rejects glitches and bad stop bits
- `rtl/uart_top.vhd`: echo demo for the board
- `constraints/nexys_a7.xdc`: pin assignments
- `sim/tb_uart.vhd`: one self-checking testbench for the whole core

## How it works

- `baud_tick` is a one-clock enable, not a clock. Everything runs on the 100 MHz clock and checks `baud_tick = '1'`.
- The tick comes every 54 clocks (100 MHz / (115200 x 16) = 54.25, truncated), so the real baud rate is about 0.5% fast, well inside UART tolerance.
- 16 ticks make one bit. The transmitter holds each bit for 16 ticks.
- The receiver waits for a falling edge, then re-checks the line at the middle of the start bit. If it is no longer low it was a glitch and is ignored.
- After that it samples every bit at its middle, which is the point farthest from any edge. The byte is only passed on if the stop bit is high, so a bad frame never produces `rx_valid`.
- The serial input goes through two flip-flops to avoid metastability, plus a third to detect the falling edge.

## Results

| | |
|---|---|
| Hardware test | Echo works on the Nexys A7-100T at 115200 8N1 |
| Timing | All constraints met at 100 MHz (worst slack +6.1 ns) |
| Resources (Artix-7 xc7a100t) | 37 LUTs, 63 flip-flops, no block RAM or DSP |
| Simulation | `tb_uart` passes: baud tick timing, TX frame, RX frame, bad stop bit ignored, all 256 byte values through a TX to RX loopback |

