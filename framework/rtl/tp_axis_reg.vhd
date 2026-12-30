-------------------------------------------------------------------------------
-- TP-SecureNode -- Projet fil rouge SoC IoT securise (ZedBoard Zynq-7000)
-- Fichier      : tp_axis_reg.vhd
-- Role         : etage de registre AXI4-Stream plein debit (skid buffer).
--                - casse les chemins combinatoires TVALID/TDATA ET TREADY
--                - 1 mot par cycle en regime etabli, latence 1 cycle
--                - aucune perte ni duplication sous contre-pression
-- Norme        : VHDL-93/2002 (synthetisable)
-- Usage        : a placer en entree et/ou en sortie de toute IP de flux.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tp_axis_reg is
  generic (
    G_DATA_W : natural := 32
  );
  port (
    aclk          : in  std_logic;
    aresetn       : in  std_logic;
    s_axis_tdata  : in  std_logic_vector(G_DATA_W-1 downto 0);
    s_axis_tlast  : in  std_logic;
    s_axis_tvalid : in  std_logic;
    s_axis_tready : out std_logic;
    m_axis_tdata  : out std_logic_vector(G_DATA_W-1 downto 0);
    m_axis_tlast  : out std_logic;
    m_axis_tvalid : out std_logic;
    m_axis_tready : in  std_logic
  );
end entity tp_axis_reg;

architecture rtl of tp_axis_reg is
  signal m_data_r  : std_logic_vector(G_DATA_W-1 downto 0) := (others => '0');
  signal m_last_r  : std_logic := '0';
  signal m_valid_r : std_logic := '0';
  signal sk_data_r : std_logic_vector(G_DATA_W-1 downto 0) := (others => '0');
  signal sk_last_r : std_logic := '0';
  signal sk_valid_r: std_logic := '0';   -- tampon de secours occupe
begin

  s_axis_tready <= not sk_valid_r;       -- registre : pas de chemin combinatoire
  m_axis_tdata  <= m_data_r;
  m_axis_tlast  <= m_last_r;
  m_axis_tvalid <= m_valid_r;

  process (aclk)
  begin
    if rising_edge(aclk) then
      if aresetn = '0' then
        m_valid_r  <= '0';
        sk_valid_r <= '0';
      else
        if sk_valid_r = '0' then
          -- l'entree est acceptee ce cycle si s_axis_tvalid = 1
          if m_valid_r = '0' or m_axis_tready = '1' then
            m_valid_r <= s_axis_tvalid;
            m_data_r  <= s_axis_tdata;
            m_last_r  <= s_axis_tlast;
          elsif s_axis_tvalid = '1' then
            -- sortie bloquee : le mot accepte va dans le tampon de secours
            sk_valid_r <= '1';
            sk_data_r  <= s_axis_tdata;
            sk_last_r  <= s_axis_tlast;
          end if;
        else
          -- tampon plein : entree bloquee ; vidage quand la sortie avance
          if m_axis_tready = '1' then
            m_valid_r  <= '1';
            m_data_r   <= sk_data_r;
            m_last_r   <= sk_last_r;
            sk_valid_r <= '0';
          end if;
        end if;
      end if;
    end if;
  end process;

end architecture rtl;
