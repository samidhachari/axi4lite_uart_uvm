"""8N1 UART reference encoder/decoder for golden-model checks."""

from typing import List


def encode_uart_8n1(byte_val: int, clks_per_bit: int = 4) -> List[int]:
    if not (0 <= byte_val <= 0xFF):
        raise ValueError(f"byte_val out of range: {byte_val}")
    if clks_per_bit < 2:
        raise ValueError(f"clks_per_bit must be >= 2: {clks_per_bit}")

    samples = [0] * clks_per_bit  # start bit
    for bit_idx in range(8):
        bit_val = (byte_val >> bit_idx) & 1
        samples.extend([bit_val] * clks_per_bit)
    samples.extend([1] * clks_per_bit)  # stop bit
    return samples


def decode_uart_8n1(samples: List[int], clks_per_bit: int = 4) -> int:
    expected_len = clks_per_bit * 10
    if len(samples) < expected_len:
        raise ValueError("insufficient waveform samples for 8N1 frame")

    start_mid = clks_per_bit // 2
    if samples[start_mid] != 0:
        raise ValueError("invalid start bit")

    val = 0
    for bit_idx in range(8):
        idx = clks_per_bit * (1 + bit_idx) + (clks_per_bit // 2)
        if samples[idx]:
            val |= 1 << bit_idx

    stop_mid = clks_per_bit * 9 + (clks_per_bit // 2)
    if samples[stop_mid] != 1:
        raise ValueError("framing error: stop bit not high")

    return val


if __name__ == "__main__":
    for b in (0x41, 0x5A, 0x61, 0x7A, 0xA5):
        wf = encode_uart_8n1(b, clks_per_bit=4)
        decoded = decode_uart_8n1(wf, clks_per_bit=4)
        assert decoded == b, f"mismatch: {decoded:#x} != {b:#x}"
    print("PASS: golden_uart.py self-check")