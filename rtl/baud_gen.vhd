library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity baud_gen is
    generic(clk_rate_nexysa7: integer := 100000000; baud_rate : integer := 115200);

    port(clk, rst: in std_logic; baud_tick: out std_logic);
end entity baud_gen;

architecture rtl of baud_gen is

    -- clocks per tick (16 ticks per baud period), 54 at 100MHz / 115200
    constant tick_rate : integer := (clk_rate_nexysa7 / (baud_rate * 16));

    signal counter : unsigned(15 downto 0) := (others => '0');

    begin
        process(clk)
        begin
            if rising_edge(clk) then
                if rst ='1' then
                    counter <= (others => '0');
                    baud_tick<= '0';
                elsif counter= (tick_rate - 1) then
                    --counts 0 to 53 so it's 54 clocks, minus 1 to avoid off by one
                    baud_tick <= '1';
                    counter <= (others => '0');
                else
                    -- tick only stays high for one clock
                    baud_tick <= '0';
                    counter <= counter + 1;
                end if;
            end if;
        end process;
end architecture rtl;
