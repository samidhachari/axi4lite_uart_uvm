RTL_SRCS   = ../rtl/axi_if.sv ../rtl/uart_tx.sv ../rtl/uart_rx.sv ../rtl/axi4lite_uart.sv
COSIM_SRCS = ../rtl/uart_tx.sv ../rtl/uart_rx.sv ../rtl/axi4lite_uart.sv

lint:
	verilator --lint-only -Wall -Wno-DECLFILENAME $(COSIM_SRCS) --top-module axi4lite_uart

verilator-cosim:
	verilator --cc --exe --build --trace -Wall -Wno-DECLFILENAME \
		-CFLAGS "-O2 -std=c++17" \
		--Mdir obj_dir \
		$(COSIM_SRCS) ../tb/sim_main.cpp \
		--top-module axi4lite_uart
	./obj_dir/Vaxi4lite_uart

trace:
	$(MAKE) verilator-cosim
	./obj_dir/Vaxi4lite_uart --trace

uvm:
	vlib work
	vlog -sv +acc $(RTL_SRCS) ../tb/uart_pkg.sv ../tb/axi_uart_tb.sv
	vsim -c work.axi_uart_tb -do "run -all; quit -f"

golden:
	python3 ../scripts/golden_uart.py