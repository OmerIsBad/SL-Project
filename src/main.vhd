
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Entity declaration: top-level module
entity main is
Generic (
        DEBOUNCE_LIMIT : integer := 500000
);
Port (
    clk : in std_logic;                 -- Physical manual clock button (BTN2)

    -- Separate clock input for the 7-segment display.
    -- Also used as the common 50 MHz internal system clock.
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

    -- Top-level signals to connect control part to data part and display.

    -- s_sub and s_logic_op connect the subtraction and NOR
    -- controls from the control module to the data module.
    -- s_equal_k sends the counter = 5 comparison back to the controller.

    signal s_code_ok, s_arith, s_clear_c, s_load_c, s_copy_c,
           s_sel_copy_of_C, s_rst_counter, s_inc_counter,
           s_equal, s_ready : std_logic;

    signal s_sub : std_logic;
    signal s_logic_op : std_logic;
    signal s_equal_k : std_logic;

    signal s_C : std_logic_vector(7 downto 0);
    signal s_ready_disp : std_logic_vector(3 downto 0);


    ----------------------------------------------------------------
    -- BUTTON SYNCHRONISATION AND DEBOUNCING
    ----------------------------------------------------------------

    -- CLK_2 is the common 50 MHz clock used to sample external inputs.
    -- Each physical button passes through two synchronising registers.
    -- A stability counter then prevents mechanical contact bounce
    -- from generating multiple events from one physical press.

    -- At 50 MHz:
    -- 1 clock cycle = 20 ns
    -- 500,000 cycles = 10 ms


    -- BIT_READY synchronisation and debounce signals.

    signal bit_sync_1 : std_logic := '0';
    signal bit_sync_2 : std_logic := '0';
    signal bit_stable : std_logic := '0';

    signal bit_count : integer range 0 to DEBOUNCE_LIMIT-1 := 0;

    signal s_bit_pulse : std_logic := '0';


    -- Physical CLK button synchronisation and debounce signals.

    signal clk_sync_1 : std_logic := '0';
    signal clk_sync_2 : std_logic := '0';
    signal clk_stable : std_logic := '0';

    signal clk_count : integer range 0 to DEBOUNCE_LIMIT-1 := 0;

    signal s_step : std_logic := '0';


    -- EXEC synchronisation and debounce signals.

    signal exec_sync_1 : std_logic := '0';
    signal exec_sync_2 : std_logic := '0';
    signal exec_stable : std_logic := '0';

    signal exec_count : integer range 0 to DEBOUNCE_LIMIT-1 := 0;

    -- Synchronised and debounced EXEC level.
    signal s_exec : std_logic := '0';


    ----------------------------------------------------------------
    -- COMPONENT DECLARATIONS
    ----------------------------------------------------------------

    COMPONENT access_module
    PORT(
        clk : IN std_logic;
        rst : IN std_logic;
        code_in : IN std_logic;
        bit_ready : IN std_logic;
        code_ok : OUT std_logic
    );
    END COMPONENT;


    COMPONENT control
    PORT(
        clk : IN std_logic;
        rst : IN std_logic;
        code_ok : IN std_logic;
        exec : IN std_logic;
        step : IN std_logic;
        oper : IN std_logic_vector(2 downto 0);

        arith : OUT std_logic;
        sub : OUT std_logic;
        logic_op : OUT std_logic;

        clear_c : OUT std_logic;
        load_c : OUT std_logic;
        copy_c : OUT std_logic;
        sel_copy_of_C : OUT std_logic;

        rst_counter : OUT std_logic;
        inc_counter : OUT std_logic;

        equal : IN std_logic;
        equal_k : IN std_logic;

        ready : OUT std_logic
    );
    END COMPONENT;


    COMPONENT data
    PORT(
        clk : IN std_logic;
        rst : IN std_logic;
        step : IN std_logic;

        arith : IN std_logic;
        sub : IN std_logic;
        logic_op : IN std_logic;

        clear_c : IN std_logic;
        load_c : IN std_logic;
        copy_c : IN std_logic;
        sel_copy_of_C : IN std_logic;

        rst_counter : IN std_logic;
        inc_counter : IN std_logic;

        equal : OUT std_logic;
        equal_k : OUT std_logic;

        A : IN std_logic_vector(3 downto 0);
        C : OUT std_logic_vector(7 downto 0)
    );
    END COMPONENT;


    -- Instantiation of disp_basys2SL (7-segment display).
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


    ----------------------------------------------------------------
    -- 1. BIT_READY SYNCHRONISATION AND DEBOUNCING
    ----------------------------------------------------------------

    -- BIT_READY is sampled using the common 50 MHz clock.
    -- The two synchronising registers reduce metastability risk.
    -- The stability counter accepts a button transition only after
    -- the input has remained unchanged for approximately 10 ms.
    --
    -- A one-cycle pulse is generated only when a stable press
    -- is detected. Releasing the button does not generate a pulse.

    process(clk_2, rst)
    begin
        if rst = '1' then
            bit_sync_1 <= '0';
            bit_sync_2 <= '0';
            bit_stable <= '0';
            bit_count <= 0;
            s_bit_pulse <= '0';

        elsif rising_edge(clk_2) then

            bit_sync_1 <= bit_ready;
            bit_sync_2 <= bit_sync_1;

            -- Default pulse value is zero.
            s_bit_pulse <= '0';

            if bit_sync_2 = bit_stable then

                -- Input matches the accepted stable state.
                bit_count <= 0;

            elsif bit_count = DEBOUNCE_LIMIT-1 then

                -- Input has remained different for 10 ms.
                -- Accept the new stable state.
                bit_stable <= bit_sync_2;
                bit_count <= 0;

                -- Generate one pulse for a confirmed press.
                if bit_sync_2 = '1' then
                    s_bit_pulse <= '1';
                end if;

            else
                bit_count <= bit_count + 1;
            end if;

        end if;
    end process;


    ----------------------------------------------------------------
    -- 2. PHYSICAL CLK BUTTON SYNCHRONISATION AND DEBOUNCING
    ----------------------------------------------------------------

    -- The physical CLK button no longer acts as a clock source
    -- for the Control FSM or datapath.
    --
    -- It is sampled using CLK_2 and converted into a one-cycle
    -- step pulse after a stable press has been detected.
    --
    -- This allows the Control FSM and datapath to share one clock.

    process(clk_2, rst)
    begin
        if rst = '1' then
            clk_sync_1 <= '0';
            clk_sync_2 <= '0';
            clk_stable <= '0';
            clk_count <= 0;
            s_step <= '0';

        elsif rising_edge(clk_2) then

            clk_sync_1 <= clk;
            clk_sync_2 <= clk_sync_1;

            -- Default pulse value is zero.
            s_step <= '0';

            if clk_sync_2 = clk_stable then

                -- Input matches the accepted stable state.
                clk_count <= 0;

            elsif clk_count = DEBOUNCE_LIMIT-1 then

                -- Input has remained different for 10 ms.
                clk_stable <= clk_sync_2;
                clk_count <= 0;

                -- Generate one calculator step on a confirmed press.
                if clk_sync_2 = '1' then
                    s_step <= '1';
                end if;

            else
                clk_count <= clk_count + 1;
            end if;

        end if;
    end process;


    ----------------------------------------------------------------
    -- 3. EXEC SYNCHRONISATION AND DEBOUNCING
    ----------------------------------------------------------------

    -- EXEC is sampled using the common internal clock.
    -- Unlike BIT_READY and CLK, EXEC is maintained as a stable
    -- level signal because the Control FSM checks both its
    -- pressed and released states.
    --
    -- The stable EXEC level is passed to the Control FSM.

    process(clk_2, rst)
    begin
        if rst = '1' then
            exec_sync_1 <= '0';
            exec_sync_2 <= '0';
            exec_stable <= '0';
            exec_count <= 0;
            s_exec <= '0';

        elsif rising_edge(clk_2) then

            exec_sync_1 <= exec;
            exec_sync_2 <= exec_sync_1;

            if exec_sync_2 = exec_stable then

                -- Input matches the accepted stable state.
                exec_count <= 0;

            elsif exec_count = DEBOUNCE_LIMIT-1 then

                -- Input has remained different for 10 ms.
                -- Accept the new stable EXEC level.
                exec_stable <= exec_sync_2;
                s_exec <= exec_sync_2;
                exec_count <= 0;

            else
                exec_count <= exec_count + 1;
            end if;

        end if;
    end process;


    ----------------------------------------------------------------
    -- 4. ACCESS MODULE INSTANTIATION
    ----------------------------------------------------------------

    -- Access FSM uses the common internal clock.
    -- BIT_READY is now a clock enable represented by s_bit_pulse.
    -- CODE_IN is sampled when a confirmed BIT_READY press is received.

    Inst_access_module: access_module PORT MAP(
        clk => clk_2,
        rst => rst,
        code_in => code_in,
        bit_ready => s_bit_pulse,
        code_ok => s_code_ok
    );


    ----------------------------------------------------------------
    -- 5. CONTROL MODULE INSTANTIATION
    ----------------------------------------------------------------

    -- Control FSM uses CLK_2 as its clock.
    -- Physical CLK presses are represented by s_step pulses.
    -- Successful authentication automatically activates READY.
    -- No manual CLK press is needed after the correct code is entered.

    Inst_control: control PORT MAP(
        clk => clk_2,
        rst => rst,
        code_ok => s_code_ok,
        exec => s_exec,
        step => s_step,
        oper => oper,

        arith => s_arith,

        -- Connects subtraction and NOR control signals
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

        -- Sends the counter = 5 feedback signal to the controller.
        -- The controller uses this to determine when five additions
        -- have been completed in the composite operation.
        equal_k => s_equal_k,

        ready => s_ready
    );


    ----------------------------------------------------------------
    -- 6. DATA MODULE INSTANTIATION
    ----------------------------------------------------------------

    -- Datapath uses the same internal clock as the Control FSM.
    -- Its sequential registers update only when s_step is asserted.
    -- This keeps the controller and datapath coordinated.

    Inst_data: data PORT MAP(
        clk => clk_2,
        rst => rst,
        step => s_step,
        arith => s_arith,

        -- Receives subtraction and NOR controls from the controller.
        sub => s_sub,
        logic_op => s_logic_op,

        clear_c => s_clear_c,
        load_c => s_load_c,
        copy_c => s_copy_c,
        sel_copy_of_C => s_sel_copy_of_C,
        rst_counter => s_rst_counter,
        inc_counter => s_inc_counter,

        equal => s_equal,

        -- Sends the counter = 5 comparison back to the controller.
        equal_k => s_equal_k,

        A => A,
        C => s_C
    );


    ----------------------------------------------------------------
    -- 7. OUTPUT AND DISPLAY CONNECTIONS
    ----------------------------------------------------------------

    -- Connect internal result register to top-level output.
    C <= s_C;


    -- Prepare ready signal for display.
    -- Existing display encoding is intentionally unchanged.
    s_ready_disp <= s_ready & '0' & s_ready & '0';


    -- Connects the 7-segment display to the top-level signals.
    Inst_disp_basys2SL: disp_basys2SL PORT MAP(

        -- Uses the 50 MHz oscillator for display refresh.
        -- CLK_2 is also the common internal system clock.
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
