library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_control is
end tb_control;

architecture Behavioral of tb_control is

    component control
        Port (
            clk           : in  std_logic;
            rst           : in  std_logic;
            code_ok       : in  std_logic;
            exec          : in  std_logic;
            step          : in  std_logic;
            oper          : in  std_logic_vector(2 downto 0);
            arith         : out std_logic;
            sub           : out std_logic;
            logic_op      : out std_logic;
            clear_c       : out std_logic;
            load_c        : out std_logic;
            copy_c        : out std_logic;
            sel_copy_of_C : out std_logic;
            rst_counter   : out std_logic;
            inc_counter   : out std_logic;
            equal         : in  std_logic;
            equal_k       : in  std_logic;
            ready         : out std_logic
        );
    end component;

    constant CLK_PERIOD : time := 20 ns;

    signal clk           : std_logic := '0';
    signal rst           : std_logic := '0';
    signal code_ok       : std_logic := '0';
    signal exec          : std_logic := '0';
    signal step          : std_logic := '0';
    signal oper          : std_logic_vector(2 downto 0) := "000";
    signal arith         : std_logic;
    signal sub           : std_logic;
    signal logic_op      : std_logic;
    signal clear_c       : std_logic;
    signal load_c        : std_logic;
    signal copy_c        : std_logic;
    signal sel_copy_of_C : std_logic;
    signal rst_counter   : std_logic;
    signal inc_counter   : std_logic;
    signal equal         : std_logic := '0';
    signal equal_k       : std_logic := '0';
    signal ready         : std_logic;
    signal sim_done      : boolean   := false;

