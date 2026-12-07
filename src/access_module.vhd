
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity access_module is
    Port (
        clk      : in  STD_LOGIC;
        rst      : in  STD_LOGIC;
        code_in  : in  STD_LOGIC;
        bit_ready: in  STD_LOGIC;
        code_ok  : out STD_LOGIC
    );
end access_module;

architecture Behavioral of access_module is

    -- Current-state outputs (Q)
    signal Q2, Q1, Q0 : STD_LOGIC := '0';

    -- Next-state inputs (D)
    signal D2, D1, D0 : STD_LOGIC;

begin

    -----------------------------------------
    -- 1. D FLIP-FLOPS
    -----------------------------------------

    -- All Access FSM registers now use the common internal clock.
    -- The FSM changes state only when a debounced BIT_READY pulse
    -- is received from the main module.
    --
    -- This prevents BIT_READY from acting as a separate clock source.

    process(clk, rst)
    begin
        if rst = '1' then
            Q2 <= '0';
            Q1 <= '0';
            Q0 <= '0';

        elsif rising_edge(clk) then

            if bit_ready = '1' then
                Q2 <= D2;
                Q1 <= D1;
                Q0 <= D0;
            end if;

        end if;
    end process;


    -----------------------------------------
    -- 2. NEXT-STATE EQUATIONS
    -----------------------------------------

    -- Existing password-recognition equations are unchanged.

    D2 <= Q2 or (Q1 and Q0 and not code_in);

    D1 <= (Q2 and Q0)
          or (Q1 and not Q0)
          or (Q0 and not Q1 and not code_in);

    D0 <= code_in or (Q2 and Q1 and Q0);


    -----------------------------------------
    -- 3. MOORE OUTPUT EQUATION
    -----------------------------------------

    code_ok <= Q2 and Q1 and Q0;


end Behavioral;
