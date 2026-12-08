
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Entity declaration (data part component interface)
entity data is
Port (
    clk : in  std_logic;
    rst : in  std_logic; -- System reset, active HIGH to clear registers when reset button is pressed
    step : in std_logic; -- Enables datapath updates on a calculator step

    arith : in  std_logic;

    -- NEW FEATURE: Selects subtraction instead of addition.
    -- When sub = '1', the existing adder performs C - A.
    sub : in std_logic;

    -- NEW FEATURE: Selects the NOR result in the accumulator.
    logic_op : in std_logic;

    clear_c : in  std_logic;
    load_c : in  std_logic;
    copy_c : in  std_logic;
    sel_copy_of_C : in  std_logic;
    rst_counter : in  std_logic;
    inc_counter : in  std_logic;
    equal : out std_logic;

    -- NEW FEATURE: Indicates when the counter reaches 5.
    -- Used by the control FSM to finish the five additions
    -- required by the composite operation.
    equal_k : out std_logic;

    A : in  std_logic_vector(3 downto 0);
    C : out std_logic_vector(7 downto 0)
);
end data;

architecture Behavioral of data is

-- Auxiliary signal that carries the selected operand
signal s_data : unsigned(7 downto 0);
signal s_C : unsigned(7 downto 0) := "00000000";
signal copy_of_C : unsigned(7 downto 0);
signal s_counter : unsigned(7 downto 0);

-- NEW FEATURE: Operand used by the shared adder.
-- For addition, operand = s_data.
-- For subtraction, operand = NOT s_data.
signal operand : unsigned(7 downto 0);

-- NEW FEATURE: 9-bit intermediate result.
-- Allows the shared adder to include the subtraction carry-in.
signal sum9 : unsigned(8 downto 0);

-- NEW FEATURE: Stores the 8-bit result of addition or subtraction.
signal s_sum : unsigned(7 downto 0);

-- NEW FEATURE: Stores the result of the NOR operation.
signal s_logic : unsigned(7 downto 0);

begin

-- Multiplexer: selects between A or copy_of_C depending on sel_copy_of_C
s_data <= copy_of_C when sel_copy_of_C = '1'
          else unsigned("0000" & A);

-- Update flag 'equal': high when s_counter equals A
equal <= '1' when s_counter = unsigned("0000" & A) else '0';

-- NEW FEATURE: Update flag 'equal_k'.
-- It becomes '1' when the counter reaches decimal 5.
-- The composite operation uses this to stop after five additions.
equal_k <= '1' when s_counter = "00000101" else '0';

-- Update output C with the value stored in s_C
C <= std_logic_vector(s_C);


-- NEW FEATURE: Select the adder operand.
-- Normal addition: operand = s_data.
-- Subtraction: operand = NOT s_data.
operand <= not s_data when sub = '1' else s_data;

-- NEW FEATURE: Shared adder for addition and subtraction.
--
-- Addition:
--   sub = 0
--   C + s_data
--
-- Subtraction using two's complement:
--   sub = 1
--   C + NOT(s_data) + 1
--
-- Appending '1' to s_C and appending sub to operand
-- allows the same adder to generate the required carry-in.
-- This avoids introducing a second adder.
sum9 <= (s_C & '1') + (operand & sub);

-- NEW FEATURE: Extract the upper 8 bits of the 9-bit result.
-- This produces the 8-bit arithmetic result.
s_sum <= sum9(8 downto 1);


-- NEW FEATURE: NOR logic operation.
-- Calculates NOT (s_data OR s_C).
-- s_data can represent A or the saved original C,
-- depending on sel_copy_of_C.
s_logic <= not (s_data or s_C);


------------------------------------------------------------
-- REGISTER PROCESSES
------------------------------------------------------------

-- Register s_counter
-- System reset clears the counter immediately.
-- rst_counter is used internally by the Control FSM
-- to initialise the counter for a new operation.
--
-- The counter uses the common internal clock.
-- It changes only when the Control FSM advances through a step pulse.

process(clk, rst)
begin
    if rst = '1' then
        s_counter <= "00000000";

    elsif rising_edge(clk) then
        if step = '1' then

            if rst_counter = '1' then
                s_counter <= "00000000";

            elsif inc_counter = '1' then
                s_counter <= s_counter + "00000001";
            end if;

        end if;
    end if;
end process;


-- Register copy_of_C
-- Stores the original value of C for multiplication
-- and the composite operation.
-- System reset clears the saved value.
--
-- The saved value is updated only when a step pulse is received.

process(clk, rst)
begin
    if rst = '1' then
        copy_of_C <= "00000000";

    elsif rising_edge(clk) then
        if step = '1' then

            if copy_c = '1' then
                copy_of_C <= s_C;
            end if;

        end if;
    end if;
end process;


-- Adder and Register s_C
-- Stores the calculator's current result.
-- The system reset (rst) clears C immediately,
-- independently of the clock.
--
-- The register now uses the common internal clock.
-- It updates only when a step pulse is received.
--
-- This ensures that the datapath and Control FSM
-- advance together rather than the datapath updating
-- continuously at the 50 MHz clock frequency.

process(clk, rst)
begin
    if rst = '1' then
        s_C <= "00000000";

    elsif rising_edge(clk) then
        if step = '1' then

            if load_c = '1' then
                if arith = '1' then

                    -- Use the shared arithmetic result.
                    -- Supports both addition and subtraction,
                    -- selected through the sub control input.
                    s_C <= s_sum;

                -- Store the NOR result in C.
                elsif logic_op = '1' then
                    s_C <= s_logic;

                else
                    -- Store the selected operand directly.
                    s_C <= s_data;
                end if;

            elsif clear_c = '1' then
                -- Clear C during operation initialisation.
                s_C <= "00000000";
            end if;

        end if;
    end if;
end process;

end Behavioral;
