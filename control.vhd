
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity control is
Port (
    clk : in std_logic;
    rst : in std_logic;
    code_ok : in std_logic;
    exec : in std_logic;
    oper : in std_logic_vector(2 downto 0);

    arith : out std_logic;
    sub : out std_logic;
    logic_op : out std_logic;

    clear_c : out std_logic;
    load_c : out std_logic;
    copy_c : out std_logic;
    sel_copy_of_C : out std_logic;

    rst_counter : out std_logic;
    inc_counter : out std_logic;

    equal : in std_logic;
    equal_k : in std_logic;

    ready : out std_logic
);
end control;

architecture Behavioral of control is

type state_type is (
    IDLE1, IDLE2, START, LOAD,
    ADD, SUBTRACT, NOR_OP,
    MUL1, MUL2, MUL3, MUL4,
    COMB1, COMB2, COMB3, COMB4, COMB5, COMB6,
    DONE
);

signal state, next_state : state_type;

begin

-- State register
process(clk, rst)
begin
    if rst = '1' then
        state <= IDLE1;

    elsif rising_edge(clk) then
        state <= next_state;
    end if;
end process;


-- Next-state logic and control outputs
process(state, code_ok, exec, oper, equal, equal_k)
begin

    -- Default control signals
    arith <= '0';
    sub <= '0';
    logic_op <= '0';

    clear_c <= '0';
    load_c <= '0';
    copy_c <= '0';
    sel_copy_of_C <= '0';

    rst_counter <= '0';
    inc_counter <= '0';

    ready <= '0';

    next_state <= state;

    case state is

        -- Wait for access code
        when IDLE1 =>
            if code_ok = '1' then
                next_state <= IDLE2;
            end if;


        -- Wait for EXEC
        when IDLE2 =>
            ready <= '1';

            if exec = '1' then
                next_state <= START;
            end if;


        -- Decode operation
        when START =>
            case oper is
                when "000" => next_state <= LOAD;
                when "001" => next_state <= ADD;
                when "010" => next_state <= SUBTRACT;
                when "011" => next_state <= MUL1;
                when "100" => next_state <= NOR_OP;
                when "101" => next_state <= COMB1;
                when others => next_state <= DONE;
            end case;


        -- Load A into C
        when LOAD =>
            load_c <= '1';
            next_state <= DONE;


        -- C = C + A
        when ADD =>
            arith <= '1';
            load_c <= '1';
            next_state <= DONE;


        -- C = C - A
        when SUBTRACT =>
            arith <= '1';
            sub <= '1';
            load_c <= '1';
            next_state <= DONE;


        -- C = A NOR C
        when NOR_OP =>
            logic_op <= '1';
            load_c <= '1';
            next_state <= DONE;


        -- Multiplication initialisation
        when MUL1 =>
            rst_counter <= '1';
            clear_c <= '1';
            copy_c <= '1';
            next_state <= MUL2;


        -- Check multiplication counter
        when MUL2 =>
            if equal = '1' then
                next_state <= DONE;
            else
                next_state <= MUL3;
            end if;


        -- Increment counter
        when MUL3 =>
            inc_counter <= '1';
            next_state <= MUL4;


        -- Add A to accumulator
        when MUL4 =>
            -- inc_counter <= '1'; --Shouldn't inc twice in mul3 and mul4
            sel_copy_of_C <= '1';
            arith <= '1';
            load_c <= '1';

            if equal = '1' then
                next_state <= DONE;
            else
                next_state <= MUL3;
            end if;


        -- Composite operation:
        -- Preserve original C
        when COMB1 =>
            copy_c <= '1';
            next_state <= COMB2;


        -- Reset counter
        when COMB2 =>
            rst_counter <= '1';
            next_state <= COMB3;


        -- Calculate C - A
        when COMB3 =>
            arith <= '1';
            sub <= '1';
            load_c <= '1';
            next_state <= COMB4;


        -- Check whether five additions are complete
        when COMB4 =>
            if equal_k = '1' then
                next_state <= COMB6;
            else
                next_state <= COMB5;
            end if;


        -- Add A and increment counter
        when COMB5 =>
            arith <= '1';
            load_c <= '1';
            inc_counter <= '1';
            next_state <= COMB4;


        -- Final NOR using original C
        when COMB6 =>
            logic_op <= '1';
            load_c <= '1';
            sel_copy_of_C <= '1';
            next_state <= DONE;


        -- Wait for EXEC release
        when DONE =>
            if exec = '0' then
                next_state <= IDLE2;
            end if;


        when others =>
            next_state <= DONE;

    end case;

end process;

end Behavioral;
