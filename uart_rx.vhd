library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx is
    generic (
        CLK_FREQ_HZ : positive := 50_000_000;
        BAUD_RATE   : positive := 9600
	);
    port (
        clk     : in  std_logic;
        reset   : in  std_logic;
        uart_rx : in  std_logic;
        rx_data : out std_logic_vector(7 downto 0);
        rx_done : out std_logic
    );
end entity uart_rx;

architecture rtl of uart_rx is
    constant CLKS_PER_BIT : positive := (CLK_FREQ_HZ + BAUD_RATE / 2) / BAUD_RATE;
    type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
    signal state : state_t := IDLE;	--one-process FSM
	
    -- UART asynchronous input synchronizer
    signal rx_meta : std_logic := '1';
    signal rx_sync : std_logic := '1';
	
    signal clk_count : natural range 0 to CLKS_PER_BIT - 1 := 0;
    signal bit_index : natural range 0 to 7 := 0;
    signal data_reg : std_logic_vector(7 downto 0) := (others => '0');
begin
    -- UART input synchronizer
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                rx_meta <= '1';
                rx_sync <= '1';
            else
                rx_meta <= uart_rx;
                rx_sync <= rx_meta;
            end if;
        end if;
    end process;	
    -- UART receiver FSM
    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state     <= IDLE;
                clk_count <= 0;
                bit_index <= 0;
                data_reg  <= (others => '0');
                rx_data   <= (others => '0');
                rx_done   <= '0';
            else
                -- default: rx_done is a one-clock pulse
                rx_done <= '0';
                case state is
                    -- Wait for start bit
                    when IDLE =>
                        clk_count <= 0;
                        bit_index <= 0;
                        if rx_sync = '0' then
                            state <= START_BIT;
                        end if;
                    -- Sample center of start bit
                    when START_BIT =>
                        if clk_count = CLKS_PER_BIT / 2 then
                            clk_count <= 0;
                            if rx_sync = '0' then
                                state <= DATA_BITS;
                            else
                                -- false start / glitch
                                state <= IDLE;
                            end if;
                        else
                            clk_count <= clk_count + 1;
                        end if;
                    -- Receive 8 data bits
                    when DATA_BITS =>
                        if clk_count = CLKS_PER_BIT - 1 then
                            clk_count <= 0;
                            data_reg(bit_index) <= rx_sync;
                            if bit_index = 7 then
                                bit_index <= 0;
                                state <= STOP_BIT;
                            else
                                bit_index <= bit_index + 1;
                            end if;
                        else
                            clk_count <= clk_count + 1;
                        end if;
                    -- Check stop bit
                    when STOP_BIT =>
                        if clk_count = CLKS_PER_BIT - 1 then
                            clk_count <= 0;
                            if rx_sync = '1' then
                                rx_data <= data_reg;
                                rx_done <= '1';
                            end if;
                            state <= IDLE;
                        else
                            clk_count <= clk_count + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture rtl;