-------------------------------------------------------------------------------
-- TP-SecureNode -- Kit de verification
-- Fichier      : tp_axis_sink_bfm.vhd   (VHDL-2008, simulation uniquement)
-- Role         : puits AXI4-Stream avec contre-pression aleatoire (TREADY) et
--                comparaison mot a mot (TDATA + TLAST) avec un fichier attendu.
-- Generiques   : G_EXPECT_FILE  fichier .tpf.txt attendu ("" = pas de comparaison)
--                G_READY_PROB   probabilite de TREADY = 1 a chaque cycle
--                G_SEED         graine
--                G_MAX_REPORT   nombre maximal de differences detaillees
-- Sorties      : done_o = 1 quand tous les mots attendus sont recus.
--                errors_o = differences + mots en trop.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;
use std.textio.all;

entity tp_axis_sink_bfm is
  generic (
    G_EXPECT_FILE : string   := "";
    G_READY_PROB  : real     := 1.0;
    G_SEED        : positive := 3;
    G_MAX_REPORT  : natural  := 10;
    G_NAME        : string   := "sink"
  );
  port (
    aclk          : in  std_logic;
    aresetn       : in  std_logic;
    s_axis_tdata  : in  std_logic_vector(31 downto 0);
    s_axis_tlast  : in  std_logic;
    s_axis_tvalid : in  std_logic;
    s_axis_tready : out std_logic;
    words_o       : out natural;
    frames_o      : out natural;
    errors_o      : out natural;
    done_o        : out std_logic
  );
end entity tp_axis_sink_bfm;

architecture sim of tp_axis_sink_bfm is
  signal ready : std_logic := '0';
begin

  s_axis_tready <= ready;

  -- Contre-pression aleatoire
  p_ready : process
    variable s1, s2 : positive;
    variable r      : real;
  begin
    s1 := G_SEED;
    s2 := G_SEED + 104729;
    ready <= '0';
    wait until rising_edge(aclk) and aresetn = '1';
    loop
      uniform(s1, s2, r);
      if r < G_READY_PROB then
        ready <= '1';
      else
        ready <= '0';
      end if;
      wait until rising_edge(aclk);
    end loop;
  end process;

  -- Verification
  p_check : process
    file     f        : text;
    variable st       : file_open_status;
    variable has_file : boolean := false;
    variable eof_exp  : boolean := true;
    variable l        : line;
    variable ew       : std_logic_vector(31 downto 0);
    variable el       : integer;
    variable ok       : boolean;
    variable nw, nf   : natural := 0;
    variable ne       : natural := 0;
    variable nexp     : natural := 0;
    variable got_last : std_logic;

    -- lit le prochain mot attendu ; renvoie false en fin de fichier
    procedure next_expected(variable found : out boolean) is
    begin
      found := false;
      while not endfile(f) loop
        readline(f, l);
        next when l'length = 0;
        next when l.all(l'low) = '#';
        hread(l, ew, ok);
        next when not ok;
        read(l, el, ok);
        if not ok then
          el := 0;
        end if;
        found := true;
        return;
      end loop;
    end procedure;

    variable have_exp : boolean;
  begin
    words_o  <= 0;
    frames_o <= 0;
    errors_o <= 0;
    done_o   <= '0';
    if G_EXPECT_FILE'length > 0 then
      file_open(st, f, G_EXPECT_FILE, read_mode);
      assert st = open_ok
        report G_NAME & " : impossible d'ouvrir " & G_EXPECT_FILE severity failure;
      has_file := true;
      next_expected(have_exp);
      eof_exp := not have_exp;
      if eof_exp then
        done_o <= '1';
      end if;
    end if;

    loop
      wait until rising_edge(aclk);
      if aresetn = '1' and s_axis_tvalid = '1' and ready = '1' then
        nw := nw + 1;
        got_last := s_axis_tlast;
        if got_last = '1' then
          nf := nf + 1;
        end if;
        if has_file then
          if eof_exp then
            ne := ne + 1;
            if ne <= G_MAX_REPORT then
              report G_NAME & " : mot en trop #" & integer'image(nw) & " = 0x" & to_hstring(s_axis_tdata)
                severity error;
            end if;
          else
            if s_axis_tdata /= ew or (got_last = '1') /= (el /= 0) then
              ne := ne + 1;
              if ne <= G_MAX_REPORT then
                report G_NAME & " : mot #" & integer'image(nw) & " (trame " & integer'image(nf)
                     & ") recu 0x" & to_hstring(s_axis_tdata) & " L=" & std_logic'image(got_last)
                     & " attendu 0x" & to_hstring(ew) & " L=" & integer'image(el) severity error;
              end if;
            end if;
            nexp := nexp + 1;
            next_expected(have_exp);
            if not have_exp then
              eof_exp := true;
              done_o  <= '1';
            end if;
          end if;
        end if;
        words_o  <= nw;
        frames_o <= nf;
        errors_o <= ne;
      end if;
    end loop;
  end process;

end architecture sim;
