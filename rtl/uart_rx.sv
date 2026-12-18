`timescale 1ns/1ps

module uart_rx #(
    parameter int CLKS_PER_BIT = 4
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       uart_rx,
    input  logic       rx_clear,
    output logic [7:0] rx_data,
    output logic       rx_valid,
    output logic       rx_overrun,
    output logic       frame_err
);
    typedef enum logic [1:0] {IDLE, START, DATA, STOP} state_t;
    state_t state;

    logic [$clog2(CLKS_PER_BIT+1)-1:0] tick_cnt;
    logic [2:0]                       bit_idx;
    logic [7:0]                       shift_reg;
    logic                             rx_sync1, rx_sync2;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync1 <= 1'b1;
            rx_sync2 <= 1'b1;
        end else begin
            rx_sync1 <= uart_rx;
            rx_sync2 <= rx_sync1;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= IDLE;
            tick_cnt   <= '0;
            bit_idx    <= 3'd0;
            shift_reg  <= 8'd0;
            rx_data    <= 8'd0;
            rx_valid   <= 1'b0;
            rx_overrun <= 1'b0;
            frame_err  <= 1'b0;
        end else begin
            if (rx_clear) begin
                rx_valid   <= 1'b0;
                rx_overrun <= 1'b0;
                frame_err  <= 1'b0;
            end

            case (state)
                IDLE: begin
                    tick_cnt <= '0;
                    if (rx_sync2 == 1'b0) begin
                        state <= START;
                    end
                end
                START: begin
                    if (tick_cnt == (CLKS_PER_BIT / 2)) begin
                        if (rx_sync2 == 1'b0) begin
                            tick_cnt <= '0;
                            bit_idx  <= 3'd0;
                            state    <= DATA;
                        end else begin
                            state <= IDLE;
                        end
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end
                DATA: begin
                    if (tick_cnt == CLKS_PER_BIT - 1) begin
                        tick_cnt           <= '0;
                        shift_reg[bit_idx] <= rx_sync2;
                        if (bit_idx == 3'd7) begin
                            state <= STOP;
                        end else begin
                            bit_idx <= bit_idx + 1'b1;
                        end
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end
                STOP: begin
                    if (tick_cnt == CLKS_PER_BIT - 1) begin
                        tick_cnt <= '0;
                        if (rx_sync2 == 1'b1) begin
                            if (rx_valid && !rx_clear) begin
                                rx_overrun <= 1'b1;
                            end else begin
                                rx_data  <= shift_reg;
                                rx_valid <= 1'b1;
                            end
                        end else begin
                            frame_err <= 1'b1;
                        end
                        state <= IDLE;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule