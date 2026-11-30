library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Entity declaration: top-level module
entity main is
  
Port (
	clk : in std_logic;											-- Clock signal
	rst : in std_logic;											-- Reset signal
	code_in : in std_logic;											
	bit_ready : in std_logic;											
	exec : in std_logic;										-- Execution signal
	oper : in std_logic_vector(2 downto 0);	-- Operation code
	A : in std_logic_vector(3 downto 0);		-- Value of A
	C : out std_logic_vector(7 downto 0);		-- Value of C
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
	signal s_bit_ready, s_code_ok, s_arith, s_clear_c, s_load_c, s_copy_c, s_sel_copy_of_C, s_rst_counter, s_inc_counter, s_equal, s_ready : std_logic;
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
		clk : IN std_logic;											-- Clock signal
		rst : IN std_logic;											-- Asynchronous reset
		code_ok : IN std_logic;
		exec : IN std_logic;										-- Execution control signal
		oper : IN std_logic_vector(2 downto 0); -- Operation code
		arith : out std_logic;									-- Select for arithmetic operation
		clear_c : out  std_logic;								-- Clear register s_C
		load_c : out std_logic;									-- Load into register s_C
		copy_c : out std_logic;									-- Copy C value to register copy_of_C
		sel_copy_of_C : out std_logic;					-- Select value from copy_of_C
		rst_counter : out std_logic;						-- Reset counter
		inc_counter : out std_logic;						-- Increment counter
		equal : in std_logic;										-- Counter equal flag
		ready : out std_logic										-- Ready flag
		);
	END COMPONENT;

	COMPONENT data
	PORT(
		clk : IN std_logic;											-- Clock signal
		arith : in  std_logic;									-- Select for arithmetic operation
		clear_c : in  std_logic;								-- Clear register s_C
		load_c : in  std_logic;									-- Load into register s_C
		copy_c : in  std_logic;									-- Copy C value to register copy_of_C
		sel_copy_of_C : in  std_logic;					-- Select value from copy_of_C
		rst_counter : in  std_logic;						-- Reset counter
		inc_counter : in  std_logic;						-- Increment counter
		equal  : OUT std_logic;									-- Counter equal flag
		A : IN std_logic_vector(3 downto 0);    -- Value of A
		C : OUT std_logic_vector(7 downto 0)		-- Value of C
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

	s_bit_ready <= bit_ready when rising_edge(clk);

	Inst_access_module: access_module PORT MAP(
		rst => rst,
		code_in => code_in,
		bit_ready => s_bit_ready,
		code_ok => s_code_ok
	);

	-- Connects the control part to the top-level signals
	Inst_control: control PORT MAP(
		clk => clk,
		rst => rst,
		code_ok => s_code_ok,
		arith => s_arith,
		clear_c => s_clear_c,
		load_c => s_load_c,
		copy_c => s_copy_c,
		sel_copy_of_C => s_sel_copy_of_C,
		rst_counter => s_rst_counter,
		inc_counter => s_inc_counter,
		equal => s_equal,
		exec => exec,
		oper => oper,
		ready => s_ready
	);

	-- Connects the data part to the top-level signals
	Inst_data: data PORT MAP(
		clk => clk,
		arith => s_arith,
		clear_c => s_clear_c,
		load_c => s_load_c,
		copy_c => s_copy_c,
		sel_copy_of_C => s_sel_copy_of_C,
		rst_counter => s_rst_counter,
		inc_counter => s_inc_counter,
		equal => s_equal,
		A => A,
		C => s_C
	);
	
	-- Connect internal result register to top-level output
	C <= s_C;
	-- Prepare ready signal for display
	s_ready_disp <= s_ready & '0' & s_ready & '0';
	
	-- Connects the 7-segment display to the top-level signals
	Inst_disp_basys2SL: disp_basys2SL PORT MAP(
		clk => clk,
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

