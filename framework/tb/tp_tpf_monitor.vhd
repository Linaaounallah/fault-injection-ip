-------------------------------------------------------------------------------
-- TP-SecureNode -- Kit de verification
-- Fichier      : tp_tpf_monitor.vhd   (VHDL-2008, simulation uniquement)
-- Role         : moniteur PASSIF de conformite TPF sur un lien AXI4-Stream.
--                Verifie pour chaque trame : MAGIC = 0xA5, 1 <= LENGTH <= 256,
--                TLAST exactement sur le mot LENGTH+2, CHECKSUM = XOR des mots
--                0..LENGTH+1. Optionnellement : TDATA/TLAST stables tant que
--                TVALID = 1 et TREADY = 0 (regle du protocole).
-- Generiques   : G_STRICT = true  -> une trame invalide est une erreur
--                G_STRICT = false -> simple note (lien ou des fautes sont
--                                    attendues, ex. entree du filtre)
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tp_tpf_monitor is
  generic (
    G_NAME   : string  := "mon";
    G_STRICT : boolean := true
  );
  port (
    aclk          : in  std_logic;
    aresetn       : in  std_logic;
    tdata         : in  std_logic_vector(31 downto 0);
    tlast         : in  std_logic;
    tvalid        : in  std_logic;
    tready        : in  std_logic;
    frames_ok_o   : out natural;
    frames_bad_o  : out natural;
    proto_err_o   : out natural
  );
end entity tp_tpf_monitor;

architecture sim of tp_tpf_monitor is
begin

  process
    variable idx      : natural := 0;
    variable len      : natural := 0;
    variable acc      : std_logic_vector(31 downto 0) := (others => '0');
    variable bad      : boolean := false;
    variable nok, nbad, nproto : natural := 0;
    variable prev_v   : std_logic := '0';
    variable prev_r   : std_logic := '0';
    variable prev_d   : std_logic_vector(31 downto 0);
    variable prev_l   : std_logic;

    procedure fail(msg : string) is
    begin
      if not bad then
        bad := true;
        report G_NAME & " : trame " & integer'image(nok + nbad) & " invalide : " & msg
          severity note;
      end if;
    end procedure;
  begin
    frames_ok_o  <= 0;
    frames_bad_o <= 0;
    proto_err_o  <= 0;
    loop
      wait until rising_edge(aclk);
      if aresetn = '0' then
        idx := 0; acc := (others => '0'); bad := false; prev_v := '0';
      else
        -- regle de stabilite AXI4-Stream
        if prev_v = '1' and prev_r = '0' then
          if tvalid = '0' or tdata /= prev_d or tlast /= prev_l then
            nproto := nproto + 1;
            report G_NAME & " : VIOLATION AXI4-Stream (TVALID retire ou TDATA/TLAST modifie avant TREADY)"
              severity error;
          end if;
        end if;
        prev_v := tvalid; prev_r := tready; prev_d := tdata; prev_l := tlast;

        if tvalid = '1' and tready = '1' then
          if idx = 0 then
            len := to_integer(unsigned(tdata(15 downto 0)));
            if tdata(31 downto 24) /= x"A5" then
              fail("MAGIC 0x" & to_hstring(tdata(31 downto 24)));
            end if;
            if len < 1 or len > 256 then
              fail("LENGTH " & integer'image(len));
            end if;
          end if;

          if tlast = '1' then
            if idx /= len + 2 then
              fail("TLAST au mot " & integer'image(idx) & ", attendu " & integer'image(len + 2));
            elsif tdata /= acc then
              fail("CHECKSUM 0x" & to_hstring(tdata) & " /= 0x" & to_hstring(acc));
            end if;
            if bad then
              nbad := nbad + 1;
              if G_STRICT then
                report G_NAME & " : trame non conforme TPF" severity error;
              end if;
            else
              nok := nok + 1;
            end if;
            idx := 0; acc := (others => '0'); bad := false;
          else
            if idx > 258 then
              fail("plus de 259 mots sans TLAST");
            end if;
            acc := acc xor tdata;
            idx := idx + 1;
          end if;
          frames_ok_o  <= nok;
          frames_bad_o <= nbad;
        end if;
        proto_err_o <= nproto;
      end if;
    end loop;
  end process;

end architecture sim;
