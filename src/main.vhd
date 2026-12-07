
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Entity declaration: top-level module
entity main is
Port (
    clk : in std_logic;                 -- Clock signal (manual clock from BTN2)

    -- NEW: Separate clock input for the 7-segment display.
    -- Connected to the 50 MHz oscillator (MCLK) on the BASYS2 board.
    clk_2 : in std_logic;

    rst : in std_logic;                 -- Reset signal
    code_in : in std_logic;
    bit_ready : in std_logic;
    exec : in std_logic;                -- Execution signal
    oper : in std_logic_vector(2 downto 0); -- Operation code
    A : in std_logic_vector(3 downto 0); -- Value of A
    C : out std_logic_vector(7 downto 0); -- Value of C

    -- 7-segment display segments
    ca : out std_logic;
    cb : out std_logic;
    cc : out std_logic;
    cd : out std_logic;
    ce : out std_logic;
    cf : out std_logic;
    cg : out std_logic;
    cp : out std_logic;

    -- 7-segment display enable signals
    an3 : out std_logic;
    an2 : out std_logic;
    an1 : out std_logic;
    an0 : out std_logic
);
end main;


architecture Behavioral of main is

    -- Top-level signals to connect control part to data part and display

    -- NEW: s_sub and s_logic_op connect the new subtraction and NOR
    -- controls from the control module to the data module.
    -- s_equal_k sends the counter = 5 comparison back to the controller.
    signal s_code_ok, s_arith, s_clear_c, s_load_c, s_copy_c,
           s_sel_copy_of_C, s_rst_counter, s_inc_counter,
           s_equal, s_ready : std_logic;

    signal s_sub : std_logic;       -- NEW: Enables subtraction in the data module
    signal s_logic_op : std_logic;  -- NEW: Enables NOR in the data module
    signal s_equal_k : std_logic;   -- NEW: Indicates when the counter reaches 5

    signal s_C : std_logic_vector(7 downto 0);
    signal s_ready_disp : std_logic_vector(3 downto 0);


    COMPONENT access_module
    PORT(
        rst : IN std_logic;
        code_in : IN std_logic;
        bit_ready : IN std_logic;
        code_ok : OUT std_logic
    );
    END COMPONENT;


    COMPONENT control
    PORT(
        clk : IN std_logic;                         -- Clock signal
        rst : IN std_logic;                         -- Asynchronous reset
        code_ok : IN std_logic;
        exec : IN std_logic;                        -- Execution control signal
        oper : IN std_logic_vector(2 downto 0);     -- Operation code

        arith : OUT std_logic;                      -- Select for arithmetic operation

        -- NEW: Controls the subtraction operation in the data module.
        sub : OUT std_logic;

        -- NEW: Controls the NOR operation in the data module.
        logic_op : OUT std_logic;

        clear_c : OUT std_logic;                    -- Clear register s_C
        load_c : OUT std_logic;                     -- Load into register s_C
        copy_c : OUT std_logic;                     -- Copy C value to register copy_of_C
        sel_copy_of_C : OUT std_logic;              -- Select value from copy_of_C
        rst_counter : OUT std_logic;                -- Reset counter
        inc_counter : OUT std_logic;                -- Increment counter
        equal : IN std_logic;                       -- Counter equal flag

        -- NEW: Receives the signal indicating that the counter equals 5.
        equal_k : IN std_logic;

        ready : OUT std_logic                       -- Ready flag
    );
    END COMPONENT;


    COMPONENT data
    PORT(
        clk : IN std_logic;                         -- Clock signal
        rst : IN std_logic;
        arith : IN std_logic;                       -- Select for arithmetic operation
        
      
        -- NEW: Selects subtraction instead of addition.
        sub : IN std_logic;

        -- NEW: Selects the NOR operation.
        logic_op : IN std_logic;

        clear_c : IN std_logic;                     -- Clear register s_C
        load_c : IN std_logic;                      -- Load into register s_C
        copy_c : IN std_logic;                      -- Copy C value to register copy_of_C
        sel_copy_of_C : IN std_logic;               -- Select value from copy_of_C
        rst_counter : IN std_logic;                 -- Reset counter
        inc_counter : IN std_logic;                 -- Increment counter
        equal : OUT std_logic;                      -- Counter equal flag

        -- NEW: Sends the counter = 5 comparison to the control module.
        equal_k : OUT std_logic;

        A : IN std_logic_vector(3 downto 0);         -- Value of A
        C : OUT std_logic_vector(7 downto 0)         -- Value of C
    );
    END COMPONENT;


    -- Instantiation of disp_basys2SL (7-segment display)
    COMPONENT disp_basys2SL
    PORT(
        clk : IN std_logic;
        dig3 : IN std_logic_vector(3 downto 0);
        dig2 : IN std_logic_vector(3 downto 0);
        dig1 : IN std_logic_vector(3 downto 0);
        dig0 : IN std_logic_vector(3 downto 0);
        segA : OUT std_logic;
        segB : OUT std_logic;
        segC : OUT std_logic;
        segD : OUT std_logic;
        segE : OUT std_logic;
        segF : OUT std_logic;
        segG : OUT std_logic;
        segP : OUT std_logic;
        an3 : OUT std_logic;
        an2 : OUT std_logic;
        an1 : OUT std_logic;
        an0 : OUT std_logic
    );
    END COMPONENT;


