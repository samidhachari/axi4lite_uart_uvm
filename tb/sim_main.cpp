#include "Vaxi4lite_uart.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <vector>

namespace {

constexpr uint32_t REG_TXDATA = 0x0;
constexpr uint32_t REG_RXDATA = 0x4;
constexpr uint32_t REG_STATUS = 0x8;
constexpr int CLKS_PER_BIT = 4;

struct SimCtx {
    Vaxi4lite_uart* dut = nullptr;
    VerilatedVcdC* tfp = nullptr;
    uint64_t time_ps = 0;

    void eval_dump() {
        dut->eval();
        if (tfp) {
            tfp->dump(time_ps);
        }
    }

    void step() {
        dut->ACLK = 0;
        eval_dump();
        time_ps += 5000;

        dut->ACLK = 1;
        eval_dump();
        time_ps += 5000;
    }

    void reset(int cycles = 6) {
        dut->ARESETN = 0;
        dut->ACLK = 0;
        dut->AWADDR = 0;
        dut->AWVALID = 0;
        dut->WDATA = 0;
        dut->WSTRB = 0;
        dut->WVALID = 0;
        dut->BREADY = 0;
        dut->ARADDR = 0;
        dut->ARVALID = 0;
        dut->RREADY = 0;
        dut->uart_rx = 1;

        for (int i = 0; i < cycles; ++i) {
            dut->ACLK = 0;
            eval_dump();
            time_ps += 5000;

            dut->ACLK = 1;
            eval_dump();
            time_ps += 5000;
        }
        dut->ARESETN = 1;
        step();
    }

    bool axi_write(uint8_t addr, uint32_t data, uint8_t wstrb = 0xF) {
        dut->AWADDR = addr;
        dut->AWVALID = 1;
        dut->WDATA = data;
        dut->WSTRB = wstrb;
        dut->WVALID = 1;
        dut->BREADY = 1;

        int guard = 0;
        while (!(dut->AWREADY && dut->WREADY)) {
            step();
            if (++guard > 200) {
                std::fprintf(stderr, "FAIL: AXI write handshake timeout\n");
                return false;
            }
        }
        step();
        dut->AWVALID = 0;
        dut->WVALID = 0;

        guard = 0;
        while (!dut->BVALID) {
            step();
            if (++guard > 200) {
                std::fprintf(stderr, "FAIL: AXI write response timeout\n");
                return false;
            }
        }
        uint8_t bresp = dut->BRESP;
        step();
        dut->BREADY = 0;
        return bresp == 0;
    }

    bool axi_read(uint8_t addr, uint32_t& out_data) {
        dut->ARADDR = addr;
        dut->ARVALID = 1;
        dut->RREADY = 1;

        int guard = 0;
        while (!dut->ARREADY) {
            step();
            if (++guard > 200) {
                std::fprintf(stderr, "FAIL: AXI read address timeout\n");
                return false;
            }
        }
        step();
        dut->ARVALID = 0;

        guard = 0;
        while (!dut->RVALID) {
            step();
            if (++guard > 200) {
                std::fprintf(stderr, "FAIL: AXI read data timeout\n");
                return false;
            }
        }
        out_data = dut->RDATA;
        uint8_t rresp = dut->RRESP;
        step();
        dut->RREADY = 0;
        return rresp == 0;
    }

    void send_uart_rx_byte(uint8_t byte) {
        dut->uart_rx = 0;
        for (int i = 0; i < CLKS_PER_BIT; ++i) step();

        for (int b = 0; b < 8; ++b) {
            dut->uart_rx = (byte >> b) & 0x1;
            for (int i = 0; i < CLKS_PER_BIT; ++i) step();
        }

        dut->uart_rx = 1;
        for (int i = 0; i < CLKS_PER_BIT; ++i) step();
    }

    bool capture_uart_tx_byte(uint8_t& out_byte) {
        int guard = 0;
        while (dut->uart_tx == 1) {
            step();
            if (++guard > 500) return false;
        }
        for (int i = 0; i < CLKS_PER_BIT + (CLKS_PER_BIT / 2); ++i) step();

        uint8_t val = 0;
        for (int b = 0; b < 8; ++b) {
            if (dut->uart_tx) val |= (1u << b);
            for (int i = 0; i < CLKS_PER_BIT; ++i) step();
        }
        // Check stop bit
        if (dut->uart_tx != 1) {
            std::fprintf(stderr, "FAIL: UART TX stop bit framing error\n");
            return false;
        }
        out_byte = val;
        return true;
    }
};

} // namespace

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);

    bool trace_en = false;
    for (int i = 1; i < argc; ++i) {
        if (std::strcmp(argv[i], "--trace") == 0) {
            trace_en = true;
        }
    }

    SimCtx ctx;
    ctx.dut = new Vaxi4lite_uart;

    if (trace_en) {
        Verilated::traceEverOn(true);
        ctx.tfp = new VerilatedVcdC;
        ctx.dut->trace(ctx.tfp, 99);
        ctx.tfp->open("dump.vcd");
    }

    ctx.reset();

    uint32_t status = 0xFFFFFFFF;
    if (!ctx.axi_read(REG_STATUS, status) || status != 0) {
        std::fprintf(stderr, "FAIL: unexpected reset REG_STATUS=0x%x\n", status);
        return 1;
    }

    const std::vector<uint8_t> tx_bytes = {'N', 'V', 'I', 'D', 'I', 'A'};
    for (uint8_t b : tx_bytes) {
        if (!ctx.axi_write(REG_TXDATA, b)) {
            std::fprintf(stderr, "FAIL: AXI write rejected for 0x%02x\n", b);
            return 1;
        }
        uint8_t got = 0;
        if (!ctx.capture_uart_tx_byte(got) || got != b) {
            std::fprintf(stderr, "FAIL: TX mismatch exp=0x%02x got=0x%02x\n", b, got);
            return 1;
        }
    }

    const std::vector<uint8_t> rx_bytes = {'S', 'o', 'C', '!'};
    for (uint8_t b : rx_bytes) {
        ctx.send_uart_rx_byte(b);

        uint32_t st = 0;
        int polls = 0;
        do {
            if (!ctx.axi_read(REG_STATUS, st)) return 1;
            if (++polls > 100) {
                std::fprintf(stderr, "FAIL: timed out waiting for rx_valid\n");
                return 1;
            }
        } while ((st & 0x1u) == 0);

        uint32_t rx_val = 0;
        if (!ctx.axi_read(REG_RXDATA, rx_val) || (rx_val & 0xFFu) != b) {
            std::fprintf(stderr, "FAIL: RX mismatch exp=0x%02x got=0x%x\n", b, rx_val);
            return 1;
        }

        if (!ctx.axi_read(REG_STATUS, st) || (st & 0x1u) != 0) {
            std::fprintf(stderr, "FAIL: rx_valid did not clear after REG_RXDATA read (st=0x%x)\n", st);
            return 1;
        }
    }

    std::printf("PASS: Verilator AXI4-Lite UART C++ co-sim (%zu TX, %zu RX)\n",
                tx_bytes.size(), rx_bytes.size());

    if (ctx.tfp) {
        ctx.tfp->close();
        delete ctx.tfp;
    }
    ctx.dut->final();
    delete ctx.dut;
    return 0;
}