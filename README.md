# UART Receiver

## Overview

This project implements a simple and reusable UART receiver in VHDL with a self-checking testbench.

The receiver is written using a standard **one-process FSM architecture**, in which the state transitions, counters, data registers, and control outputs are handled within a single synchronous process. This structure keeps the RTL compact and clear while providing good portability and scalability for different FPGA platforms and system configurations.

The clock frequency and baud rate are configurable through VHDL generics, allowing the same RTL module to be reused without modifying the internal design.

The current implementation supports the standard **8N1 UART format**:

* Clock: 50 MHz by default
* Baud rate: 9600 by default
* Data: 8 bits
* Parity: None
* Stop bit: 1
* Bit order: LSB first

Parity checking is **not included** in the current implementation. If parity support is required, an additional FSM state, such as `PARITY_BIT`, can be inserted directly between `DATA_BITS` and `STOP_BIT`:

```text
IDLE -> START_BIT -> DATA_BITS -> PARITY_BIT -> STOP_BIT -> IDLE
```

This FSM-based architecture therefore allows functions such as parity checking, configurable data width, additional stop bits, and error detection to be extended without significantly changing the overall receiver structure.

Files:

```text
uart_rx.vhd
uart_rx_tb.vhd
```

## UART Receiver

The receiver contains:

1. A two-flip-flop synchronizer for the asynchronous `uart_rx` input.
2. A standard one-process finite-state machine with four states:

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

`uart_rx_tb.vhd` is a self-checking testbench.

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
uart_rx_tb.vhd
```

to **Simulation Sources**.

Set `uart_rx_tb` as the simulation top and run:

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

---

## Reference

**Pong P. Chu**, *RTL Hardware Design Using VHDL: Coding for Efficiency, Portability, and Scalability*. Wiley-Interscience, 2006.

Relevant topics include:

* Finite-state machine design
* Register-transfer methodology
* Parameterized RTL design
* UART receiver implementation
* Coding practices for portability and scalability
