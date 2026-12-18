`timescale 1ns/1ps

module axi4lite_uart #(
    parameter int DATA_WIDTH   = 32,
    parameter int ADDR_WIDTH   = 4,
    parameter int CLKS_PER_BIT = 4
)(
    input  logic                  ACLK,
    input  logic                  ARESETN,

    input  logic [ADDR_WIDTH-1:0] AWADDR,
    input  logic                  AWVALID,
    output logic                  AWREADY,

    input  logic [DATA_WIDTH-1:0] WDATA,
    input  logic [3:0]            WSTRB,
    input  logic                  WVALID,
    output logic                  WREADY,

    output logic [1:0]            BRESP,
    output logic                  BVALID,
    input  logic                  BREADY,

    input  logic [ADDR_WIDTH-1:0] ARADDR,
    input  logic                  ARVALID,
    output logic                  ARREADY,

    output logic [DATA_WIDTH-1:0] RDATA,
    output logic [1:0]            RRESP,
    output logic                  RVALID,
    input  logic                  RREADY,

    output logic                  uart_tx,
    input  logic                  uart_rx
);
    localparam logic [ADDR_WIDTH-1:0] REG_TXDATA = 4'h0;
    localparam logic [ADDR_WIDTH-1:0] REG_RXDATA = 4'h4;
    localparam logic [ADDR_WIDTH-1:0] REG_STATUS = 4'h8;

    logic [7:0] tx_data_reg;
    logic       tx_start_reg;
    logic       tx_busy;
    logic       tx_done;

    logic [7:0] rx_data_reg;
    logic       rx_valid;
    logic       rx_overrun;
    logic       frame_err;
    logic       rx_clear;
    logic       rx_read_pending;

    typedef enum logic [1:0] {W_IDLE, W_DATA, W_RESP} axi_wr_state_t;
    typedef enum logic [1:0] {R_IDLE, R_RESP} axi_rd_state_t;
    axi_wr_state_t wr_state;
    axi_rd_state_t rd_state;

    // AXI4-Lite Write FSM
    always_ff @(posedge ACLK or negedge ARESETN) begin
        if (!ARESETN) begin
            wr_state     <= W_IDLE;
            AWREADY      <= 1'b0;
            WREADY       <= 1'b0;
            BVALID       <= 1'b0;
            BRESP        <= 2'b00;
            tx_data_reg  <= 8'd0;
            tx_start_reg <= 1'b0;
        end else begin
            tx_start_reg <= 1'b0;

            case (wr_state)
                W_IDLE: begin
                    AWREADY <= 1'b0;
                    WREADY  <= 1'b0;
                    if (AWVALID && WVALID) begin
                        AWREADY <= 1'b1;
                        WREADY  <= 1'b1;
                        if (AWADDR == REG_TXDATA && !tx_busy) begin
                            tx_data_reg  <= WSTRB[0] ? WDATA[7:0] : 8'd0;
                            tx_start_reg <= 1'b1;
                            BRESP        <= 2'b00;
                        end else begin
                            BRESP        <= 2'b10;
                        end
                        wr_state <= W_RESP;
                    end else if (AWVALID) begin
                        AWREADY  <= 1'b1;
                        wr_state <= W_DATA;
                    end
                end
                W_DATA: begin
                    AWREADY <= 1'b0;
                    if (WVALID) begin
                        WREADY <= 1'b1;
                        if (AWADDR == REG_TXDATA && !tx_busy) begin
                            tx_data_reg  <= WSTRB[0] ? WDATA[7:0] : 8'd0;
                            tx_start_reg <= 1'b1;
                            BRESP        <= 2'b00;
                        end else begin
                            BRESP        <= 2'b10;
                        end
                        wr_state <= W_RESP;
                    end
                end
                W_RESP: begin
                    AWREADY <= 1'b0;
                    WREADY  <= 1'b0;
                    BVALID  <= 1'b1;
                    if (BVALID && BREADY) begin
                        BVALID   <= 1'b0;
                        wr_state <= W_IDLE;
                    end
                end
                default: wr_state <= W_IDLE;
            endcase
        end
    end

    // AXI4-Lite Read FSM (clear rx_valid/flags only after RVALID && RREADY)
    always_ff @(posedge ACLK or negedge ARESETN) begin
        if (!ARESETN) begin
            rd_state        <= R_IDLE;
            ARREADY         <= 1'b0;
            RVALID          <= 1'b0;
            RRESP           <= 2'b00;
            RDATA           <= '0;
            rx_clear        <= 1'b0;
            rx_read_pending <= 1'b0;
        end else begin
            rx_clear <= 1'b0;

            case (rd_state)
                R_IDLE: begin
                    ARREADY <= 1'b0;
                    if (ARVALID && !RVALID) begin
                        ARREADY <= 1'b1;
                        case (ARADDR)
                            REG_RXDATA: begin
                                RDATA           <= {24'd0, rx_data_reg};
                                RRESP           <= 2'b00;
                                rx_read_pending <= 1'b1;
                            end
                            REG_STATUS: begin
                                RDATA           <= {28'd0, frame_err, rx_overrun, tx_busy, rx_valid};
                                RRESP           <= 2'b00;
                                rx_read_pending <= 1'b0;
                            end
                            default: begin
                                RDATA           <= 32'hDEADBEEF;
                                RRESP           <= 2'b10;
                                rx_read_pending <= 1'b0;
                            end
                        endcase
                        RVALID   <= 1'b1;
                        rd_state <= R_RESP;
                    end
                end
                R_RESP: begin
                    ARREADY <= 1'b0;
                    if (RVALID && RREADY) begin
                        RVALID <= 1'b0;
                        if (rx_read_pending)
                            rx_clear <= 1'b1;
                        rx_read_pending <= 1'b0;
                        rd_state        <= R_IDLE;
                    end
                end
                default: rd_state <= R_IDLE;
            endcase
        end
    end

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_tx (
        .clk      (ACLK),
        .rst_n    (ARESETN),
        .tx_data  (tx_data_reg),
        .tx_start (tx_start_reg),
        .tx_busy  (tx_busy),
        .tx_done  (tx_done),
        .uart_tx  (uart_tx)
    );

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
        .clk        (ACLK),
        .rst_n      (ARESETN),
        .uart_rx    (uart_rx),
        .rx_clear   (rx_clear),
        .rx_data    (rx_data_reg),
        .rx_valid   (rx_valid),
        .rx_overrun (rx_overrun),
        .frame_err  (frame_err)
    );
endmodule