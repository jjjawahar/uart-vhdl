library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx is
    port(clk, rst, baud_tick, rx : in std_logic; rx_data : out std_logic_vector(7 downto 0); rx_valid : out std_logic);
end entity uart_rx;

architecture rtl of uart_rx is

    type state_type is (IDLE, START, DATA, STOP);
    signal state : state_type := IDLE;

    -- rx comes from outside the clock so run it through two flip flops first
    signal rx_s1, rx_s2, rx_s3 : std_logic := '1';

    signal baud_count : unsigned(3 downto 0) := (others => '0');
    signal data_count : unsigned(3 downto 0) := (others => '0');
    signal data_register : std_logic_vector(7 downto 0) := (others => '0');

    begin
        process(clk)
        begin
            if rising_edge(clk) then
                rx_s1 <= rx;
                rx_s2 <= rx_s1;
                rx_s3 <= rx_s2; -- old value, to catch the falling edge
                rx_valid <= '0'; -- default, only goes high for one clk

                if rst = '1' then
                    state <= IDLE;
                    baud_count <= (others => '0');
                    data_count <= (others => '0');
                else
                    case state is
                        when IDLE =>
                            baud_count <= (others => '0');
                            data_count <= (others => '0');
                            -- falling edge (was high, now low), maybe a start bit
                            if rx_s3 = '1' and rx_s2 = '0' then
                                state <= START;
                            end if;

                        when START =>
                            if baud_tick = '1' then
                                if baud_count = 7 then
                                    --middle of start bit, still low?
                                    if rx_s2 = '0' then
                                        baud_count <= (others => '0');
                                        state <= DATA;
                                    else
                                        state <= IDLE; --glitch
                                    end if;
                                else
                                    baud_count <= baud_count + 1;
                                end if;
                            end if;

                        when DATA =>
                            if baud_tick = '1' then
                                if baud_count = 15 then
                                    baud_count <= (others => '0');
                                    -- new bit goes in the top, so first bit ends up at bit 0
                                    data_register <= rx_s2 & data_register(7 downto 1);
                                    data_count <= data_count + 1;
                                    if data_count = 7 then
                                        state <= STOP;
                                    end if;
                                else
                                    baud_count <= baud_count + 1;
                                end if;
                            end if;

                        when STOP =>
                            if baud_tick = '1' then
                                if baud_count = 15 then
                                    -- only keep the byte if stop bit is high
                                    if rx_s2 = '1' then
                                        rx_data <= data_register;
                                        rx_valid <= '1';
                                    end if;
                                    state <= IDLE;
                                else
                                    baud_count <= baud_count + 1;
                                end if;
                            end if;
                    end case;
                end if;
            end if;
        end process;
end architecture rtl;
