
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_main_1 is
end tb_main_1;

architecture test of tb_main_1 is

    ----------------------------------------------------------------
    -- TESTBENCH SIGNALS
    ----------------------------------------------------------------

    signal clk       : std_logic := '0';
    signal clk_2     : std_logic := '0';
    signal rst       : std_logic := '0';
    signal code_in   : std_logic := '0';
    signal bit_ready : std_logic := '0';
    signal exec      : std_logic := '0';

    signal oper : std_logic_vector(2 downto 0) := (others => '0');
    signal a    : std_logic_vector(3 downto 0) := (others => '0');

    signal c : std_logic_vector(7 downto 0);

    signal ca, cb, cc, cd : std_logic;
    signal ce, cf, cg, cp : std_logic;
    signal an3, an2, an1, an0 : std_logic;

    constant CLK_PERIOD : time := 20 ns;

    signal done : boolean := false;

begin

    ----------------------------------------------------------------
    -- UNIT UNDER TEST
    ----------------------------------------------------------------

    uut : entity work.main
        port map (
            clk       => clk,
            clk_2     => clk_2,
            rst       => rst,
            code_in   => code_in,
            bit_ready => bit_ready,
            exec      => exec,
            oper      => oper,
            a         => a,
            c         => c,
            ca        => ca,
            cb        => cb,
            cc        => cc,
            cd        => cd,
            ce        => ce,
            cf        => cf,
            cg        => cg,
            cp        => cp,
            an3       => an3,
            an2       => an2,
            an1       => an1,
            an0       => an0
        );


    ----------------------------------------------------------------
    -- CALCULATOR CLOCK
    ----------------------------------------------------------------

    clk_gen : process
    begin
        while not done loop
            clk <= '0';
            wait for CLK_PERIOD / 2;

            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;

        wait;
    end process;


    ----------------------------------------------------------------
    -- DISPLAY CLOCK (50 MHz)
    ----------------------------------------------------------------

    clk2_gen : process
    begin
        while not done loop
            clk_2 <= '0';
            wait for 10 ns;

            clk_2 <= '1';
            wait for 10 ns;
        end loop;

        wait;
    end process;


    ----------------------------------------------------------------
    -- AUTOMATED TESTS
    ----------------------------------------------------------------

    stim : process

        variable tests_passed : integer := 0;
        variable tests_failed : integer := 0;

        ------------------------------------------------------------
        -- Advance one calculator clock cycle
        ------------------------------------------------------------

        procedure tick is
        begin
            wait until rising_edge(clk);
            wait for 1 ns;
        end procedure;


        ------------------------------------------------------------
        -- Send one access-code bit
        ------------------------------------------------------------

        procedure send_bit(b : std_logic) is
        begin
            code_in <= b;
            wait for 2 ns;

            bit_ready <= '1';
            wait for 5 ns;

            bit_ready <= '0';
            wait for 5 ns;
        end procedure;


        ------------------------------------------------------------
        -- Reset the system
        ------------------------------------------------------------

        procedure reset_system is
        begin
            rst <= '1';

            for i in 1 to 2 loop
                tick;
            end loop;

            bit_ready <= '1';
            wait for 5 ns;

            bit_ready <= '0';
            wait for 5 ns;

            rst <= '0';
            wait for CLK_PERIOD;
        end procedure;


        ------------------------------------------------------------
        -- Verify the accumulator result
        ------------------------------------------------------------

        procedure check_c(
            expected : natural;
            test_name : string
        ) is
        begin
            if unsigned(c) = to_unsigned(expected, 8) then

                report "PASS: " & test_name
                    severity note;

                tests_passed := tests_passed + 1;

            else

                report "FAIL: " & test_name &
                       " Expected=" & integer'image(expected) &
                       " Actual=" &
                       integer'image(to_integer(unsigned(c)))
                    severity error;

                tests_failed := tests_failed + 1;

            end if;
        end procedure;


        ------------------------------------------------------------
        -- Execute simple operations:
        -- LOAD, ADD, SUBTRACT and NOR
        ------------------------------------------------------------

        procedure run_simple(
            operation : std_logic_vector(2 downto 0);
            operand_a : std_logic_vector(3 downto 0);
            expected  : natural;
            test_name : string
        ) is
        begin
            wait until falling_edge(clk);

            oper <= operation;
            a <= operand_a;
            exec <= '1';

            -- IDLE2 -> START -> operation -> DONE
            for i in 1 to 3 loop
                tick;
            end loop;

            check_c(expected, test_name);

            -- Release EXEC so the FSM can return to IDLE2.
            wait until falling_edge(clk);
            exec <= '0';

            tick;
        end procedure;


        ------------------------------------------------------------
        -- Execute multiplication
        --
        -- MUL3 increments the counter.
        -- MUL4 adds the original C.
        -- Each multiplication iteration takes two clock cycles.
        ------------------------------------------------------------

        procedure run_multiply(
            operand_a : std_logic_vector(3 downto 0);
            expected  : natural;
            test_name : string
        ) is
            variable cycles : integer;
        begin
            wait until falling_edge(clk);

            oper <= "011";
            a <= operand_a;
            exec <= '1';

            if unsigned(operand_a) = 0 then
                cycles := 4;
            else
                cycles := 4 + (2 * to_integer(unsigned(operand_a)));
            end if;

            for i in 1 to cycles loop
                tick;
            end loop;

            check_c(expected, test_name);

            wait until falling_edge(clk);
            exec <= '0';

            tick;
        end procedure;


        ------------------------------------------------------------
        -- Execute the composite operation
        --
        -- Current group configuration:
        -- (C - A + 5*A) NOR original_C
        --
        -- Five additions are performed.
        -- Total execution time = 17 calculator clock cycles.
        ------------------------------------------------------------

        procedure run_composite(
            operand_a : std_logic_vector(3 downto 0);
            expected  : natural;
            test_name : string
        ) is
        begin
            wait until falling_edge(clk);

            oper <= "101";
            a <= operand_a;
            exec <= '1';

            for i in 1 to 17 loop
                tick;
            end loop;

            check_c(expected, test_name);

            wait until falling_edge(clk);
            exec <= '0';

            tick;
        end procedure;


    begin

        ----------------------------------------------------------------
        -- TEST 0: INITIAL RESET
        ----------------------------------------------------------------

        report "========================================";
        report "STARTING CALCULATOR SYSTEM TESTS";
        report "========================================";

        reset_system;


        ----------------------------------------------------------------
        -- TEST 1: VALID ACCESS AND INITIAL LOAD
        ----------------------------------------------------------------

        report "TEST GROUP 1: VALID ACCESS";

        -- Valid access sequence for OPTION2 = 5:
        -- 1 0+ 1 0+ 1 0* 1
        -- Example: 101011

        send_bit('1');
        send_bit('0');
        send_bit('1');
        send_bit('0');
        send_bit('1');
        send_bit('1');

        tick;

        report "Valid access sequence transmitted";

        run_simple(
            "000",
            "1010",
            10,
            "LOAD: C = 10"
        );


        ----------------------------------------------------------------
        -- TEST 2: INVALID ACCESS CODE
        ----------------------------------------------------------------

        report "TEST GROUP 2: INVALID ACCESS";

        reset_system;

        -- Invalid sequence: 101010
        send_bit('1');
        send_bit('0');
        send_bit('1');
        send_bit('0');
        send_bit('1');
        send_bit('0');

        -- Attempt to add 5 without valid access.
        wait until falling_edge(clk);

        oper <= "001";
        a <= "0101";
        exec <= '1';

        for i in 1 to 5 loop
            tick;
        end loop;

        check_c(
            10,
            "INVALID ACCESS: operation must not execute"
        );

        wait until falling_edge(clk);
        exec <= '0';

        tick;


        ----------------------------------------------------------------
        -- TEST 3: RESET AND VALID ACCESS AGAIN
        ----------------------------------------------------------------

        report "TEST GROUP 3: RE-ESTABLISH VALID ACCESS";

        reset_system;

        send_bit('1');
        send_bit('0');
        send_bit('1');
        send_bit('0');
        send_bit('1');
        send_bit('1');

        tick;

        report "Valid access restored";


        ----------------------------------------------------------------
        -- TEST 4: LOAD
        ----------------------------------------------------------------

        report "TEST GROUP 4: LOAD";

        run_simple(
            "000",
            "1010",
            10,
            "LOAD: C = 10"
        );


        ----------------------------------------------------------------
        -- TEST 5: ADDITION
        ----------------------------------------------------------------

        report "TEST GROUP 5: ADDITION";

        run_simple(
            "001",
            "0101",
            15,
            "ADD: 10 + 5 = 15"
        );


        ----------------------------------------------------------------
        -- TEST 6: SUBTRACTION
        ----------------------------------------------------------------

        report "TEST GROUP 6: SUBTRACTION";

        run_simple(
            "010",
            "0101",
            10,
            "SUBTRACT: 15 - 5 = 10"
        );


        ----------------------------------------------------------------
        -- TEST 7: MULTIPLICATION
        ----------------------------------------------------------------

        report "TEST GROUP 7: MULTIPLICATION";

        run_simple(
            "000",
            "0110",
            6,
            "Prepare multiplication: C = 6"
        );

        run_multiply(
            "0100",
            24,
            "MULTIPLY: 6 * 4 = 24"
        );


        ----------------------------------------------------------------
        -- TEST 8: MULTIPLICATION BY ZERO
        ----------------------------------------------------------------

        report "TEST GROUP 8: MULTIPLICATION BY ZERO";

        run_simple(
            "000",
            "1001",
            9,
            "Prepare multiplication by zero: C = 9"
        );

        run_multiply(
            "0000",
            0,
            "MULTIPLY: 9 * 0 = 0"
        );


        ----------------------------------------------------------------
        -- TEST 9: NOR LOGICAL OPERATION
        ----------------------------------------------------------------

        report "TEST GROUP 9: LOGICAL OPERATION";

        run_simple(
            "000",
            "1100",
            12,
            "Prepare NOR: C = 12"
        );

        -- NOT (12 OR 12) = NOT 12 = 243
        run_simple(
            "100",
            "1100",
            243,
            "NOR: NOT (12 OR 12) = 243"
        );


        ----------------------------------------------------------------
        -- TEST 10: COMPOSITE OPERATION
        ----------------------------------------------------------------

        report "TEST GROUP 10: COMPOSITE OPERATION";

        run_simple(
            "000",
            "1100",
            12,
            "Prepare composite: original C = 12"
        );

        -- C = 12, A = 3
        -- 12 - 3 + (5 * 3) = 24
        -- 24 NOR 12 = NOT 28 = 227

        run_composite(
            "0011",
            227,
            "COMPOSITE: (12 - 3 + 5*3) NOR 12 = 227"
        );


        ----------------------------------------------------------------
        -- TEST 11: SUBTRACTION UNDERFLOW
        ----------------------------------------------------------------

        report "TEST GROUP 11: SUBTRACTION UNDERFLOW";

        run_simple(
            "000",
            "0011",
            3,
            "Prepare underflow: C = 3"
        );

        -- 8-bit unsigned arithmetic:
        -- 3 - 5 = -2
        -- -2 modulo 256 = 254

        run_simple(
            "010",
            "0101",
            254,
            "SUBTRACTION UNDERFLOW: 3 - 5 = 254"
        );


        ----------------------------------------------------------------
        -- TEST 12: ADDITION OVERFLOW
        ----------------------------------------------------------------

        report "TEST GROUP 12: ADDITION OVERFLOW";

        run_simple(
            "000",
            "1111",
            15,
            "Prepare overflow: C = 15"
        );

        -- Add 15 sixteen times.
        for i in 1 to 16 loop

            run_simple(
                "001",
                "1111",
                (15 + (i * 15)) mod 256,
                "OVERFLOW BUILD-UP: addition " & integer'image(i)
            );

        end loop;

        check_c(
            255,
            "OVERFLOW PREPARATION: C = 255"
        );

        -- 255 + 1 = 256, which wraps to zero in 8 bits.
        run_simple(
            "001",
            "0001",
            0,
            "ADDITION OVERFLOW: 255 + 1 = 0"
        );


        ----------------------------------------------------------------
        -- FINAL TEST REPORT
        ----------------------------------------------------------------

        report "========================================";
        report "FINAL TEST SUMMARY";
        report "PASSED: " & integer'image(tests_passed);
        report "FAILED: " & integer'image(tests_failed);
        report "========================================";

        -- Stop simulation if any test failed.
        assert tests_failed = 0
            report "TESTBENCH FAILURE: Some tests failed"
            severity failure;

        -- Detect if the testbench did not execute any checks.
        assert tests_passed > 0
            report "TESTBENCH ERROR: No tests were executed"
            severity failure;

        if tests_failed = 0 then
            report "ALL TESTS PASSED SUCCESSFULLY"
                severity note;
        end if;

        done <= true;

        wait;

    end process;

end test;