begin

    uut: control
        port map (
            clk           => clk,
            rst           => rst,
            code_ok       => code_ok,
            exec          => exec,
            step          => step,
            oper          => oper,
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
            ready         => ready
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

        procedure check_cond(
            label_str : in string;
            cond      : in boolean
        ) is
        begin
            if cond then
                report "[PASS] " & label_str severity note;
                pass_cnt := pass_cnt + 1;
            else
                report "[FAIL] " & label_str severity error;
                fail_cnt := fail_cnt + 1;
            end if;
        end procedure;

        procedure do_step is
        begin
            step <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            step <= '0';
            wait for 1 ns;
        end procedure;

    begin
        report "=== START tb_control ===" severity note;

        -- 1. Reset -> IDLE1 (ready = 0)
        rst <= '1';
        wait for CLK_PERIOD;
        rst <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        check_cond("Reset enters IDLE1 (ready=0)", ready = '0');

        -- 2. Auto-unlock IDLE1 -> IDLE2 when code_ok = 1 (without step)
        code_ok <= '1';
        step    <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        check_cond("Auto-unlock IDLE1->IDLE2 without step (ready=1)", ready = '1');

        -- 3. Step gating in IDLE2 (exec=1 with step=0 stays in IDLE2)
        exec <= '1';
        oper <= "000";
        wait until rising_edge(clk);
        wait for 1 ns;
        check_cond("Step=0 keeps FSM in IDLE2 (ready=1)", ready = '1');

        -- 4. LOAD (000)
        do_step; -- IDLE2 -> START
        check_cond("LOAD: entered START (ready=0)", ready = '0');
        do_step; -- START -> LOAD
        check_cond("LOAD state outputs (load_c=1, arith=0, sub=0, logic_op=0)",
                   load_c = '1' and arith = '0' and sub = '0' and logic_op = '0');
        do_step; -- LOAD -> DONE
        exec <= '0';
        do_step; -- DONE -> IDLE2
        check_cond("LOAD returned to IDLE2 (ready=1)", ready = '1');

        -- 5. ADD (001)
        exec <= '1'; oper <= "001";
        do_step; -- START
        do_step; -- ADD
        check_cond("ADD state outputs (arith=1, sub=0, load_c=1)",
                   arith = '1' and sub = '0' and load_c = '1' and logic_op = '0');
        do_step; -- DONE
        exec <= '0'; do_step; -- IDLE2

        -- 6. SUBTRACT (010)
        exec <= '1'; oper <= "010";
        do_step; -- START
        do_step; -- SUBTRACT
        check_cond("SUBTRACT state outputs (arith=1, sub=1, load_c=1)",
                   arith = '1' and sub = '1' and load_c = '1');
        do_step; -- DONE
        exec <= '0'; do_step; -- IDLE2

        -- 7. NOR_OP (100)
        exec <= '1'; oper <= "100";
        do_step; -- START
        do_step; -- NOR_OP
        check_cond("NOR_OP state outputs (logic_op=1, load_c=1, arith=0)",
                   logic_op = '1' and load_c = '1' and arith = '0');
        do_step; -- DONE
        exec <= '0'; do_step; -- IDLE2

        -- 8. MUL (011) edge case A=0 (equal=1 at MUL2 -> DONE)
        exec <= '1'; oper <= "011"; equal <= '1';
        do_step; -- START
        do_step; -- MUL1
        check_cond("MUL1 outputs (rst_counter, clear_c, copy_c)",
                   rst_counter = '1' and clear_c = '1' and copy_c = '1');
        do_step; -- MUL2 (equal=1)
        do_step; -- DONE
        exec <= '0'; do_step; -- IDLE2
        check_cond("MUL A=0 shortcut returned to IDLE2", ready = '1');

        -- 9. MUL (011) normal path with reverted MUL4 self-loop
        exec <= '1'; oper <= "011"; equal <= '0';
        do_step; -- START
        do_step; -- MUL1
        do_step; -- MUL2 (equal=0)
        do_step; -- MUL3
        check_cond("MUL3 outputs (inc_counter=1, load_c=0)",
                   inc_counter = '1' and load_c = '0');
        do_step; -- MUL4 (iter 1, equal=0)
        check_cond("MUL4 iter 1 outputs (inc_counter, sel_copy_of_C, arith, load_c)",
                   inc_counter = '1' and sel_copy_of_C = '1' and arith = '1' and load_c = '1');
        do_step; -- MUL4 self-loop (iter 2, equal=0)
        check_cond("MUL4 self-loop maintained while equal=0",
                   inc_counter = '1' and sel_copy_of_C = '1' and arith = '1' and load_c = '1');
        equal <= '1';
        do_step; -- MUL4 -> DONE
        check_cond("MUL4 exited to DONE on equal=1 (load_c=0)", load_c = '0' and ready = '0');
        exec <= '0'; do_step; -- IDLE2
        check_cond("MUL returned to IDLE2", ready = '1');

        -- 10. COMB (101): COMB1 -> COMB2 -> COMB3 -> COMB4 <-> COMB5 -> COMB6 -> DONE
        exec <= '1'; oper <= "101"; equal_k <= '0';
        do_step; -- START
        do_step; -- COMB1
        check_cond("COMB1 outputs (copy_c=1)", copy_c = '1');
        do_step; -- COMB2
        check_cond("COMB2 outputs (rst_counter=1)", rst_counter = '1');
        do_step; -- COMB3
        check_cond("COMB3 outputs (arith=1, sub=1, load_c=1)",
                   arith = '1' and sub = '1' and load_c = '1');
        do_step; -- COMB4 (equal_k=0)
        do_step; -- COMB5
        check_cond("COMB5 outputs (arith=1, load_c=1, inc_counter=1)",
                   arith = '1' and load_c = '1' and inc_counter = '1' and sub = '0');
        do_step; -- COMB4
        equal_k <= '1';
        do_step; -- COMB6
        check_cond("COMB6 outputs (logic_op=1, load_c=1, sel_copy_of_C=1)",
                   logic_op = '1' and load_c = '1' and sel_copy_of_C = '1');
        do_step; -- DONE
        exec <= '0'; do_step; -- IDLE2
        check_cond("COMB returned to IDLE2", ready = '1');

        report "=== SUMMARY tb_control: " &
               integer'image(pass_cnt) & " PASSED, " &
               integer'image(fail_cnt) & " FAILED ===" severity note;

        sim_done <= true;
        wait;
    end process;

end Behavioral;