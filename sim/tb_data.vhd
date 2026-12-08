library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_data is
end tb_data;

architecture Behavioral of tb_data is

    component data
        Port (
            clk           : in  std_logic;
            rst           : in  std_logic;
            step          : in  std_logic;
            arith         : in  std_logic;
            sub           : in  std_logic;
            logic_op      : in  std_logic;
            clear_c       : in  std_logic;
            load_c        : in  std_logic;
            copy_c        : in  std_logic;
            sel_copy_of_C : in  std_logic;
            rst_counter   : in  std_logic;
            inc_counter   : in  std_logic;
            equal         : out std_logic;
            equal_k       : out std_logic;
            A             : in  std_logic_vector(3 downto 0);
            C             : out std_logic_vector(7 downto 0)
        );
    end component;

    constant CLK_PERIOD : time := 20 ns;

    signal clk           : std_logic := '0';
    signal rst           : std_logic := '0';
    signal step          : std_logic := '0';
    signal arith         : std_logic := '0';
    signal sub           : std_logic := '0';
    signal logic_op      : std_logic := '0';
    signal clear_c       : std_logic := '0';
    signal load_c        : std_logic := '0';
    signal copy_c        : std_logic := '0';
    signal sel_copy_of_C : std_logic := '0';
    signal rst_counter   : std_logic := '0';
    signal inc_counter   : std_logic := '0';
    signal equal         : std_logic;
    signal equal_k       : std_logic;
    signal A             : std_logic_vector(3 downto 0) := (others => '0');
    signal C             : std_logic_vector(7 downto 0);
    signal sim_done      : boolean := false;

    function to_hex4(n : std_logic_vector(3 downto 0)) return character is
    begin
        case n is
            when "0000" => return '0'; when "0001" => return '1';
            when "0010" => return '2'; when "0011" => return '3';
            when "0100" => return '4'; when "0101" => return '5';
            when "0110" => return '6'; when "0111" => return '7';
            when "1000" => return '8'; when "1001" => return '9';
            when "1010" => return 'A'; when "1011" => return 'B';
            when "1100" => return 'C'; when "1101" => return 'D';
            when "1110" => return 'E'; when "1111" => return 'F';
            when others => return 'X';
        end case;
    end function;

    function to_hex8(v : std_logic_vector(7 downto 0)) return string is
        variable s : string(1 to 2);
    begin
        s(1) := to_hex4(v(7 downto 4));
        s(2) := to_hex4(v(3 downto 0));
        return s;
    end function;

begin

    uut: data
        port map (
            clk           => clk,
            rst           => rst,
            step          => step,
            arith         => arith,
            sub           => sub,
            logic_op      => logic_op,
            clear_c       => clear_c,
            load_c        => load_c,
            copy_c        => copy_c,
            sel_copy_of_C => sel_copy_of_C,
            rst_counter   => rst_counter,
            inc_counter   => inc_counter,
            equal         => equal,
            equal_k       => equal_k,
            A             => A,
            C             => C
        );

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

        procedure check_vec(
            label_str : in string;
            actual    : in std_logic_vector(7 downto 0);
            expected  : in std_logic_vector(7 downto 0)
        ) is
        begin
            if actual = expected then
                report "[PASS] " & label_str & " (C = 0x" & to_hex8(actual) & ")" severity note;
                pass_cnt := pass_cnt + 1;
            else
                report "[FAIL] " & label_str &
                       " | expected=0x" & to_hex8(expected) &
                       " got=0x" & to_hex8(actual)
                    severity error;
                fail_cnt := fail_cnt + 1;
            end if;
        end procedure;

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

        procedure clear_ctrls is
        begin
            arith         <= '0';
            sub           <= '0';
            logic_op      <= '0';
            clear_c       <= '0';
            load_c        <= '0';
            copy_c        <= '0';
            sel_copy_of_C <= '0';
            rst_counter   <= '0';
            inc_counter   <= '0';
        end procedure;

        procedure do_step is
        begin
            step <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            step <= '0';
            clear_ctrls;
            wait for 1 ns;
        end procedure;

    begin
        report "=== START tb_data ===" severity note;

        -- 1. Async reset
        clear_ctrls;
        rst <= '1';
        wait for CLK_PERIOD;
        rst <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        check_vec("Reset clears C", C, x"00");

        -- 2. Step gating check (step = 0 must ignore load_c)
        A      <= "0101"; -- 5
        load_c <= '1';
        step   <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        clear_ctrls;
        check_vec("Step=0 holds C unchanged", C, x"00");

        -- 3. Load: C = 10 (0x0A)
        A <= "1010"; load_c <= '1'; do_step;
        check_vec("Load A=10", C, x"0A");

        -- 4. Add: 10 + 7 = 17 (0x11)
        A <= "0111"; arith <= '1'; load_c <= '1'; do_step;
        check_vec("Add 10 + 7 = 17", C, x"11");

        -- 5. Subtract (positive): load 10, then 10 - 4 = 6 (0x06)
        A <= "1010"; load_c <= '1'; do_step;
        A <= "0100"; arith <= '1'; sub <= '1'; load_c <= '1'; do_step;
        check_vec("Sub positive 10 - 4 = 6", C, x"06");

        -- 6. Subtract (negative): load 4, then 4 - 10 = -6 (0xFA)
        A <= "0100"; load_c <= '1'; do_step;
        A <= "1010"; arith <= '1'; sub <= '1'; load_c <= '1'; do_step;
        check_vec("Sub negative 4 - 10 = -6 (0xFA)", C, x"FA");

        -- 7. Logical NOR: load 12, then 5 NOR 12 = 0xF2
        A <= "1100"; load_c <= '1'; do_step;
        A <= "0101"; logic_op <= '1'; load_c <= '1'; do_step;
        check_vec("NOR 5 NOR 12 = 0xF2", C, x"F2");

        -- 8. Copy + Clear + Add copy_of_C (repeated-addition datapath path)
        A <= "0101"; load_c <= '1'; do_step;               -- C = 5
        copy_c <= '1'; clear_c <= '1'; do_step;            -- copy_of_C = 5, C = 0
        check_vec("Clear C while copying to copy_of_C", C, x"00");
        sel_copy_of_C <= '1'; arith <= '1'; load_c <= '1'; do_step; -- 0 + 5 = 5
        sel_copy_of_C <= '1'; arith <= '1'; load_c <= '1'; do_step; -- 5 + 5 = 10
        check_vec("Accumulate copy_of_C twice = 0x0A", C, x"0A");

        -- 9. Counter + equal (A=3) + equal_k (=5)
        A <= "0011"; -- 3
        rst_counter <= '1'; do_step;
        check_bit("Counter=0 -> equal=0", equal, '0');
        check_bit("Counter=0 -> equal_k=0", equal_k, '0');

        for i in 1 to 3 loop
            inc_counter <= '1'; do_step;
        end loop;
        check_bit("Counter=3 (A=3) -> equal=1", equal, '1');
        check_bit("Counter=3 -> equal_k=0", equal_k, '0');

        for i in 4 to 5 loop
            inc_counter <= '1'; do_step;
        end loop;
        check_bit("Counter=5 -> equal_k=1", equal_k, '1');

        report "=== SUMMARY tb_data: " &
               integer'image(pass_cnt) & " PASSED, " &
               integer'image(fail_cnt) & " FAILED ===" severity note;

        sim_done <= true;
        wait;
    end process;

end Behavioral;