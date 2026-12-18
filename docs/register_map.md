
# AXI4-Lite UART Register Map (32-bit, Little-Endian)

| Offset  | Name           | Access | Reset   | Bitfield / Contract                                                                                                                                         |
| :------ | :------------- | :----- | :------ | :---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `0x0` | `REG_TXDATA` | WO     | `0x0` | `[7:0]` TX byte. Writing while `tx_busy == 1` returns `SLVERR` (`2'b10`) and does not overwrite the active frame.                                   |
| `0x4` | `REG_RXDATA` | RO     | `0x0` | `[7:0]` Latched RX byte. Reading consumes the byte and clears `rx_valid` / `rx_overrun` once the AXI read handshake (`RVALID && RREADY`) completes. |
| `0x8` | `REG_STATUS` | RO     | `0x0` | `[0]` `rx_valid`, `[1]` `tx_busy`, `[2]` `rx_overrun`, `[3]` `frame_err`.                                                                   |