begin

    -- The original s_bit_ready clock-synchronisation statement has been
    -- removed. The access module uses bit_ready directly as its clock.
    -- This avoids creating a derived clock from the manual clock signal.


    -- Access module instantiation
    Inst_access_module: access_module PORT MAP(
        rst => rst,
        code_in => code_in,

        -- Connects the physical BIT_READY input directly to the
        -- access module, which samples CODE_IN on its rising edge.
        bit_ready => bit_ready,

        code_ok => s_code_ok
    );


    -- Connects the control part to the top-level signals
    Inst_control: control PORT MAP(
        clk => clk,
        rst => rst,
        code_ok => s_code_ok,
        exec => exec,
        oper => oper,

        arith => s_arith,

        -- NEW: Connects subtraction and NOR control signals
        -- from the controller to the datapath.
        sub => s_sub,
        logic_op => s_logic_op,

        clear_c => s_clear_c,
        load_c => s_load_c,
        copy_c => s_copy_c,
        sel_copy_of_C => s_sel_copy_of_C,
        rst_counter => s_rst_counter,
        inc_counter => s_inc_counter,

        equal => s_equal,

        -- NEW: Sends the counter = 5 feedback signal to the controller.
        -- The controller uses this to determine when five additions
        -- have been completed in the composite operation.
        equal_k => s_equal_k,

        ready => s_ready
    );


    -- Connects the data part to the top-level signals
    Inst_data: data PORT MAP(
        clk => clk,
        rst => rst, -- Added Reset control
        arith => s_arith,
        

        -- NEW: Receives subtraction and NOR controls from the controller.
        sub => s_sub,
        logic_op => s_logic_op,

        clear_c => s_clear_c,
        load_c => s_load_c,
        copy_c => s_copy_c,
        sel_copy_of_C => s_sel_copy_of_C,
        rst_counter => s_rst_counter,
        inc_counter => s_inc_counter,

        equal => s_equal,

        -- NEW: Sends the counter = 5 comparison back to the controller.
        equal_k => s_equal_k,

        A => A,
        C => s_C
    );


    -- Connect internal result register to top-level output
    C <= s_C;


    -- Prepare ready signal for display
    s_ready_disp <= s_ready & '0' & s_ready & '0';


    -- Connects the 7-segment display to the top-level signals
    Inst_disp_basys2SL: disp_basys2SL PORT MAP(

        -- NEW: Uses the 50 MHz oscillator for display refresh.
        -- The manual clock remains dedicated to the control and data modules.
        clk => clk_2,

        dig3 => s_C(7 downto 4),
        dig2 => s_C(3 downto 0),
        dig1 => s_ready_disp,
        dig0 => A,

        segA => ca,
        segB => cb,
        segC => cc,
        segD => cd,
        segE => ce,
        segF => cf,
        segG => cg,
        segP => cp,
        an3 => an3,
        an2 => an2,
        an1 => an1,
        an0 => an0
    );

end Behavioral;
