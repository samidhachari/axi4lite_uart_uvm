`timescale 1ns/1ps

interface axi_if #(
    parameter int ADDR_WIDTH = 4,
    parameter int DATA_WIDTH = 32
) (
    input logic ACLK,
    input logic ARESETN
);
    logic [ADDR_WIDTH-1:0] AWADDR;
    logic                  AWVALID;
    logic                  AWREADY;

    logic [DATA_WIDTH-1:0] WDATA;
    logic [3:0]            WSTRB;
    logic                  WVALID;
    logic                  WREADY;

    logic [1:0]            BRESP;
    logic                  BVALID;
    logic                  BREADY;

    logic [ADDR_WIDTH-1:0] ARADDR;
    logic                  ARVALID;
    logic                  ARREADY;

    logic [DATA_WIDTH-1:0] RDATA;
    logic [1:0]            RRESP;
    logic                  RVALID;
    logic                  RREADY;

    logic                  uart_tx;
    logic                  uart_rx;

    clocking cb @(posedge ACLK);
        default input #1step output #1;
        output AWADDR, AWVALID;
        input  AWREADY;
        output WDATA, WSTRB, WVALID;
        input  WREADY;
        input  BRESP, BVALID;
        output BREADY;
        output ARADDR, ARVALID;
        input  ARREADY;
        input  RDATA, RRESP, RVALID;
        output RREADY;
        input  uart_tx;
        output uart_rx;
    endclocking

    modport drv_mp (clocking cb, input ACLK, ARESETN);
    modport mon_mp (clocking cb, input ACLK, ARESETN);
endinterface