library ieee;
use ieee.std_logic_1164.all;

-- top level:: whatever you type in PuTTY gets echoed back,
-- and the last byte received is shown on the 8 LEDs
entity uart_top is
    port(clk, cpu_resetn, uart_rxd_in : in std_logic; uart_txd_out : out std_logic; led : out std_logic_vector(7 downto 0));
end entity uart_top;

architecture rtl of uart_top is

    signal rst : std_logic;
    signal baud_tick : std_logic;
    signal rx_data : std_logic_vector(7 downto 0);
    signal rx_valid : std_logic;
    signal tx_busy : std_logic;

    begin
        rst <= not cpu_resetn;

        u_baud : entity work.baud_gen port map(clk => clk, rst => rst, baud_tick => baud_tick);

        u_rx : entity work.uart_rx port map(clk => clk, rst => rst, baud_tick => baud_tick, rx => uart_rxd_in, rx_data => rx_data, rx_valid => rx_valid);

        -- rx_valid is a 1 clk pulse so it can start the tx directly
        u_tx : entity work.uart_tx port map(clk => clk, rst => rst, baud_tick => baud_tick, tx_start => rx_valid, tx_data => rx_data, tx_busy => tx_busy, tx => uart_txd_out);

        led <= rx_data;
end architecture rtl;
