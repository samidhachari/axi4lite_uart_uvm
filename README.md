
# AXI4-Lite UART + UVM & Verilator Co-Sim

Parameterized 8N1 UART peripheral with an AXI4-Lite register slave (`REG_TXDATA`, `REG_RXDATA`, `REG_STATUS`), bare-metal C++ Verilator co-simulation, Python golden reference checks, and a SystemVerilog UVM verification environment.

## What Runs in CI (Zero Commercial License)

- **Verilator lint & C++ co-sim (`tb/sim_main.cpp`)**: Drives AXI4-Lite register transactions, bit-bangs UART RX frames, checks stop-bit framing, polls `REG_STATUS`, and verifies `rx_valid` clear-on-read completion.
- **Python golden model (`scripts/golden_uart.py`)**: Reference 8N1 frame encoder/decoder check.
- Optional VCD waveform dump locally: `make -C sim trace` (outputs `sim/dump.vcd`).

## UVM Environment (Commercial / EDA Playground)

- `rtl/axi_if.sv`, `tb/uart_pkg.sv`, and `tb/axi_uart_tb.sv` are authored for IEEE 1800 UVM simulators (EDA Playground, Questa/ModelSim, Riviera-PRO, Xcelium).
- Includes parameterized `clks_per_bit` scoreboard checking, stop-bit checks, constrained-random ASCII sequence, and functional coverage.
