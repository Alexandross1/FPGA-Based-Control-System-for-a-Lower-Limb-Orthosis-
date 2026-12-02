library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity Encoder_LED is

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
end Encoder_LED;

architecture Behavioral of Encoder_LED is
  constant PULSES_PER_REV : integer := 2880;
  signal angle   : integer range 0 to 360 := 0; 
  signal counter : integer range -2880 to 2880 := 0; 
  signal enc_A_last, enc_B_last : std_logic := '0'; 
  signal hundreds, tens, ones : integer := 0;
  signal current_digit : integer range 0 to 3 := 0;

  signal quad_state : std_logic_vector(3 downto 0); 

  
  -- Dzielnik zegara
  signal slow_clk : std_logic := '0';
  signal clk_div : integer := 0;

  type seg_table is array (0 to 11) of std_logic_vector(6 downto 0);
  constant SEGMENTS_LOOKUP : seg_table := (
    "1000000", -- 0
    "1111001", -- 1
    "0100100", -- 2
    "0110000", -- 3
    "0011001", -- 4
    "0010010", -- 5
    "0000010", -- 6
    "1111000", -- 7
    "0000000", -- 8
    "0010000", -- 9
    "0001100", -- P
    "1000111"  -- L
  );
begin
  -- Sterowanie diodami LED
  led_A <= not enc_A;
  led_B <= not enc_B;
  led_Z <= not enc_Z;

  -- Dzielnik zegara
  process(clk)
  begin
    if rising_edge(clk) then
      if clk_div = 50000 then 
        slow_clk <= not slow_clk;
        clk_div <= 0;
      else
        clk_div <= clk_div + 1;
      end if;
    end if;
  end process;

  
  process(clk)
  begin
    if rising_edge(clk) then
      -- Stwórz kwadraturowy stan
      quad_state <= enc_A_last & enc_B_last & enc_A & enc_B;
      -- Zapamiętaj poprzednie stany
      enc_A_last <= enc_A;
      enc_B_last <= enc_B;
      -- Zliczanie
      if enc_Z = '1' then
        counter <= 0;
      else
        case quad_state is
          when "0001" | "0111" | "1110" | "1000" =>
            counter <= counter + 1;
          when "0010" | "1011" | "1101" | "0100" =>
            counter <= counter - 1;
          when others =>
            -- brak zmiany lub zakłócenie
        end case;
      end if;
    end if;
  end process;

-- Kąt w stopniach
angle <= (abs(counter) * 360) / PULSES_PER_REV;
joint_angle <= angle;

  process(slow_clk)
  begin
    if rising_edge(slow_clk) then
      -- Rozbicie wartości na setki, dziesiątki i jedności
      hundreds <= angle / 100;
      tens     <= (angle mod 100) / 10;
      ones     <= angle mod 10;

      -- Wyświetlanie na segmentach
      case current_digit is
        when 0 => -- Jedności
          digit_select <= "1110"; 
          segments <= SEGMENTS_LOOKUP(ones);
        when 1 => -- Dziesiątki
          digit_select <= "1101"; 
          segments <= SEGMENTS_LOOKUP(tens);
        when 2 => -- Setki
          digit_select <= "1011";  
          segments <= SEGMENTS_LOOKUP(hundreds);
        when 3 => -- Znak minus
          digit_select <= "0111";  
          if counter < 0 then
            segments <= SEGMENTS_LOOKUP(10); -- (P)
          else
            segments <= SEGMENTS_LOOKUP(11); -- (L)
          end if;
        when others => 
          digit_select <= "1111";  
          segments <= "1111111";   
      end case;

      -- Przełączanie cyfr
      if current_digit = 3 then
        current_digit <= 0;
      else
        current_digit <= current_digit + 1;
      end if;
    end if;
  end process;

end Behavioral;