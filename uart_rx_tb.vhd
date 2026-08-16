library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx_tb is
end entity uart_rx_tb;

architecture sim of uart_rx_tb is
    ------------------------------------------------------------
    -- UART configuration
    ------------------------------------------------------------
    constant CLK_FREQ_HZ : positive := 50_000_000;
    constant BAUD_RATE   : positive := 9600;

    constant CLK_PERIOD : time := 20 ns;        -- 50 MHz
    constant BIT_PERIOD : time := 104_166 ns;   -- 9600 baud
    ------------------------------------------------------------
    -- DUT signals
    ------------------------------------------------------------
    signal clk     : std_logic := '0';
    signal reset   : std_logic := '1';
    signal uart_rx : std_logic := '1';
    signal rx_data : std_logic_vector(7 downto 0);
    signal rx_done : std_logic;
    ------------------------------------------------------------
    -- Scoreboard
    ------------------------------------------------------------
    type byte_array_t is array (0 to 15) of std_logic_vector(7 downto 0);
    signal rx_log : byte_array_t := (others => (others => '0'));        
    signal rx_count : natural range 0 to 15 := 0;
    ------------------------------------------------------------
    -- UART transmitter procedure
    ------------------------------------------------------------
    procedure uart_send_byte (
        signal rx_line   : out std_logic;
        constant data    : in  std_logic_vector(7 downto 0);
        constant stop_ok : in  boolean := true
    ) is
    begin
        --------------------------------------------------------
        -- Start bit
        --------------------------------------------------------
        rx_line <= '0';
        wait for BIT_PERIOD;
        --------------------------------------------------------
        -- 8 data bits
        -- UART sends LSB first
        --------------------------------------------------------
        for i in 0 to 7 loop
            rx_line <= data(i);
            wait for BIT_PERIOD;
        end loop;
        --------------------------------------------------------
        -- Stop bit
        --------------------------------------------------------
        if stop_ok then
            rx_line <= '1';
        else
            -- Deliberately generate invalid stop bit
            rx_line <= '0';
        end if;
        wait for BIT_PERIOD;
        --------------------------------------------------------
        -- Return to idle
        --------------------------------------------------------
        rx_line <= '1';
    end procedure;
begin
    ------------------------------------------------------------
    -- Clock generation
    ------------------------------------------------------------
    clk_process : process
    begin
        loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
    end process;
    ------------------------------------------------------------
    -- DUT instantiation
    ------------------------------------------------------------
    DUT : entity work.uart_rx
        generic map (
            CLK_FREQ_HZ => CLK_FREQ_HZ,
            BAUD_RATE   => BAUD_RATE
        )
        port map (
            clk     => clk,
            reset   => reset,
            uart_rx => uart_rx,
            rx_data => rx_data,
            rx_done => rx_done
        );
    ------------------------------------------------------------
    -- Monitor
    -- Every rx_done pulse stores one received byte.
    ------------------------------------------------------------
    monitor_process : process(clk)
    begin
        if rising_edge(clk) then
            if rx_done = '1' then
                rx_log(rx_count) <= rx_data;
                rx_count <= rx_count + 1;
            end if;
        end if;
    end process;
    ------------------------------------------------------------
    -- Stimulus
    ------------------------------------------------------------
    stimulus_process : process
        variable count_before : natural;
    begin
        --------------------------------------------------------
        -- Reset
        --------------------------------------------------------
        uart_rx <= '1';
        reset   <= '1';
        wait for 100 ns;
        wait until rising_edge(clk);
        reset <= '0';
        wait for 100 ns;
        assert rx_done = '0'
            report "ERROR: rx_done should be LOW after reset."
            severity error;
        --------------------------------------------------------
        -- Offset UART relative to FPGA clock
        --------------------------------------------------------
        wait for 7 ns;
        --------------------------------------------------------
        -- TEST 1
        -- Normal UART frame: A5
        --------------------------------------------------------
        report "TEST 1: Receive A5"
            severity note;
        count_before := rx_count;
        uart_send_byte(
            rx_line => uart_rx,
            data    => x"A5"
        );
        wait for 200 ns;
        assert rx_count = count_before + 1
            report
            "TEST 1 ERROR: Expected exactly one received byte."
            severity error;
        assert rx_log(count_before) = x"A5"
            report
            "TEST 1 ERROR: Received byte is not A5."
            severity error;
        report "TEST 1 PASSED"
            severity note;
        --------------------------------------------------------
        -- TEST 2
        -- Receive 96
        --
        -- 0x96 is useful because its bit pattern helps detect
        -- reversed bit ordering.
        --------------------------------------------------------
        report "TEST 2: Receive 96"
            severity note;
        count_before := rx_count;
        uart_send_byte(
            rx_line => uart_rx,
            data    => x"96"
        );
        wait for 200 ns;
        assert rx_count = count_before + 1
            report
            "TEST 2 ERROR: Expected exactly one received byte."
            severity error;
        assert rx_log(count_before) = x"96"
            report
            "TEST 2 ERROR: Received byte is not 96."
            severity error;
        report "TEST 2 PASSED"
            severity note;
        --------------------------------------------------------
        -- TEST 3
        -- Back-to-back bytes
        --------------------------------------------------------
        report "TEST 3: Back-to-back 00 and FF"
            severity note;
        count_before := rx_count;
        uart_send_byte(
            rx_line => uart_rx,
            data    => x"00"
        );
        -- No additional idle delay here.
        uart_send_byte(
            rx_line => uart_rx,
            data    => x"FF"
        );
        wait for 200 ns;
        assert rx_count = count_before + 2
            report
            "TEST 3 ERROR: Expected two received bytes."
            severity error;
        assert rx_log(count_before) = x"00"
            report
            "TEST 3 ERROR: First byte should be 00."
            severity error;
        assert rx_log(count_before + 1) = x"FF"
            report
            "TEST 3 ERROR: Second byte should be FF."
            severity error;
        report "TEST 3 PASSED"
            severity note;
        --------------------------------------------------------
        -- TEST 4
        -- False start bit
        --------------------------------------------------------
        report "TEST 4: False start bit"
            severity note;
        count_before := rx_count;
        -- Generate short LOW pulse:
        -- shorter than half a UART bit.
        uart_rx <= '0';
        wait for BIT_PERIOD / 4;
        uart_rx <= '1';
        -- Wait long enough for DUT to reject false start
        wait for 2 * BIT_PERIOD;
        assert rx_count = count_before
            report
            "TEST 4 ERROR: False start generated rx_done."
            severity error;
        report "TEST 4 PASSED"
            severity note;
        --------------------------------------------------------
        -- TEST 5
        -- Invalid stop bit
        --------------------------------------------------------
        report "TEST 5: Invalid stop bit"
            severity note;
        count_before := rx_count;
        uart_send_byte(
            rx_line   => uart_rx,
            data      => x"55",
            stop_ok   => false
        );
        wait for 2 * BIT_PERIOD;
        assert rx_count = count_before
            report
            "TEST 5 ERROR: Invalid stop bit was accepted."
            severity error;
        report "TEST 5 PASSED"
            severity note;
        --------------------------------------------------------
        -- End of simulation
        --------------------------------------------------------
        report "----------------------------------------"
            severity note;
        report "ALL UART RX TESTS PASSED"
            severity note;
        report "----------------------------------------"
            severity note;
        wait;
    end process;
end architecture sim;