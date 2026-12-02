library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity engine_control is
  generic (
    MAX_VALUE : integer := 70;
    MIN_VALUE : integer := 5;
    STEP_SIZE : integer := 50
  );
  port (
  clk               : in std_logic;   
  -- rst               : in std_logic;
  signal_A          : in std_logic;    
  signal_B          : in std_logic;    
  signal_Z          : in std_logic;
  init_button       : in std_logic;
  start_button      : in std_logic;
  stop_button       : in std_logic;
  end_button        : in std_logic;

  led_A             : out std_logic;
  led_B             : out std_logic;
  led_Z             : out std_logic;
  digit_select      : out std_logic_vector(3 downto 0);
  segments          : out std_logic_vector(6 downto 0);
  forward_movement_signal  : out std_logic;
  backward_movement_signal : out std_logic;
  beep_signal       : out std_logic;
  serwo_pwm_signal : out std_logic;
  led               : out std_logic
  );
end engine_control;
architecture Behavioral of engine_control is
  signal joint_angle_signal : integer range 0 to 360;
  type state_type is (
                    WAIT_FOR_INIT, 
                    DEFAULT_STATE,
                    WAIT_FOR_START, 
                    FORWARD_MOVEMENT, 
                    BACKWARD_MOVEMENT, 
                    STOP_MOVEMENT, 
                    ENDING
                    );

  signal state : state_type := WAIT_FOR_INIT;
  signal last_state : state_type := WAIT_FOR_INIT;

  signal max_value_signal : std_logic := '0';
  signal min_value_signal : std_logic := '0';

  signal init_button_active : std_logic := '0';
  signal start_button_active : std_logic := '0';
  signal stop_button_active : std_logic := '0';
  signal end_button_active : std_logic := '0';
  signal prev_init_button : std_logic := '1';
  signal prev_start_button : std_logic := '1';
  signal prev_stop_button : std_logic := '1';
  signal prev_end_button : std_logic := '1';

  signal forward_movement_internal  : std_logic := '0';
  signal backward_movement_internal : std_logic := '0';

  -- buzzer
  signal beep_toggle    : std_logic := '0';      -- sygnał 1kHz (ton)
  signal beep_counter   : integer := 0;           -- licznik do generowania tonu
  signal seq_counter    : integer := 0;           -- licznik faz sekwencji (beep/pauza)
  signal beep_phase     : integer := 0;           -- numer fazy 

  constant CLK_FREQ     : integer := 50_000_000;  -- 50 MHz zegar - 1 takt = 20 ns
  constant TONE_FREQ    : integer := 1000;        -- 1 kHz ton buzzera
  constant BEEP_TIME    : integer := CLK_FREQ / (2 * TONE_FREQ); -- półokres tonu

  constant PHASE_DURATION : integer := CLK_FREQ / 5; -- 0.2 s na fazę beep/pauza
  constant TOTAL_PHASES   : integer := 7;          -- 3 beepy + przerwy + dłuższa przerwa

-- PWM
  constant PWM_PERIOD : integer := CLK_FREQ / 50;
  constant PULSE_NEUTRAL : integer := CLK_FREQ * 15 / 10000;
  constant PULSE_BACKWARD : integer := CLK_FREQ * 5 / 10000;
  constant PULSE_FORWARD : integer := CLK_FREQ * 25 / 10000;
  signal pwm_counter : integer range 0 to PWM_PERIOD := 0;
  signal pwm_output : std_logic := '0';
  signal current_pulse_width : integer := PULSE_NEUTRAL;

  -- Delay update logic
  signal update_counter : integer := 0;
  signal update_enable : std_logic := '0';
  constant UPDATE_INTERVAL : integer := 200_000; -- 20ms

  attribute keep : boolean;
  attribute keep of pwm_output : signal is true;
  attribute keep of forward_movement_internal : signal is true;
  attribute keep of backward_movement_internal : signal is true;
  attribute keep of state : signal is true;

  component Encoder_LED
    port (
      clk          : in std_logic;
      enc_A        : in std_logic;
      enc_B        : in std_logic;
      enc_Z        : in std_logic;
      led_A        : out std_logic;
      led_B        : out std_logic;
      led_Z        : out std_logic;
      digit_select : out std_logic_vector(3 downto 0);
      segments     : out std_logic_vector(6 downto 0);
      joint_angle  : out integer range 0 to 360
    );
  end component;

begin
  -- Instantion of Encoder_LED
  encoder_led_inst : Encoder_LED
    port map (
      clk => clk,
      enc_A => signal_A,
      enc_B => signal_B,  
      enc_Z => signal_Z,
      led_A => led_A,
      led_B => led_B,
      led_Z => led_Z,
      digit_select => digit_select,
      segments => segments,
      joint_angle => joint_angle_signal
    );

  process(clk)
    begin
        if rising_edge(clk) then
          prev_init_button <= init_button;
          prev_start_button <= start_button;
          prev_stop_button <= stop_button;
          prev_end_button <= end_button;
        end if;
    end process;

  process(clk)
    begin
        if rising_edge(clk) then
          if state = FORWARD_MOVEMENT and stop_button_active = '1' then
            last_state <= FORWARD_MOVEMENT;
          elsif state = BACKWARD_MOVEMENT and stop_button_active = '1' then
            last_state <= BACKWARD_MOVEMENT;
          end if;
        end if;
    end process;

  process(clk)
    begin
        if rising_edge(clk) then
          if state = DEFAULT_STATE then
            if seq_counter = PHASE_DURATION then
              seq_counter <= 0;
              if beep_phase = TOTAL_PHASES - 1 then
                beep_phase <= 0;
              else
                beep_phase <= beep_phase + 1;
              end if;
            else
              seq_counter <= seq_counter + 1;
            end if;

            if beep_phase mod 2 = 0 then  -- w fazach parzystych beep (ton)
              if beep_counter = BEEP_TIME then
                beep_counter <= 0;
                beep_toggle <= not beep_toggle;
              else
                beep_counter <= beep_counter + 1;
              end if;
            else                         -- w fazach nieparzystych pauza (cisza)
              beep_toggle <= '0';
              beep_counter <= 0;
            end if;

          else
            beep_toggle <= '0';
            beep_counter <= 0;
            seq_counter <= 0;
            beep_phase <= 0;
          end if;
        end if;
      end process;
  
  process(clk)  -- Update enable timer
    begin
      if rising_edge(clk) then
        if update_counter < UPDATE_INTERVAL then
          update_counter <= update_counter + 1;
          update_enable <= '0';
        else
          update_counter <= 0;
          update_enable <= '1';
        end if;
      end if;
    end process;

  process(clk)  -- PWM pulse width update
    begin
      if rising_edge(clk) then
        if update_enable = '1' then
          if forward_movement_internal = '1' and current_pulse_width < PULSE_FORWARD then
            current_pulse_width <= current_pulse_width + STEP_SIZE;
          elsif backward_movement_internal = '1' and current_pulse_width > PULSE_BACKWARD then
            current_pulse_width <= current_pulse_width - STEP_SIZE;
          end if;
        end if;
      end if;
    end process;
    
  process(clk)  -- PWM generation
    begin
      if rising_edge(clk) then
        if pwm_counter < PWM_PERIOD then
          pwm_counter <= pwm_counter + 1;
        else
          pwm_counter <= 0;
        end if;
      end if;
    end process;

  pwm_output <= '1' when pwm_counter < current_pulse_width else '0';

  -- Button state detection
  init_button_active <= '1' when init_button = '0' and prev_init_button = '1' else '0';
  start_button_active <= '1' when start_button = '0' and prev_start_button = '1' else '0';
  stop_button_active <= '1' when stop_button = '0' and prev_stop_button = '1' else '0';
  end_button_active <= '1' when end_button = '0' and prev_end_button = '1' else '0';

  beep_signal <= beep_toggle when state = DEFAULT_STATE else '0';
  forward_movement_internal  <= '1' when state = FORWARD_MOVEMENT else '0';
  backward_movement_internal <= '1' when state = BACKWARD_MOVEMENT or (state = DEFAULT_STATE and signal_Z = '0') else '0';
  forward_movement_signal  <= forward_movement_internal;
  backward_movement_signal <= backward_movement_internal;


  min_value_signal <= '1' when joint_angle_signal <= MIN_VALUE else '0';
  max_value_signal <= '1' when joint_angle_signal >= MAX_VALUE else '0';

  process(clk)
    begin
      if rising_edge(clk) then
        case state is
          when WAIT_FOR_INIT =>
            if init_button_active = '1' then
              state <= DEFAULT_STATE;
            end if;

          when DEFAULT_STATE =>
            if signal_Z = '1' then
              state <= WAIT_FOR_START;
            end if;

          when WAIT_FOR_START =>
            if start_button_active = '1' then
              state <= FORWARD_MOVEMENT;
            end if;

          when FORWARD_MOVEMENT =>
            if max_value_signal = '1' then
              state <= BACKWARD_MOVEMENT;
            elsif stop_button_active = '1' then
              state <= STOP_MOVEMENT;
            elsif end_button_active = '1' then
              state <= ENDING;
            end if;

          when BACKWARD_MOVEMENT =>
            if min_value_signal = '1' then
              state <= FORWARD_MOVEMENT;
            elsif stop_button_active = '1' then
              state <= STOP_MOVEMENT;
            elsif end_button_active = '1' then
              state <= ENDING;
            end if;

          when STOP_MOVEMENT =>
            if start_button_active = '1' then
              if last_state = FORWARD_MOVEMENT then
                state <= FORWARD_MOVEMENT;
              else
                state <= BACKWARD_MOVEMENT;
              end if;
            elsif end_button_active = '1' then
              state <= ENDING;
            end if;

          when ENDING =>
            state <= WAIT_FOR_INIT;

          when others =>
            state <= WAIT_FOR_INIT;
        end case;
      end if;
    end process;

    serwo_pwm_signal <= pwm_output;
    led <= '0' when current_pulse_width /= PULSE_NEUTRAL else '1';

end Behavioral;