library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_access_module is
end tb_access_module;

architecture Behavioral of tb_access_module is

    component access_module
        Port (
            clk       : in  STD_LOGIC;
            rst       : in  STD_LOGIC;
            code_in   : in  STD_LOGIC;
            bit_ready : in  STD_LOGIC;
            code_ok   : out STD_LOGIC
        );
    end component;

    constant CLK_PERIOD : time := 20 ns;

    signal clk       : STD_LOGIC := '0';
    signal rst       : STD_LOGIC := '0';
    signal code_in   : STD_LOGIC := '0';
    signal bit_ready : STD_LOGIC := '0';
    signal code_ok   : STD_LOGIC;
    signal sim_done  : boolean   := false;

begin

    uut: access_module
        port map (
            clk       => clk,
            rst       => rst,
            code_in   => code_in,
            bit_ready => bit_ready,
            code_ok   => code_ok
        );

    -- 50 MHz clock generator
    clk_proc: process
    begin
        while not sim_done loop
            clk <= '0'; wait for CLK_PERIOD / 2;
            clk <= '1'; wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    stim_proc: process
        variable pass_cnt : integer := 0;
        variable fail_cnt : integer := 0;

        procedure check_bit(
            label_str : in string;
            actual    : in std_logic;
            expected  : in std_logic
        ) is
        begin
            if actual = expected then
                report "[PASS] " & label_str severity note;
                pass_cnt := pass_cnt + 1;
            else
                report "[FAIL] " & label_str &
                       " | expected=" & std_logic'image(expected) &
                       " got=" & std_logic'image(actual)
                    severity error;
                fail_cnt := fail_cnt + 1;
            end if;
        end procedure;

        procedure do_reset is
        begin
            rst       <= '1';
            bit_ready <= '0';
            code_in   <= '0';
            wait for CLK_PERIOD;
            rst <= '0';
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;

        procedure send_bit(b : in std_logic) is
        begin
            code_in   <= b;
            bit_ready <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            bit_ready <= '0';
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;

    begin
        report "=== START tb_access_module (Pattern: 10+10+10*1) ===" severity note;

        -- TEST 1: Shortest valid sequence (101011)
        do_reset;
        check_bit("T1 After reset: CODE_OK = 0", code_ok, '0');
        send_bit('1'); send_bit('0'); send_bit('1'); send_bit('0'); send_bit('1');
        check_bit("T1 After 10101 (before final 1): CODE_OK = 0", code_ok, '0');
        send_bit('1');
        check_bit("T1 After 101011: CODE_OK = 1", code_ok, '1');

        -- Verify latch stays unlocked on extra bits
        send_bit('0');
        send_bit('1');
        check_bit("T1 Latch held after extra bits: CODE_OK = 1", code_ok, '1');

        -- TEST 2: Extended valid sequence with zero repetitions (1000100101)
        do_reset;
        send_bit('1');
        send_bit('0'); send_bit('0'); send_bit('0'); -- 0+ in S2
        send_bit('1');
        send_bit('0'); send_bit('0');                -- 0+ in S4
        send_bit('1');
        send_bit('0');                               -- 0* in S6
        check_bit("T2 After 100010010 (before final 1): CODE_OK = 0", code_ok, '0');
        send_bit('1');
        check_bit("T2 After 1000100101: CODE_OK = 1", code_ok, '1');

        -- TEST 3: Invalid bit recovery (partial overlap) + Async RST (1101101011)
        do_reset;
        send_bit('1'); -- S1
        send_bit('1'); -- stays S1
        send_bit('0'); -- S2
        send_bit('1'); -- S3
        send_bit('1'); -- falls back to S1 (partial overlap preserved)
        send_bit('0'); -- S2
        send_bit('1'); -- S3
        send_bit('0'); -- S4
        send_bit('1'); -- S5
        check_bit("T3 Before final bit of 1101101011: CODE_OK = 0", code_ok, '0');
        send_bit('1'); -- S7
        check_bit("T3 After overlap recovery 1101101011: CODE_OK = 1", code_ok, '1');

        -- Asynchronous reset check (no clock edge needed)
        rst <= '1';
        wait for 2 ns;
        check_bit("T3 Async RST clears CODE_OK immediately", code_ok, '0');
        rst <= '0';

        -- TEST 4: Invalid sequence does not unlock (1001100)
        do_reset;
        send_bit('1'); send_bit('0'); send_bit('0');
        send_bit('1'); send_bit('1'); send_bit('0'); send_bit('0');
        check_bit("T4 Invalid sequence 1001100 stays locked", code_ok, '0');

        report "=== SUMMARY tb_access_module: " &
               integer'image(pass_cnt) & " PASSED, " &
               integer'image(fail_cnt) & " FAILED ===" severity note;

        sim_done <= true;
        wait;
    end process;

end Behavioral;