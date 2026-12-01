library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Entity declaration: top-level module
entity main is

Port (
    clk : in std_logic;       -- Manual clock from BTN2
    clk_2 : in std_logic;     -- NEW: 50 MHz oscillator from MCLK
    rst : in std_logic;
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

    -- Internal signals connecting the access, control,
    -- data and display modules
    -- signal s_bit_ready, s_code_ok, s_arith,
    --        s_clear_c, s_load_c, s_copy_c,
    --        s_sel_copy_of_C, s_rst_counter,
    --        s_inc_counter, s_equal, s_ready : std_logic;
    signal s_code_ok, s_arith,
           s_clear_c, s_load_c, s_copy_c,
           s_sel_copy_of_C, s_rst_counter,
           s_inc_counter, s_equal, s_ready : std_logic;

    signal s_C : std_logic_vector(7 downto 0);
    signal s_ready_disp : std_logic_vector(3 downto 0);

    -- NEW: Signals for subtraction, NOR and counter comparison
    signal s_sub : std_logic;
    -- Tells the data module to perform subtraction when asserted

    signal s_logic_op : std_logic;
    -- Tells the data module to perform the NOR operation

    signal s_equal_k : std_logic;
    -- Indicates when the counter reaches 5


    -- Access module component declaration
    COMPONENT access_module
    PORT(
        rst : IN std_logic;
        code_in : IN std_logic;
        bit_ready : IN std_logic;
        code_ok : OUT std_logic
    );
    END COMPONENT;


    -- Control module component declaration
    COMPONENT control
    PORT(
        clk : IN std_logic;
        rst : IN std_logic;
        code_ok : IN std_logic;
        exec : IN std_logic;
        oper : IN std_logic_vector(2 downto 0);

        arith : OUT std_logic;

        -- NEW: Subtraction and NOR control outputs
        sub : OUT std_logic;
        -- Enables subtraction in the data module

        logic_op : OUT std_logic;
        -- Enables the NOR operation in the data module

        clear_c : OUT std_logic;
        load_c : OUT std_logic;
        copy_c : OUT std_logic;
        sel_copy_of_C : OUT std_logic;
        rst_counter : OUT std_logic;
        inc_counter : OUT std_logic;

        equal : IN std_logic;

        -- NEW: Receives the signal indicating counter = 5
        equal_k : IN std_logic;

        ready : OUT std_logic
    );
    END COMPONENT;


    -- Data module component declaration
    COMPONENT data
    PORT(
        clk : IN std_logic;
        arith : IN std_logic;

        -- NEW: Receives subtraction and NOR controls
        sub : IN std_logic;
        -- Selects subtraction instead of addition

        logic_op : IN std_logic;
        -- Selects the NOR operation

        clear_c : IN std_logic;
        load_c : IN std_logic;
        copy_c : IN std_logic;
        sel_copy_of_C : IN std_logic;
        rst_counter : IN std_logic;
        inc_counter : IN std_logic;

        equal : OUT std_logic;

        -- NEW: Sends counter = 5 comparison to control
        equal_k : OUT std_logic;

        A : IN std_logic_vector(3 downto 0);
        C : OUT std_logic_vector(7 downto 0)
    );
    END COMPONENT;


    -- 7-segment display component declaration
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

    -- Generates the bit_ready signal synchronised to clk
    -- s_bit_ready <= bit_ready when rising_edge(clk);


    -- Access module instantiation
    Inst_access_module: access_module PORT MAP(
        rst => rst,
        code_in => code_in,
        bit_ready => bit_ready,
        code_ok => s_code_ok
    );


    -- Control module instantiation
    -- Connects the controller to the access module and data module
    Inst_control: control PORT MAP(
        clk => clk,
        rst => rst,
        code_ok => s_code_ok,
        exec => exec,
        oper => oper,

        arith => s_arith,

        -- NEW: Connect subtraction and NOR control signals
        sub => s_sub,
        logic_op => s_logic_op,

        clear_c => s_clear_c,
        load_c => s_load_c,
        copy_c => s_copy_c,
        sel_copy_of_C => s_sel_copy_of_C,
        rst_counter => s_rst_counter,
        inc_counter => s_inc_counter,

        equal => s_equal,

        -- NEW: Connect counter = 5 feedback signal
        equal_k => s_equal_k,

        ready => s_ready
    );


    -- Data module instantiation
    -- Performs arithmetic and logical operations
    Inst_data: data PORT MAP(
        clk => clk,
        arith => s_arith,

        -- NEW: Receive subtraction and NOR control signals
        sub => s_sub,
        logic_op => s_logic_op,

        clear_c => s_clear_c,
        load_c => s_load_c,
        copy_c => s_copy_c,
        sel_copy_of_C => s_sel_copy_of_C,
        rst_counter => s_rst_counter,
        inc_counter => s_inc_counter,

        equal => s_equal,

        -- NEW: Send counter = 5 feedback to the controller
        equal_k => s_equal_k,

        A => A,
        C => s_C
    );


    -- Connect internal result register to top-level output
    C <= s_C;


    -- Prepare ready signal for display
    s_ready_disp <= s_ready & '0' & s_ready & '0';


    -- 7-segment display instantiation
    Inst_disp_basys2SL: disp_basys2SL PORT MAP(
        clk => clk_2,  -- NEW: 50 MHz clock for display refresh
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