library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_data is
end tb_data;

architecture sim of tb_data is
  component data
    port ( clk, arith, sub, logic_op, clear_c, load_c, copy_c,
           sel_copy_of_C, rst_counter, inc_counter : in std_logic;
           equal, equal_k : out std_logic;
           A : in std_logic_vector(3 downto 0);
           C : out std_logic_vector(7 downto 0) );
  end component;

  signal clk : std_logic := '0';
  signal arith, sub, logic_op, clear_c, load_c, copy_c : std_logic := '0';
  signal sel_copy_of_C, rst_counter, inc_counter : std_logic := '0';
  signal equal, equal_k : std_logic;
  signal A : std_logic_vector(3 downto 0) := "0000";
  signal C : std_logic_vector(7 downto 0);
begin
  uut: data port map (clk => clk, arith => arith, sub => sub, logic_op => logic_op,
         clear_c => clear_c, load_c => load_c, copy_c => copy_c,
         sel_copy_of_C => sel_copy_of_C, rst_counter => rst_counter,
         inc_counter => inc_counter, equal => equal, equal_k => equal_k,
         A => A, C => C);

  clk <= not clk after 5 ns;

  process
    procedure step is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    -- 1. Load 5
    A <= "0101"; arith <= '0'; load_c <= '1'; step; load_c <= '0';
    assert C = x"05" report "Load failed" severity error;

    -- 2. Add 3 -> 08
    A <= "0011"; arith <= '1'; sub <= '0'; load_c <= '1'; step; load_c <= '0';
    assert C = x"08" report "Add failed" severity error;

    -- 3. Subtract 3 -> 05
    sub <= '1'; load_c <= '1'; step; load_c <= '0';
    assert C = x"05" report "Subtract failed" severity error;

    -- 4. Load 2, subtract 5 -> FD (wraps)
    arith <= '0'; sub <= '0'; A <= "0010"; load_c <= '1'; step;
    arith <= '1'; sub <= '1'; A <= "0101"; step; load_c <= '0';
    assert C = x"FD" report "Subtract wrap failed" severity error;

    -- 5. Load 5, then A NOR C with A = 3 -> F8
    arith <= '0'; sub <= '0'; A <= "0101"; load_c <= '1'; step;
    A <= "0011"; logic_op <= '1'; step; load_c <= '0'; logic_op <= '0';
    assert C = x"F8" report "NOR failed" severity error;

    -- 6. Copy C (F8) to copy_of_C, load 2, then copy_of_C NOR C -> 05
    copy_c <= '1'; step; copy_c <= '0';
    A <= "0010"; load_c <= '1'; step; load_c <= '0';
    sel_copy_of_C <= '1'; logic_op <= '1'; load_c <= '1'; step;
    load_c <= '0'; logic_op <= '0'; sel_copy_of_C <= '0';
    assert C = x"05" report "NOR with copy_of_C failed" severity error;

    -- 7. Counter: equal_k must rise only when the counter reaches 5
    rst_counter <= '1'; step; rst_counter <= '0';
    inc_counter <= '1';
    for i in 1 to 4 loop step; end loop;
    assert equal_k = '0' report "equal_k too early" severity error;
    step;
    assert equal_k = '1' report "equal_k failed" severity error;
    inc_counter <= '0';
    A <= "0101"; wait for 1 ns;
    assert equal = '1' report "equal (counter = A) failed" severity error;

    report "Testbench finished" severity note;
    wait;
  end process;
end sim;