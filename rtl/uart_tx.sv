`timescale 1ns/1ps

module uart_tx #(
    parameter int CLKS_PER_BIT = 4
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic [7:0] tx_data,
    input  logic       tx_start,
    output logic       tx_busy,
    output logic       tx_done,
    output logic       uart_tx
);
    typedef enum logic [1:0] {IDLE, START, DATA, STOP} state_t;
    state_t state;

    logic [$clog2(CLKS_PER_BIT+1)-1:0] tick_cnt;
    logic [2:0]                       bit_idx;
    logic [7:0]                       shift_reg;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= IDLE;
            tick_cnt  <= '0;
            bit_idx   <= 3'd0;
            shift_reg <= 8'd0;
            uart_tx   <= 1'b1;
            tx_busy   <= 1'b0;
            tx_done   <= 1'b0;
        end else begin
            tx_done <= 1'b0;
            case (state)
                IDLE: begin
                    uart_tx  <= 1'b1;
                    tx_busy  <= 1'b0;
                    tick_cnt <= '0;
                    if (tx_start) begin
                        shift_reg <= tx_data;
                        tx_busy   <= 1'b1;
                        state     <= START;
                    end
                end
                START: begin
                    uart_tx <= 1'b0;
                    if (tick_cnt == CLKS_PER_BIT - 1) begin
                        tick_cnt <= '0;
                        bit_idx  <= 3'd0;
                        state    <= DATA;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end
                DATA: begin
                    uart_tx <= shift_reg[bit_idx];
                    if (tick_cnt == CLKS_PER_BIT - 1) begin
                        tick_cnt <= '0;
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
                    uart_tx <= 1'b1;
                    if (tick_cnt == CLKS_PER_BIT - 1) begin
                        tick_cnt <= '0;
                        tx_busy  <= 1'b0;
                        tx_done  <= 1'b1;
                        state    <= IDLE;
                    end else begin
                        tick_cnt <= tick_cnt + 1'b1;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule