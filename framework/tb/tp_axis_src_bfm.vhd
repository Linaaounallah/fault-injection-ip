-------------------------------------------------------------------------------
-- TP-SecureNode -- Kit de verification
-- Fichier      : tp_axis_src_bfm.vhd   (VHDL-2008, simulation uniquement)
-- Role         : source AXI4-Stream qui rejoue un fichier de trames .tpf.txt
--                (produit par tools/tpf_tool.py) avec des trous aleatoires sur
--                TVALID. Conforme AXI4-Stream : une fois TVALID leve, TDATA et
--                TLAST restent stables jusqu'a TREADY.
-- Generiques   : G_FILE        chemin du fichier .tpf.txt
--                G_VALID_PROB  probabilite de presenter un mot a chaque cycle
--                              (1.0 = debit maximal, 0.5 = un cycle sur deux...)
--                G_SEED        graine (reproductibilite)
-- Le rejeu commence au premier front ou aresetn = '1' et start_i = '1'.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;
use std.textio.all;

entity tp_axis_src_bfm is
  generic (
    G_FILE       : string;
    G_VALID_PROB : real     := 1.0;
    G_SEED       : positive := 1;
    G_NAME       : string   := "src"
  );
  port (
    aclk          : in  std_logic;
    aresetn       : in  std_logic;
    start_i       : in  std_logic := '1';
    m_axis_tdata  : out std_logic_vector(31 downto 0);
    m_axis_tlast  : out std_logic;
    m_axis_tvalid : out std_logic;
    m_axis_tready : in  std_logic;
    words_o       : out natural;
    frames_o      : out natural;
    done_o        : out std_logic
  );
end entity tp_axis_src_bfm;

architecture sim of tp_axis_src_bfm is
begin

  process
    file     f       : text;
    variable st      : file_open_status;
    variable l       : line;
    variable w       : std_logic_vector(31 downto 0);
    variable last    : integer;
    variable ok      : boolean;
    variable s1, s2  : positive;
    variable r       : real;
    variable nw, nf  : natural := 0;
  begin
    s1 := G_SEED;
    s2 := G_SEED + 7919;
    m_axis_tvalid <= '0';
    m_axis_tdata  <= (others => '0');
    m_axis_tlast  <= '0';
    words_o  <= 0;
    frames_o <= 0;
    done_o   <= '0';

    file_open(st, f, G_FILE, read_mode);
    assert st = open_ok
      report G_NAME & " : impossible d'ouvrir " & G_FILE severity failure;

    loop
      wait until rising_edge(aclk);
      exit when aresetn = '1' and start_i = '1';
    end loop;

    while not endfile(f) loop
      readline(f, l);
      next when l'length = 0;
      next when l.all(l'low) = '#';
      hread(l, w, ok);
      next when not ok;
      read(l, last, ok);
      if not ok then
        last := 0;
      end if;

      -- trous aleatoires avant le mot
      loop
        uniform(s1, s2, r);
        exit when r < G_VALID_PROB;
        m_axis_tvalid <= '0';
        wait until rising_edge(aclk);
      end loop;

      m_axis_tdata  <= w;
      m_axis_tlast  <= '1' when last /= 0 else '0';
      m_axis_tvalid <= '1';
      loop
        wait until rising_edge(aclk);
        exit when m_axis_tready = '1';
      end loop;
      nw := nw + 1;
      if last /= 0 then
        nf := nf + 1;
      end if;
      words_o  <= nw;
      frames_o <= nf;
    end loop;

    m_axis_tvalid <= '0';
    m_axis_tlast  <= '0';
    file_close(f);
    report G_NAME & " : fin du rejeu, " & integer'image(nw) & " mot(s), "
         & integer'image(nf) & " trame(s)" severity note;
    done_o <= '1';
    wait;
  end process;

end architecture sim;
