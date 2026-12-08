library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_main_1 is
end tb_main_1;

architecture Behavioral of tb_main_1 is

    component main
        Generic (
            DEBOUNCE_LIMIT : integer := 500000
        );
        Port (
            clk       : in  std_logic;
            clk_2     : in  std_logic;
            rst       : in  std_logic;
            code_in   : in  std_logic;
            bit_ready : in  std_logic;
            exec      : in  std_logic;
            oper      : in  std_logic_vector(2 downto 0);
            A         : in  std_logic_vector(3 downto 0);
            C         : out std_logic_vector(7 downto 0);
            ca, cb, cc, cd, ce, cf, cg, cp : out std_logic;
            an3, an2, an1, an0             : out std_logic
        );
    end component;

    constant CLK_PERIOD : time    := 20 ns; -- 50 MHz
    constant SIM_DEB    : integer := 3;     -- Fast debounce override for simulation
    constant HOLD_CLKS  : integer := SIM_DEB + 5;

    signal clk       : std_logic := '0'; -- Manual step button (BTN2)
    signal clk_2     : std_logic := '0'; -- 50 MHz system clock
    signal rst       : std_logic := '0';
    signal code_in   : std_logic := '0';
    signal bit_ready : std_logic := '0';
    signal exec      : std_logic := '0';
    signal oper      : std_logic_vector(2 downto 0) := "000";
    signal A         : std_logic_vector(3 downto 0) := "0000";
    signal C         : std_logic_vector(7 downto 0);
    signal ca, cb, cc, cd, ce, cf, cg, cp : std_logic;
    signal an3, an2, an1, an0             : std_logic;
    signal sim_done  : boolean := false;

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

    uut: main
        generic map (
            DEBOUNCE_LIMIT => SIM_DEB
        )
        port map (
            clk       => clk,
            clk_2     => clk_2,
            rst       => rst,
            code_in   => code_in,
            bit_ready => bit_ready,
            exec      => exec,
            oper      => oper,
            A         => A,
            C         => C,
            ca => ca, cb => cb, cc => cc, cd => cd,
            ce => ce, cf => cf, cg => cg, cp => cp,
            an3 => an3, an2 => an2, an1 => an1, an0 => an0
        );

    -- 50 MHz system clock (clk_2)
    clk2_proc: process
    begin
        while not sim_done loop
            clk_2 <= '0'; wait for CLK_PERIOD / 2;
            clk_2 <= '1'; wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;

    stim_proc: process
        variable pass_cnt : integer := 0;
        variable fail_cnt : integer := 0;

        procedure wait_clks(n : in integer) is
        begin
            for i in 1 to n loop
                wait until rising_edge(clk_2);
            end loop;
            wait for 1 ns;
        end procedure;

        procedure check_c(
            label_str : in string;
            expected  : in std_logic_vector(7 downto 0)
        ) is
        begin
            if C = expected then
                report "[PASS] " & label_str & " -> C = 0x" & to_hex8(C) severity note;
                pass_cnt := pass_cnt + 1;
            else
                report "[FAIL] " & label_str &
                       " | expected=0x" & to_hex8(expected) &
                       " got=0x" & to_hex8(C)
                    severity error;
                fail_cnt := fail_cnt + 1;
            end if;
        end procedure;

        procedure do_reset is
        begin
            rst       <= '1';
            clk       <= '0';
            bit_ready <= '0';
            exec      <= '0';
            code_in   <= '0';
            wait_clks(3);
            rst <= '0';
            wait_clks(3);
        end procedure;

        -- Debounced press + release of BIT_READY (BTN3)
        procedure press_bit(b : in std_logic) is
        begin
            code_in   <= b;
            bit_ready <= '1';
            wait_clks(HOLD_CLKS);
            bit_ready <= '0';
            wait_clks(HOLD_CLKS);
        end procedure;

        -- Debounced press + release of manual CLK (BTN2)
        procedure press_step is
        begin
            clk <= '1';
            wait_clks(HOLD_CLKS);
            clk <= '0';
            wait_clks(HOLD_CLKS);
        end procedure;

        -- Execute single-cycle operation (000 Load, 001 Add, 010 Sub, 100 NOR)
        procedure run_single_op(
            op_code : in std_logic_vector(2 downto 0);
            a_val   : in std_logic_vector(3 downto 0)
        ) is
        begin
            oper <= op_code;
            A    <= a_val;
            exec <= '1';
            wait_clks(HOLD_CLKS); -- Debounce EXEC high
            press_step;           -- IDLE2 -> START
            press_step;           -- START -> OP
            press_step;           -- OP -> DONE (C updated)
            exec <= '0';
            wait_clks(HOLD_CLKS); -- Debounce EXEC low
            press_step;           -- DONE -> IDLE2
        end procedure;

        -- Execute Multiply (011) with reverted MUL4 self-loop
        procedure run_mul(a_val : in std_logic_vector(3 downto 0)) is
            variable count_a : integer;
        begin
            count_a := to_integer(unsigned(a_val));
            oper <= "011";
            A    <= a_val;
            exec <= '1';
            wait_clks(HOLD_CLKS);
            press_step; -- IDLE2 -> START
            press_step; -- START -> MUL1
            press_step; -- MUL1 -> MUL2 (clear C, rst cnt, copy C)
            if count_a = 0 then
                press_step; -- MUL2 -> DONE
            else
                press_step; -- MUL2 -> MUL3
                press_step; -- MUL3 -> MUL4 (cnt = 1)
                for i in 1 to count_a loop
                    press_step; -- MUL4 add + inc (exits to DONE on last iter)
                end loop;
            end if;
            exec <= '0';
            wait_clks(HOLD_CLKS);
            press_step; -- DONE -> IDLE2
        end procedure;

        -- Execute Composite Sequence (101): C = (C - 1*A + 5*A) NOR C
        procedure run_comb(a_val : in std_logic_vector(3 downto 0)) is
        begin
            oper <= "101";
            A    <= a_val;
            exec <= '1';
            wait_clks(HOLD_CLKS);
            press_step; -- IDLE2 -> START
            press_step; -- START -> COMB1 (copy_c)
            press_step; -- COMB1 -> COMB2 (rst_counter)
            press_step; -- COMB2 -> COMB3 (C - A)
            press_step; -- COMB3 -> COMB4
            for i in 1 to 5 loop
                press_step; -- COMB4 -> COMB5
                press_step; -- COMB5 -> COMB4 (+A, inc_counter)
            end loop;
            press_step; -- COMB4 -> COMB6 (equal_k=1 -> NOR with copy_of_C)
            press_step; -- COMB6 -> DONE
            exec <= '0';
            wait_clks(HOLD_CLKS);
            press_step; -- DONE -> IDLE2
        end procedure;

    begin
        report "=== START tb_main_1 (Full System Verification) ===" severity note;

        -- 0. Reset & verify locked mode blocks operations
        do_reset;
        run_single_op("000", "0111"); -- Attempt Load 7 while locked
        check_c("Locked mode blocks LOAD before unlock", x"00");

        -- 1. Unlock with shortest valid access code: 101011
        --    No extra manual CLK press after last bit (tests auto IDLE1 -> IDLE2)
        press_bit('1'); press_bit('0'); press_bit('1');
        press_bit('0'); press_bit('1'); press_bit('1');

        -- 2. Table 2 Row 1: Load (000) | Init C=12, A=5 -> Expected C=5 (0x05)
        run_single_op("000", "1100"); -- Init C = 12 (0x0C)
        run_single_op("000", "0101"); -- Load A = 5
        check_c("Op 000 Load (A=5, Init C=12)", x"05");

        -- 3. Table 2 Row 2: Add (001) | Init C=10, A=7 -> Expected C=17 (0x11)
        run_single_op("000", "1010"); -- Init C = 10
        run_single_op("001", "0111"); -- Add A = 7
        check_c("Op 001 Add (10 + 7 = 17)", x"11");

        -- 4. Table 2 Row 3: Sub positive (010) | Init C=10, A=4 -> Expected C=6 (0x06)
        run_single_op("000", "1010"); -- Init C = 10
        run_single_op("010", "0100"); -- Sub A = 4
        check_c("Op 010 Subtract positive (10 - 4 = 6)", x"06");

        -- 5. Table 2 Row 4: Sub negative (010) | Init C=4, A=10 -> Expected C=-6 (0xFA)
        run_single_op("000", "0100"); -- Init C = 4
        run_single_op("010", "1010"); -- Sub A = 10
        check_c("Op 010 Subtract negative (4 - 10 = -6 / 0xFA)", x"FA");

        -- 6. Table 2 Row 5: Multiply (011) | Init C=5, A=3 -> Expected C=15 (0x0F)
        run_single_op("000", "0101"); -- Init C = 5
        run_mul("0011");              -- Mul A = 3
        check_c("Op 011 Multiply (5 * 3 = 15)", x"0F");

        -- 6b. Multiply edge case A=0 | Init C=15, A=0 -> Expected C=0 (0x00)
        run_mul("0000");
        check_c("Op 011 Multiply edge case (15 * 0 = 0)", x"00");

        -- 7. Table 2 Row 6: Logical NOR (100) | Init C=12, A=5 -> Expected C=0xF2
        run_single_op("000", "1100"); -- Init C = 12
        run_single_op("100", "0101"); -- NOR A = 5
        check_c("Op 100 Logical NOR (5 NOR 12 = 0xF2)", x"F2");

        -- 8. Table 2 Row 7: Composite Sequence negative (101) | Init C=3, A=2 -> Expected C=0xF4
        run_single_op("000", "0011"); -- Init C = 3
        run_comb("0010");             -- A = 2 -> (3 - 2 + 10) NOR 3 = 0x0B NOR 0x03 = 0xF4
        check_c("Op 101 Sequence negative (A=2, Init C=3 -> 0xF4)", x"F4");

        -- 9. Table 2 Row 8: Composite Sequence positive (101) | Init C=-10 (0xF6), A=3 -> Expected C=0x09
        run_single_op("000", "0000"); -- C = 0
        run_single_op("010", "1010"); -- C = 0 - 10 = -10 (0xF6)
        check_c("Setup Init C = -10 (0xF6)", x"F6");
        run_comb("0011");             -- A = 3 -> (0xF6 - 3 + 15) NOR 0xF6 = 0x02 NOR 0xF6 = 0x09
        check_c("Op 101 Sequence positive (A=3, Init C=-10 -> 0x09)", x"09");

        -- 10. Verify RST relocks system and clears C
        do_reset;
        check_c("Reset clears C to 0x00", x"00");
        run_single_op("000", "0101"); -- Must be ignored while locked
        check_c("Post-reset locked mode blocks LOAD", x"00");

        report "=== SUMMARY tb_main_1: " &
               integer'image(pass_cnt) & " PASSED, " &
               integer'image(fail_cnt) & " FAILED ===" severity note;

        sim_done <= true;
        wait;
    end process;

end Behavioral;