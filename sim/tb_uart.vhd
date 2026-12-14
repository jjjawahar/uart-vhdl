library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- one testbench for the whole core: baud_gen, uart_tx and uart_rx
entity tb_uart is
end entity tb_uart;

architecture sim of tb_uart is

    constant CLK_PERIOD : time := 10 ns; --100 MHz
    constant BIT_TIME : time := 54 * 16 * CLK_PERIOD; -- one uart bit
    constant TICK_CLOCKS : integer := 54; -- clocks per baud_tick

    signal clk, rst, baud_tick, tx_start, tx_busy, tx : std_logic := '0';
    signal tx_data, rx_data : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_valid : std_logic;
    signal rx_in : std_logic := '1';
    signal manual : std_logic := '1'; -- what we drive into rx by hand
    signal loopback : boolean := false; -- true = rx listens to tx, false = rx listens to manual
    signal valid_count : integer := 0;
    signal done : boolean := false;

    begin
        clk <= not clk after CLK_PERIOD / 2 when not done;
        rx_in <= tx when loopback else manual;

        u_baud : entity work.baud_gen port map(clk => clk, rst => rst, baud_tick => baud_tick);
        u_tx : entity work.uart_tx port map(clk => clk, rst => rst, baud_tick => baud_tick, tx_start => tx_start, tx_data => tx_data, tx_busy => tx_busy, tx => tx);
        u_rx : entity work.uart_rx port map(clk => clk, rst => rst, baud_tick => baud_tick, rx => rx_in, rx_data => rx_data, rx_valid => rx_valid);

        -- baud_tick must come every 54 clocks and only last 1 clock
        check_baud : process(clk)
            variable gap : integer := 0;
            variable seen_first : boolean := false;
            variable last_tick : std_logic := '0';
        begin
            if rising_edge(clk) and rst = '0' then
                gap := gap + 1;
                if baud_tick = '1' then
                    assert last_tick = '0' report "baud_tick longer than 1 clock" severity failure;
                    if seen_first then
                        assert gap = TICK_CLOCKS report "wrong baud_tick spacing: " & integer'image(gap) severity failure;
                    end if;
                    seen_first := true;
                    gap := 0;
                end if;
                last_tick := baud_tick;
            end if;
        end process;

        --count rx_valid pulses, each one must be 1 clock long
        count_valid : process(clk)
            variable last : std_logic := '0';
        begin
            if rising_edge(clk) then
                if rx_valid = '1' then
                    valid_count <= valid_count + 1;
                    assert last = '0' report "rx_valid longer than 1 clock" severity failure;
                end if;
                last := rx_valid;
            end if;
        end process;

        stimulus : process

            -- send a byte with uart_tx and check the wire: start bit, 8 data bits lsb first, stop bit
            procedure check_tx(b : std_logic_vector(7 downto 0)) is
                variable got : std_logic_vector(7 downto 0);
            begin
                wait until rising_edge(clk);
                tx_data <= b;
                tx_start <= '1';
                wait until rising_edge(clk);
                tx_start <= '0';
                tx_data <= (others => '0'); -- changing the data after start must not matter
                wait until falling_edge(tx);
                wait for BIT_TIME / 2;
                assert tx = '0' report "start bit not low" severity failure;
                assert tx_busy = '1' report "tx_busy not high during frame" severity failure;
                for i in 0 to 7 loop
                    wait for BIT_TIME;
                    got(i) := tx;
                end loop;
                assert got = b report "tx sent the wrong byte" severity failure;
                wait for BIT_TIME;
                assert tx = '1' report "stop bit not high" severity failure;
                wait for BIT_TIME / 2 + 20 * CLK_PERIOD;
                assert tx_busy = '0' report "tx_busy stuck high" severity failure;
                assert tx = '1' report "tx not idle after frame" severity failure;
            end procedure;

            -- drive a frame into rx by hand (stop_bit = '0' makes a bad frame)
            procedure send_frame(b : std_logic_vector(7 downto 0); stop_bit : std_logic := '1') is
            begin
                manual <= '0';
                wait for BIT_TIME;
                for i in 0 to 7 loop
                    manual <= b(i);
                    wait for BIT_TIME;
                end loop;
                manual <= stop_bit;
                wait for BIT_TIME;
                manual <= '1';
            end procedure;

            procedure check_rx(b : std_logic_vector(7 downto 0)) is
                variable before : integer;
            begin
                before := valid_count;
                send_frame(b);
                wait for BIT_TIME;
                assert valid_count = before + 1 report "rx_valid did not pulse" severity failure;
                assert rx_data = b report "rx got the wrong byte" severity failure;
            end procedure;

            variable before : integer;
            variable b : std_logic_vector(7 downto 0);

        begin
            rst <= '1';
            wait for 10 * CLK_PERIOD;
            rst <= '0';
            wait for 3 * BIT_TIME;
            assert tx = '1' report "tx not high when idle" severity failure;
            assert tx_busy = '0' report "tx_busy high when idle" severity failure;

            -- tx
            for v in 0 to 6 loop
                case v is
                    when 0 => b := x"B2";
                    when 1 => b := x"55";
                    when 2 => b := x"AA";
                    when 3 => b := x"01";
                    when 4 => b := x"80";
                    when 5 => b := x"FF";
                    when others => b := x"00";
                end case;
                check_tx(b);
            end loop;
            report "tx ok";

            -- rx, including all zeros and all ones
            check_rx(x"B2");
            check_rx(x"55");
            check_rx(x"01");
            check_rx(x"80");
            check_rx(x"FF");
            check_rx(x"00");

            -- glitch, the line dips low for a quarter of a bit and has to be ignored
            before := valid_count;
            manual <= '0';
            wait for BIT_TIME / 4;
            manual <= '1';
            wait for 12 * BIT_TIME; -- longer than a whole frame, so a false start would have shown up by now
            assert valid_count = before report "glitch was accepted as a frame" severity failure;

            -- framing error, stop bit low so the byte has to be dropped
            before := valid_count;
            send_frame(x"3C", '0');
            wait for 3 * BIT_TIME;
            assert valid_count = before report "bad stop bit was accepted" severity failure;

            check_rx(x"A5"); --still works after the bad frame
            report "rx ok";

            --loopback, every byte value goes through tx and has to come back out of rx
            loopback <= true;
            wait for 3 * BIT_TIME;
            for v in 0 to 255 loop
                b := std_logic_vector(to_unsigned(v, 8));
                before := valid_count;
                wait until rising_edge(clk);
                tx_data <= b;
                tx_start <= '1';
                wait until rising_edge(clk);
                tx_start <= '0';
                wait until tx_busy = '0' for 3 ms;
                wait for 3 * BIT_TIME / 2;
                assert valid_count = before + 1 report "loopback lost byte " & integer'image(v) severity failure;
                assert rx_data = b report "loopback byte " & integer'image(v) & " came back wrong" severity failure;
            end loop;
            report "loopback ok";

            report "TB_UART PASSED";
            done <= true;
            wait;
        end process;
end architecture sim;
