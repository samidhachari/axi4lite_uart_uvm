`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import uart_pkg::*;

module axi_uart_tb;
    localparam int CLKS_PER_BIT = 4;

    logic clk = 0;
    logic rst_n = 0;

    always #10 clk = ~clk;

    initial begin
        rst_n = 0;
        repeat (5) @(posedge clk);
        rst_n = 1;
    end

    axi_if #(.ADDR_WIDTH(4), .DATA_WIDTH(32)) axi_bus (.ACLK(clk), .ARESETN(rst_n));

    axi4lite_uart #(.DATA_WIDTH(32), .ADDR_WIDTH(4), .CLKS_PER_BIT(CLKS_PER_BIT)) dut (
        .ACLK    (clk),
        .ARESETN (rst_n),
        .AWADDR  (axi_bus.AWADDR),
        .AWVALID (axi_bus.AWVALID),
        .AWREADY (axi_bus.AWREADY),
        .WDATA   (axi_bus.WDATA),
        .WSTRB   (axi_bus.WSTRB),
        .WVALID  (axi_bus.WVALID),
        .WREADY  (axi_bus.WREADY),
        .BRESP   (axi_bus.BRESP),
        .BVALID  (axi_bus.BVALID),
        .BREADY  (axi_bus.BREADY),
        .ARADDR  (axi_bus.ARADDR),
        .ARVALID (axi_bus.ARVALID),
        .ARREADY (axi_bus.ARREADY),
        .RDATA   (axi_bus.RDATA),
        .RRESP   (axi_bus.RRESP),
        .RVALID  (axi_bus.RVALID),
        .RREADY  (axi_bus.RREADY),
        .uart_tx (axi_bus.uart_tx),
        .uart_rx (axi_bus.uart_rx)
    );

    bind axi4lite_uart uart_tx_sva u_sva (.clk(ACLK), .rst_n(ARESETN), .tx_busy(tx_busy), .uart_tx(uart_tx));

    initial begin
        uvm_config_db#(virtual axi_if)::set(null, "*", "vif", axi_bus);
        uvm_config_db#(int)::set(null, "*", "clks_per_bit", CLKS_PER_BIT);
        run_test("uart_test");
    end
endmodule

module uart_tx_sva (
    input logic clk,
    input logic rst_n,
    input logic tx_busy,
    input logic uart_tx
);
    property p_tx_idle_when_not_busy;
        @(posedge clk) disable iff (!rst_n) (!tx_busy) |-> (uart_tx === 1'b1);
    endproperty
    assert property (p_tx_idle_when_not_busy);
endmodule