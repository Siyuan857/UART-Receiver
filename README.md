# UART-Receiver

## Overview

This project implements a simple UART receiver in VHDL with a self-checking testbench.

Default configuration:

* Clock: 50 MHz
* Baud rate: 9600
* Data: 8 bits
* Parity: None
* Stop bit: 1
* Format: 8N1
* Bit order: LSB first

Files:

```text
uart_rx.vhd
tb_uart_rx.vhd
```

## UART Receiver

The receiver contains:

1. A two-flip-flop synchronizer for the asynchronous `uart_rx` input.
2. A finite-state machine with four states:

```text
IDLE -> START_BIT -> DATA_BITS -> STOP_BIT -> IDLE
```

### IDLE

Waits for `uart_rx` to become LOW, indicating a possible start bit.

### START_BIT

Waits approximately half of one UART bit period and checks the input again.

If the signal is still LOW, the start bit is valid. Otherwise, it is treated as a false start.

### DATA_BITS

Receives eight data bits in LSB-first order:

```text
D0 -> D1 -> D2 -> ... -> D7
```

Each bit is sampled near the center of its bit period.

### STOP_BIT

Checks that the stop bit is HIGH.

If valid:

```text
rx_data = received byte
rx_done = '1'
```

`rx_done` remains HIGH for one clock cycle.

---

## Timing

The number of system-clock cycles per UART bit is calculated from:

```text
CLKS_PER_BIT = CLK_FREQ_HZ / BAUD_RATE
```

For 50 MHz and 9600 baud:

```text
CLKS_PER_BIT ≈ 5208
UART bit period ≈ 104.17 us
```

The clock frequency and baud rate can be changed using generics:

```vhdl
generic (
    CLK_FREQ_HZ : positive := 50_000_000;
    BAUD_RATE   : positive := 9600
);
```

---

## Testbench

`tb_uart_rx.vhd` is a self-checking testbench.

It contains:

* 50 MHz clock generation
* Reset generation
* UART transmitter procedure
* Receiver monitor
* `rx_log` for storing received bytes
* `rx_count` for counting valid receptions
* Assertions for automatic error detection

The UART transmitter procedure generates:

```text
Start bit + 8 data bits + Stop bit
```

Example:

```vhdl
uart_send_byte(uart_rx, x"A5");
```

---

## Test Cases

The testbench verifies:

### 1. Normal reception

Transmits:

```text
0xA5
0x96
```

and checks that the received values are correct.

### 2. Back-to-back frames

Transmits:

```text
0x00
0xFF
```

without an additional delay between frames.

This verifies that consecutive UART frames are not lost.

### 3. False start bit

Generates a short LOW pulse shorter than half a UART bit.

The receiver should reject it and must not generate `rx_done`.

### 4. Invalid stop bit

Generates a frame with a LOW stop bit.

The receiver should reject the frame and must not increase `rx_count`.

---

## Vivado Simulation

Add:

```text
uart_rx.vhd
```

to **Design Sources** and:

```text
tb_uart_rx.vhd
```

to **Simulation Sources**.

Set `tb_uart_rx` as the simulation top and run:

```text
Run Behavioral Simulation
```

Since one 9600-baud UART frame takes about 1.04 ms, run the simulation for approximately:

```text
10 ms
```

Useful signals to observe:

```text
uart_rx
rx_sync
state
clk_count
bit_index
rx_data
rx_done
rx_count
```

If all assertions pass, the basic UART receiver logic is functioning correctly.

## Reference

The UART receiver design and RTL coding methodology are based on concepts presented in:

**Pong P. Chu**, *RTL Hardware Design Using VHDL: Coding for Efficiency, Portability, and Scalability*. Wiley-Interscience, 2006. ISBN: 978-0-471-72092-8.

Relevant topics include:

* Finite-state machine design
* Register-transfer methodology
* Parameterized RTL design
* UART receiver implementation
* Coding practices for portability and scalability

