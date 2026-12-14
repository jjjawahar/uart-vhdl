library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_tx is
    port(clk, rst, baud_tick, tx_start : in std_logic; tx_data : in std_logic_vector(7 downto 0); tx_busy, tx :out std_logic);
end entity uart_tx;

architecture rtl of uart_tx is

    -- the stop bit sits at the top so it goes out after the 8 data bits
    signal data_register : std_logic_vector(8 downto 0) := (others => '1');

    signal data_count : unsigned(3 downto 0) := (others => '0'); -- how many bits sent after start
    signal baud_count : unsigned(3 downto 0) := (others => '0'); --0 to 15, one bit = 16 ticks
    signal is_busy : std_logic := '0';

    begin
        tx_busy <= is_busy;

        process(clk)
        begin
            if rising_edge(clk) then
                if rst = '1' then
                    tx <= '1';
                    is_busy <= '0';
                    baud_count <= (others => '0');
                    data_count <= (others => '0');
                elsif is_busy = '0' then
                    tx <= '1';
                    -- tx_start is only 1 clk long so check it here, not on baud_tick
                    if tx_start = '1' then
                        data_register <= '1' & tx_data;
                        tx <= '0'; -- start bit goes out right away
                        is_busy <= '1';
                        baud_count <= (others => '0');
                        data_count <= (others => '0');
                    end if;
                elsif baud_tick = '1' then
                    if baud_count = 15 then
                        baud_count <= (others => '0');
                        if data_count = 9 then
                            --stop bit done
                            tx <= '1';
                            is_busy <= '0';
                        else
                            tx <= data_register(0);
                            data_register <= '1' & data_register(8 downto 1);
                            data_count <= data_count + 1;
                        end if;
                    else
                        baud_count <= baud_count + 1;
                    end if;
                end if;
            end if;
        end process;
end architecture rtl;
