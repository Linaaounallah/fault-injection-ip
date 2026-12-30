-------------------------------------------------------------------------------
-- TP-SecureNode -- Kit de verification
-- Fichier      : tb_tp_10_fij.vhd   (VHDL-2008)
-- Role         : TESTBENCH AUTOVERIFIANT D'EXEMPLE pour une IP de flux.
--                A copier et adapter pour votre module. Structure :
--                  1. tests du contrat de registres commun (ID, SCRATCH,
--                     reserves, CONTROL, W1C, IRQ)
--                  2. flux de trames avec contre-pression aleatoire des deux
--                     cotes, comparaison au fichier attendu, moniteur TPF
--                  3. verification des registres specifiques
--                  4. verdict unique : "RESULTAT : PASS" ou "RESULTAT : FAIL"
-- Generiques   : G_STIM_FILE  trames d'entree (.tpf.txt)
--                G_EXP_FILE   trames attendues en sortie (ici = entree)
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.tp_pkg.all;
use work.tp_axil_bfm_pkg.all;

entity tb_tp_10_fij is
 generic (
    G_STIM_FILE : string :=
        "../../tb/vectors/f01.tpf.txt";

    G_EXP_FILE : string :=
        "../../tb/vectors/f01.tpf.txt";

    G_VALID_PROB : real := 0.7;
    G_READY_PROB : real := 0.6;
    G_SEED       : positive := 11;
    G_FAULT_MODE : natural range 1 to 6 := 1;
G_TEST       : natural := 1
);
end entity tb_tp_10_fij;

architecture tb of tb_tp_10_fij is

  constant T_CLK : time := 10 ns;   -- 100 MHz (FCLK_CLK0)

  signal aclk    : std_logic := '0';
  signal aresetn : std_logic := '0';
  signal running : boolean   := true;

  signal axil_m2s : t_axil_m2s := C_AXIL_M2S_IDLE;
  signal axil_s2m : t_axil_s2m;

  signal irq   : std_logic;
  signal evt   : std_logic_vector(3 downto 0);

  signal in_tdata, out_tdata   : std_logic_vector(31 downto 0);
  signal in_tlast, out_tlast   : std_logic;
  signal in_tvalid, out_tvalid : std_logic;
  signal in_tready, out_tready : std_logic;

  signal src_start  : std_logic := '0';
  signal src_done   : std_logic;
  signal src_frames : natural;
  signal snk_done   : std_logic;
  signal snk_words  : natural;
  signal snk_frames : natural;
  signal snk_errors : natural;
  signal mon_ok, mon_bad, mon_proto : natural;
  signal evt_frames : natural := 0;
  signal evt_alerts : natural := 0;
  signal delay_cycles : natural := 0;
  signal src_tvalid : std_logic;

begin

  in_tvalid <= src_tvalid and not src_done;
  aclk <= not aclk after T_CLK / 2 when running else '0';

  -----------------------------------------------------------------------------
  -- DUT
  -----------------------------------------------------------------------------
  dut : entity work.tp_10_fij
    port map (
      aclk => aclk, aresetn => aresetn,
      s_axi_awaddr => axil_m2s.awaddr(15 downto 0), s_axi_awprot => axil_m2s.awprot,
      s_axi_awvalid => axil_m2s.awvalid, s_axi_awready => axil_s2m.awready,
      s_axi_wdata => axil_m2s.wdata, s_axi_wstrb => axil_m2s.wstrb,
      s_axi_wvalid => axil_m2s.wvalid, s_axi_wready => axil_s2m.wready,
      s_axi_bresp => axil_s2m.bresp, s_axi_bvalid => axil_s2m.bvalid, s_axi_bready => axil_m2s.bready,
      s_axi_araddr => axil_m2s.araddr(15 downto 0), s_axi_arprot => axil_m2s.arprot,
      s_axi_arvalid => axil_m2s.arvalid, s_axi_arready => axil_s2m.arready,
      s_axi_rdata => axil_s2m.rdata, s_axi_rresp => axil_s2m.rresp,
      s_axi_rvalid => axil_s2m.rvalid, s_axi_rready => axil_m2s.rready,
      irq => irq, evt_o => evt,
      s_axis_tdata => in_tdata, s_axis_tlast => in_tlast,
      s_axis_tvalid => in_tvalid, s_axis_tready => in_tready,
      m_axis_tdata => out_tdata, m_axis_tlast => out_tlast,
      m_axis_tvalid => out_tvalid, m_axis_tready => out_tready
    );

  -----------------------------------------------------------------------------
  -- Environnement de flux
  -----------------------------------------------------------------------------
  u_src : entity work.tp_axis_src_bfm
    generic map (G_FILE => G_STIM_FILE, G_VALID_PROB => G_VALID_PROB, G_SEED => G_SEED, G_NAME => "src")
    port map (aclk => aclk, aresetn => aresetn, start_i => src_start,
              m_axis_tdata => in_tdata, m_axis_tlast => in_tlast,
              m_axis_tvalid => src_tvalid, m_axis_tready => in_tready,
              words_o => open, frames_o => src_frames, done_o => src_done);

  u_snk : entity work.tp_axis_sink_bfm
    generic map (G_EXPECT_FILE => G_EXP_FILE, G_READY_PROB => G_READY_PROB, G_SEED => G_SEED + 1, G_NAME => "sink")
    port map (aclk => aclk, aresetn => aresetn,
              s_axis_tdata => out_tdata, s_axis_tlast => out_tlast,
              s_axis_tvalid => out_tvalid, s_axis_tready => out_tready,
              words_o => snk_words, frames_o => snk_frames, errors_o => snk_errors, done_o => snk_done);

  u_mon_in : entity work.tp_tpf_monitor
    generic map (G_NAME => "mon_entree", G_STRICT => false)
    port map (aclk => aclk, aresetn => aresetn, tdata => in_tdata, tlast => in_tlast,
              tvalid => in_tvalid, tready => in_tready,
              frames_ok_o => open, frames_bad_o => open, proto_err_o => open);

  u_mon_out : entity work.tp_tpf_monitor
    generic map (
        G_NAME => "mon_sortie",
        G_STRICT => (G_TEST /= 4 and G_TEST /= 5
             and G_TEST /= 6 and G_TEST /= 8
             and G_TEST /= 9))
    port map (aclk => aclk, aresetn => aresetn, tdata => out_tdata, tlast => out_tlast,
              tvalid => out_tvalid, tready => out_tready,
              frames_ok_o => mon_ok, frames_bad_o => mon_bad, proto_err_o => mon_proto);

  -- Comptage des impulsions evt_o(FRAME)
  p_evt : process (aclk)
begin
    if rising_edge(aclk) then
        if aresetn = '0' then
            evt_frames <= 0;
            evt_alerts <= 0;
        else
            if evt(3) = '1' then
                evt_frames <= evt_frames + 1;
            end if;

            if evt(2) = '1' then
                evt_alerts <= evt_alerts + 1;
            end if;
        end if;
    end if;
end process;

  -----------------------------------------------------------------------------
  -- Sequence de test
  -----------------------------------------------------------------------------
  -- F-07 : Mesure du retard sur le mot cible
p_delay : process(aclk)
    variable frame_idx : natural := 0;
    variable word_idx  : natural := 0;
begin
    if rising_edge(aclk) then

        if aresetn = '0' then
            frame_idx := 0;
            word_idx := 0;
            delay_cycles <= 0;

        elsif G_TEST = 7 then

            -- Mesure avant le mot cible
            if frame_idx = 1 and word_idx = 4 then
                if out_tvalid = '0' then
                    delay_cycles <= delay_cycles + 1;
                end if;
            end if;

            -- Comptage des mots effectivement transmis
            if out_tvalid = '1' and out_tready = '1' then

                if out_tlast = '1' then
                    frame_idx := frame_idx + 1;
                    word_idx := 0;
                else
                    word_idx := word_idx + 1;
                end if;

            end if;

        end if;

    end if;
end process;
  p_test : process
    variable errs : natural := 0;
begin

    -- Initialisation
    aresetn <= '0';

    for i in 1 to 10 loop
        wait until rising_edge(aclk);
    end loop;

    aresetn <= '1';
    wait until rising_edge(aclk);

    -- R-01 : Verification de l'identifiant
    report "=== R-01 : Identification FIJ ==="
        severity note;

    axil_check(aclk, axil_m2s, axil_s2m,
        TP_REG_ID, x"54500A01",
        "R-01 ID FIJ", errs);

    -- Tentative d'ecriture dans ID
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_ID, x"FFFFFFFF");

    -- Verification que ID reste inchange
    axil_check(aclk, axil_m2s, axil_s2m,
        TP_REG_ID, x"54500A01",
        "R-01 ID lecture seule", errs);


-- R-02 : Verification de SCRATCH et WSTRB
report "=== R-02 : SCRATCH et WSTRB ==="
    severity note;

-- Ecriture complete du registre
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_SCRATCH, x"CAFE1234");

-- Verification de la valeur
axil_check(aclk, axil_m2s, axil_s2m,
    TP_REG_SCRATCH, x"CAFE1234",
    "R-02 SCRATCH", errs);

-- Modification du dernier octet uniquement
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_SCRATCH, x"000000AB", "0001");

-- Verification de l'ecriture partielle
axil_check(aclk, axil_m2s, axil_s2m,
    TP_REG_SCRATCH, x"CAFE12AB",
    "R-02 SCRATCH WSTRB", errs);


-- R-03 : Adresses reservees et non decodees
report "=== R-03 : Adresses reservees ==="
    severity note;

-- Adresse reservee 0x14
axil_write(aclk, axil_m2s, axil_s2m,
    16#14#, x"12345678");

axil_check(aclk, axil_m2s, axil_s2m,
    16#14#, x"00000000",
    "R-03 Adresse 0x14", errs);

-- Adresse non decodee 0x44
axil_write(aclk, axil_m2s, axil_s2m,
    16#44#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#44#, x"00000000",
    "R-03 Adresse 0x44", errs);

-- Adresse non decodee 0xFFC
axil_write(aclk, axil_m2s, axil_s2m,
    16#FFC#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#FFC#, x"00000000",
    "R-03 Adresse 0xFFC", errs);

-- Verification que SCRATCH reste intact
axil_check(aclk, axil_m2s, axil_s2m,
    TP_REG_SCRATCH, x"CAFE12AB",
    "R-03 SCRATCH inchange", errs);
-- R-04 : Valeurs apres reset
report "=== R-04 : Valeurs apres reset ==="
    severity note;

-- Activation du reset
aresetn <= '0';

for i in 1 to 10 loop
    wait until rising_edge(aclk);
end loop;

-- Desactivation du reset
aresetn <= '1';
wait until rising_edge(aclk);

-- Registres communs
axil_check(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000000",
    "R-04 CONTROL", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    TP_REG_STATUS, x"00000000",
    "R-04 STATUS", errs);

-- Registres specifiques FIJ
axil_check(aclk, axil_m2s, axil_s2m,
    16#20#, x"00000000",
    "R-04 FAULT_MODE", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#24#, x"00000000",
    "R-04 TGT_FRAME", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#28#, x"00000000",
    "R-04 TGT_WORD", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#2C#, x"00000000",
    "R-04 TGT_BIT_DLY", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#30#, x"00000000",
    "R-04 REPEAT", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#34#, x"00000000",
    "R-04 SEED", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#38#, x"00000000",
    "R-04 INJ_CNT", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#3C#, x"00000000",
    "R-04 LAST_INJ", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#40#, x"00000000",
    "R-04 ARM_KEY", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#44#, x"00000000",
    "R-04 Adresse 0x44", errs);
-- R-05 : Registres R/W et masques
report "=== R-05 : Registres et masques ==="
    severity note;

-- FAULT_MODE : 3 bits
axil_write(aclk, axil_m2s, axil_s2m,
    16#20#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#20#, x"00000007",
    "R-05 FAULT_MODE", errs);

-- TGT_FRAME : 32 bits
axil_write(aclk, axil_m2s, axil_s2m,
    16#24#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#24#, x"FFFFFFFF",
    "R-05 TGT_FRAME", errs);

-- TGT_WORD : 9 bits
axil_write(aclk, axil_m2s, axil_s2m,
    16#28#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#28#, x"000001FF",
    "R-05 TGT_WORD", errs);

-- TGT_BIT_DLY : 16 bits
axil_write(aclk, axil_m2s, axil_s2m,
    16#2C#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#2C#, x"0000FFFF",
    "R-05 TGT_BIT_DLY", errs);

-- REPEAT : 16 bits
axil_write(aclk, axil_m2s, axil_s2m,
    16#30#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#30#, x"0000FFFF",
    "R-05 REPEAT", errs);

-- SEED : 32 bits
axil_write(aclk, axil_m2s, axil_s2m,
    16#34#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#34#, x"FFFFFFFF",
    "R-05 SEED", errs);

-- Autres valeurs sur les registres 32 bits
axil_write(aclk, axil_m2s, axil_s2m,
    16#24#, x"12345678");

axil_check(aclk, axil_m2s, axil_s2m,
    16#24#, x"12345678",
    "R-05 TGT_FRAME valeur variee", errs);

axil_write(aclk, axil_m2s, axil_s2m,
    16#34#, x"A5A55A5A");

axil_check(aclk, axil_m2s, axil_s2m,
    16#34#, x"A5A55A5A",
    "R-05 SEED valeur variee", errs);

-- INJ_CNT : registre en lecture seule
axil_write(aclk, axil_m2s, axil_s2m,
    16#38#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#38#, x"00000000",
    "R-05 INJ_CNT lecture seule", errs);

-- LAST_INJ : registre en lecture seule
axil_write(aclk, axil_m2s, axil_s2m,
    16#3C#, x"FFFFFFFF");

axil_check(aclk, axil_m2s, axil_s2m,
    16#3C#, x"00000000",
    "R-05 LAST_INJ lecture seule", errs);

-- R-06 : Protection de la configuration
report "=== R-06 : Configuration verrouillee ==="
    severity note;

-- 1. FIJ desarme
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000000");

-- 2. Configuration initiale
axil_write(aclk, axil_m2s, axil_s2m,
    16#20#, x"00000001");

axil_write(aclk, axil_m2s, axil_s2m,
    16#24#, x"00000002");

axil_write(aclk, axil_m2s, axil_s2m,
    16#28#, x"00000003");

axil_write(aclk, axil_m2s, axil_s2m,
    16#2C#, x"00000005");

axil_write(aclk, axil_m2s, axil_s2m,
    16#30#, x"00000000");

axil_write(aclk, axil_m2s, axil_s2m,
    16#34#, x"12345678");

-- 3. Armement protege
axil_write(aclk, axil_m2s, axil_s2m,
    16#40#, x"FA17C0DE");

axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000020");

-- Verification du bit ARMED
axil_check_mask(aclk, axil_m2s, axil_s2m,
    TP_REG_STATUS, x"00000100", x"00000100",
    "R-06 FIJ arme", errs);

-- 4. Tentatives de modification pendant armement
axil_write(aclk, axil_m2s, axil_s2m,
    16#20#, x"00000002");

axil_write(aclk, axil_m2s, axil_s2m,
    16#24#, x"00000004");

axil_write(aclk, axil_m2s, axil_s2m,
    16#28#, x"00000006");

axil_write(aclk, axil_m2s, axil_s2m,
    16#2C#, x"00000008");

axil_write(aclk, axil_m2s, axil_s2m,
    16#30#, x"00000009");

axil_write(aclk, axil_m2s, axil_s2m,
    16#34#, x"ABCDEF12");

-- 5. Verification : anciennes valeurs conservees
axil_check(aclk, axil_m2s, axil_s2m,
    16#20#, x"00000001",
    "R-06 FAULT_MODE verrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#24#, x"00000002",
    "R-06 TGT_FRAME verrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#28#, x"00000003",
    "R-06 TGT_WORD verrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#2C#, x"00000005",
    "R-06 TGT_BIT_DLY verrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#30#, x"00000000",
    "R-06 REPEAT verrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#34#, x"12345678",
    "R-06 SEED verrouille", errs);

-- 6. Desarmement
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000000");

axil_check_mask(aclk, axil_m2s, axil_s2m,
    TP_REG_STATUS, x"00000000", x"00000100",
    "R-06 FIJ desarme", errs);

-- 7. Nouvelle configuration apres desarmement
axil_write(aclk, axil_m2s, axil_s2m,
    16#20#, x"00000002");

axil_write(aclk, axil_m2s, axil_s2m,
    16#24#, x"00000004");

axil_write(aclk, axil_m2s, axil_s2m,
    16#28#, x"00000006");

axil_write(aclk, axil_m2s, axil_s2m,
    16#2C#, x"00000008");

axil_write(aclk, axil_m2s, axil_s2m,
    16#30#, x"00000009");

axil_write(aclk, axil_m2s, axil_s2m,
    16#34#, x"ABCDEF12");

-- 8. Verification : nouvelles valeurs acceptees
axil_check(aclk, axil_m2s, axil_s2m,
    16#20#, x"00000002",
    "R-06 FAULT_MODE deverrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#24#, x"00000004",
    "R-06 TGT_FRAME deverrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#28#, x"00000006",
    "R-06 TGT_WORD deverrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#2C#, x"00000008",
    "R-06 TGT_BIT_DLY deverrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#30#, x"00000009",
    "R-06 REPEAT deverrouille", errs);

axil_check(aclk, axil_m2s, axil_s2m,
    16#34#, x"ABCDEF12",
    "R-06 SEED deverrouille", errs);

if G_TEST = 1 then
-- F-01 : Transparence du FIJ desarme
report "=== F-01 : Transparence FIJ desarme ==="
    severity note;

-- Reset du FIJ
aresetn <= '0';

for i in 1 to 10 loop
    wait until rising_edge(aclk);
end loop;

aresetn <= '1';
wait until rising_edge(aclk);

-- Configuration sans armement
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000000");

axil_write(aclk, axil_m2s, axil_s2m,
    16#20#,
    std_logic_vector(to_unsigned(G_FAULT_MODE, 32)));
axil_check(aclk, axil_m2s, axil_s2m,
    16#20#,
    std_logic_vector(to_unsigned(G_FAULT_MODE, 32)),
    "F-01 FAULT_MODE configure", errs);

-- Verification du desarmement
axil_check_mask(aclk, axil_m2s, axil_s2m,
    TP_REG_STATUS, x"00000000", x"00000100",
    "F-01 FIJ desarme", errs);

    -- Configuration des parametres d'injection
axil_write(aclk, axil_m2s, axil_s2m,
    16#24#, x"00000001");

axil_write(aclk, axil_m2s, axil_s2m,
    16#28#, x"00000002");

axil_write(aclk, axil_m2s, axil_s2m,
    16#2C#, x"00000005");

axil_write(aclk, axil_m2s, axil_s2m,
    16#30#, x"00000001");

-- Demarrage du BFM source
src_start <= '1';

-- Attente de la fin de transmission
for i in 1 to 200000 loop
    wait until rising_edge(aclk);
    exit when src_done = '1' and snk_done = '1';
end loop;

-- Verification du timeout
if src_done /= '1' or snk_done /= '1' then
    errs := errs + 1;
    report "F-01 : TIMEOUT" severity error;
end if;

-- Attente des derniers evenements
for i in 1 to 20 loop
    wait until rising_edge(aclk);
end loop;

-- Verification du nombre de trames
if src_frames /= 1000 or snk_frames /= 1000 then
    errs := errs + 1;
    report "F-01 : Nombre de trames incorrect"
        severity error;
end if;

-- Verification du nombre de mots
if snk_words /= 4000 then
    errs := errs + 1;
    report "F-01 : Nombre de mots incorrect"
        severity error;
end if;

-- Verification des donnees et du protocole
errs := errs + snk_errors + mon_bad + mon_proto;

if mon_ok /= 1000 then
    errs := errs + 1;
    report "F-01 : Trames valides incorrectes"
        severity error;
end if;

-- Verification du compteur d'injections
axil_check(aclk, axil_m2s, axil_s2m,
    16#38#, x"00000000",
    "F-01 INJ_CNT", errs);

-- Verification de l'absence d'injection
if evt_alerts /= 0 then
    errs := errs + 1;
    report "F-01 : Injection involontaire"
        severity error;
end if;

-- Verification des evenements FRAME
if evt_frames /= 1000 then
    errs := errs + 1;
    report "F-01 : Nombre FRAME incorrect"
        severity error;
end if;

-- Affichage des resultats
report "F-01 : Mode = " &
    integer'image(G_FAULT_MODE) severity note;

report "F-01 : Trames recues = " &
    integer'image(snk_frames) severity note;

report "F-01 : Differences = " &
    integer'image(snk_errors) severity note;

report "F-01 : ALERT = " &
    integer'image(evt_alerts) severity note;

report "F-01 : FRAME = " &
    integer'image(evt_frames) severity note;
end if;

-- F-02 : Protection de l'armement
report "=== F-02 : Armement interdit ==="
    severity note;

-- Reset du FIJ
aresetn <= '0';

for i in 1 to 10 loop
    wait until rising_edge(aclk);
end loop;

aresetn <= '1';
wait until rising_edge(aclk);

-- Cas A : Armement sans cle
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000020");

axil_check_mask(aclk, axil_m2s, axil_s2m,
    TP_REG_STATUS, x"00000000", x"00000100",
    "F-02 A : Armement sans cle refuse", errs);

-- Cas B : Armement avec une mauvaise cle

axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000000");

axil_write(aclk, axil_m2s, axil_s2m,
    16#40#, x"12345678");

axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000020");

axil_check_mask(aclk, axil_m2s, axil_s2m,
    TP_REG_STATUS, x"00000000", x"00000100",
    "F-02 B : Mauvaise cle refusee", errs);


-- Cas C : Bonne cle apres demande d'armement

axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000000");

axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000020");

axil_write(aclk, axil_m2s, axil_s2m,
    16#40#, x"FA17C0DE");

axil_check_mask(aclk, axil_m2s, axil_s2m,
    TP_REG_STATUS, x"00000000", x"00000100",
    "F-02 C : Cle tardive refusee", errs);

-- Retour a l'etat desarme
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000000");




-- F-03 : Armement autorise
report "=== F-03 : Armement autorise ==="
    severity note;

-- Configuration avant armement
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000000");

axil_write(aclk, axil_m2s, axil_s2m,
    16#20#, x"00000001");

-- Ecriture de la bonne cle
axil_write(aclk, axil_m2s, axil_s2m,
    16#40#, x"FA17C0DE");

-- Demande d'armement
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000020");

-- Verification ARMED = 1
axil_check_mask(aclk, axil_m2s, axil_s2m,
    TP_REG_STATUS, x"00000100", x"00000100",
    "F-03 Armement autorise", errs);

-- Desarmement
axil_write(aclk, axil_m2s, axil_s2m,
    TP_REG_CONTROL, x"00000000");

axil_check_mask(aclk, axil_m2s, axil_s2m,
    TP_REG_STATUS, x"00000000", x"00000100",
    "F-03 Desarmement", errs);

-- F-04 : Injection BITFLIP
if G_TEST = 4 then

    report "=== F-04 : BITFLIP ==="
        severity note;

    -- Reset du FIJ
    aresetn <= '0';

    for i in 1 to 10 loop
        wait until rising_edge(aclk);
    end loop;

    aresetn <= '1';
    wait until rising_edge(aclk);

    -- Configuration du FIJ
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000000");

    -- Mode BITFLIP
    axil_write(aclk, axil_m2s, axil_s2m,
        16#20#, x"00000001");

    -- Trame cible : index 2
    axil_write(aclk, axil_m2s, axil_s2m,
        16#24#, x"00000002");

    -- Mot cible : index 3
    axil_write(aclk, axil_m2s, axil_s2m,
        16#28#, x"00000003");

    -- Bit cible : 5
    axil_write(aclk, axil_m2s, axil_s2m,
        16#2C#, x"00000005");

    -- Injection unique
    axil_write(aclk, axil_m2s, axil_s2m,
        16#30#, x"00000000");

    -- Armement securise
    axil_write(aclk, axil_m2s, axil_s2m,
        16#40#, x"FA17C0DE");

    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000020");

    -- Verification de l'armement
    axil_check_mask(aclk, axil_m2s, axil_s2m,
        TP_REG_STATUS, x"00000100", x"00000100",
        "F-04 FIJ arme", errs);

    -- Demarrage du flux
    src_start <= '1';

    -- Attente de la fin de transmission
    for i in 1 to 200000 loop
        wait until rising_edge(aclk);
        exit when src_done = '1' and snk_done = '1';
    end loop;

    -- Verification du timeout
    if src_done /= '1' or snk_done /= '1' then
        errs := errs + 1;
        report "F-04 : TIMEOUT" severity error;
    end if;

    -- Attente des derniers evenements
    for i in 1 to 20 loop
        wait until rising_edge(aclk);
    end loop;

    -- Verification du nombre de trames
    if src_frames /= 5 or snk_frames /= 5 then
        errs := errs + 1;
        report "F-04 : Nombre de trames incorrect"
            severity error;
    end if;

    -- Verification du nombre de mots
    if snk_words /= 55 then
        errs := errs + 1;
        report "F-04 : Nombre de mots incorrect"
            severity error;
    end if;

    -- Verification des donnees et du protocole
    errs := errs + snk_errors + mon_proto;

    -- Une seule trame doit etre corrompue
    if mon_ok /= 4 or mon_bad /= 1 then
        errs := errs + 1;
        report "F-04 : Corruption inattendue"
            severity error;
    end if;

    -- Verification du compteur d'injections
    axil_check(aclk, axil_m2s, axil_s2m,
        16#38#, x"00000001",
        "F-04 INJ_CNT", errs);

    -- Verification de la derniere injection
    axil_check(aclk, axil_m2s, axil_s2m,
        16#3C#, x"00020305",
        "F-04 LAST_INJ", errs);

    -- Verification de l'evenement ALERT
    if evt_alerts /= 1 then
        errs := errs + 1;
        report "F-04 : Nombre ALERT incorrect"
            severity error;
    end if;

    -- Verification de l'evenement FRAME
    if evt_frames /= 5 then
        errs := errs + 1;
        report "F-04 : Nombre FRAME incorrect"
            severity error;
    end if;

    -- Affichage des resultats
    report "F-04 : Trames recues = " &
        integer'image(snk_frames) severity note;

    report "F-04 : Mots recus = " &
        integer'image(snk_words) severity note;

    report "F-04 : Differences = " &
        integer'image(snk_errors) severity note;

    report "F-04 : Trames valides = " &
        integer'image(mon_ok) severity note;

    report "F-04 : Trames invalides = " &
        integer'image(mon_bad) severity note;

    report "F-04 : Erreurs protocole = " &
        integer'image(mon_proto) severity note;

    report "F-04 : ALERT = " &
        integer'image(evt_alerts) severity note;

    report "F-04 : FRAME = " &
        integer'image(evt_frames) severity note;

end if;


-- F-05 : Injection DROP
if G_TEST = 5 then

    report "=== F-05 : DROP ===" severity note;

    -- Reset du FIJ
    aresetn <= '0';

    for i in 1 to 10 loop
        wait until rising_edge(aclk);
    end loop;

    aresetn <= '1';
    wait until rising_edge(aclk);

    -- Configuration du FIJ
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000000");

    -- Mode DROP
    axil_write(aclk, axil_m2s, axil_s2m,
        16#20#, x"00000002");

    -- Trame cible : index 1
    axil_write(aclk, axil_m2s, axil_s2m,
        16#24#, x"00000001");

    -- Mot cible : index 4
    axil_write(aclk, axil_m2s, axil_s2m,
        16#28#, x"00000004");

    axil_write(aclk, axil_m2s, axil_s2m,
        16#2C#, x"00000000");

    -- Injection unique
    axil_write(aclk, axil_m2s, axil_s2m,
        16#30#, x"00000000");

    -- Armement securise
    axil_write(aclk, axil_m2s, axil_s2m,
        16#40#, x"FA17C0DE");

    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000020");

    axil_check_mask(aclk, axil_m2s, axil_s2m,
        TP_REG_STATUS, x"00000100", x"00000100",
        "F-05 FIJ arme", errs);

    -- Demarrage du flux
    src_start <= '1';

    for i in 1 to 200000 loop
        wait until rising_edge(aclk);
        exit when src_done = '1' and snk_done = '1';
    end loop;

    if src_done /= '1' or snk_done /= '1' then
        errs := errs + 1;
        report "F-05 : TIMEOUT" severity error;
    end if;

    for i in 1 to 20 loop
        wait until rising_edge(aclk);
    end loop;

    -- Verification du nombre de trames
    if src_frames /= 5 or snk_frames /= 5 then
        errs := errs + 1;
        report "F-05 : Nombre de trames incorrect"
            severity error;
    end if;

    -- Un seul mot doit etre supprime
    if snk_words /= 54 then
        errs := errs + 1;
        report "F-05 : Nombre de mots incorrect"
            severity error;
    end if;

    -- Verification des donnees et du protocole
    errs := errs + snk_errors + mon_proto;

    -- Verification des trames
    if mon_ok /= 4 or mon_bad /= 1 then
        errs := errs + 1;
        report "F-05 : Corruption inattendue"
            severity error;
    end if;

    -- Verification des registres
    axil_check(aclk, axil_m2s, axil_s2m,
        16#38#, x"00000001",
        "F-05 INJ_CNT", errs);

    axil_check(aclk, axil_m2s, axil_s2m,
        16#3C#, x"00010400",
        "F-05 LAST_INJ", errs);

    -- Verification des evenements
    if evt_alerts /= 1 then
        errs := errs + 1;
        report "F-05 : Nombre ALERT incorrect"
            severity error;
    end if;

    if evt_frames /= 5 then
        errs := errs + 1;
        report "F-05 : Nombre FRAME incorrect"
            severity error;
    end if;

    -- Affichage des resultats
    report "F-05 : Trames recues = " &
        integer'image(snk_frames) severity note;

    report "F-05 : Mots recus = " &
        integer'image(snk_words) severity note;

    report "F-05 : Differences = " &
        integer'image(snk_errors) severity note;

    report "F-05 : Trames valides = " &
        integer'image(mon_ok) severity note;

    report "F-05 : Trames invalides = " &
        integer'image(mon_bad) severity note;

    report "F-05 : Erreurs protocole = " &
        integer'image(mon_proto) severity note;

    report "F-05 : ALERT = " &
        integer'image(evt_alerts) severity note;

    report "F-05 : FRAME = " &
        integer'image(evt_frames) severity note;

end if;


-- F-06 : Injection DUP
if G_TEST = 6 then

    report "=== F-06 : DUP ===" severity note;

    -- Reset du FIJ
    aresetn <= '0';

    for i in 1 to 10 loop
        wait until rising_edge(aclk);
    end loop;

    aresetn <= '1';
    wait until rising_edge(aclk);

    -- Configuration du FIJ
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000000");

    -- Mode DUP
    axil_write(aclk, axil_m2s, axil_s2m,
        16#20#, x"00000003");

    -- Trame cible : index 1
    axil_write(aclk, axil_m2s, axil_s2m,
        16#24#, x"00000001");

    -- Mot cible : index 4
    axil_write(aclk, axil_m2s, axil_s2m,
        16#28#, x"00000004");

    axil_write(aclk, axil_m2s, axil_s2m,
        16#2C#, x"00000000");

    -- Injection unique
    axil_write(aclk, axil_m2s, axil_s2m,
        16#30#, x"00000000");

    -- Armement securise
    axil_write(aclk, axil_m2s, axil_s2m,
        16#40#, x"FA17C0DE");

    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000020");

    axil_check_mask(aclk, axil_m2s, axil_s2m,
        TP_REG_STATUS, x"00000100", x"00000100",
        "F-06 FIJ arme", errs);

    -- Demarrage du flux
    src_start <= '1';

    for i in 1 to 200000 loop
        wait until rising_edge(aclk);
        exit when src_done = '1' and snk_done = '1';
    end loop;

    if src_done /= '1' or snk_done /= '1' then
        errs := errs + 1;
        report "F-06 : TIMEOUT" severity error;
    end if;

    for i in 1 to 20 loop
        wait until rising_edge(aclk);
    end loop;

    -- Verification du nombre de trames
    if src_frames /= 5 or snk_frames /= 5 then
        errs := errs + 1;
        report "F-06 : Nombre de trames incorrect"
            severity error;
    end if;

    -- Un seul mot doit etre duplique
    if snk_words /= 56 then
        errs := errs + 1;
        report "F-06 : Nombre de mots incorrect"
            severity error;
    end if;

    -- Verification des donnees et du protocole
    errs := errs + snk_errors + mon_proto;

    if mon_ok /= 4 or mon_bad /= 1 then
        errs := errs + 1;
        report "F-06 : Corruption inattendue"
            severity error;
    end if;

    -- Verification des registres
    axil_check(aclk, axil_m2s, axil_s2m,
        16#38#, x"00000001",
        "F-06 INJ_CNT", errs);

    axil_check(aclk, axil_m2s, axil_s2m,
        16#3C#, x"00010400",
        "F-06 LAST_INJ", errs);

    -- Verification des evenements
    if evt_alerts /= 1 then
        errs := errs + 1;
        report "F-06 : Nombre ALERT incorrect"
            severity error;
    end if;

    if evt_frames /= 5 then
        errs := errs + 1;
        report "F-06 : Nombre FRAME incorrect"
            severity error;
    end if;

    -- Affichage des resultats
    report "F-06 : Trames recues = " &
        integer'image(snk_frames) severity note;

    report "F-06 : Mots recus = " &
        integer'image(snk_words) severity note;

    report "F-06 : Differences = " &
        integer'image(snk_errors) severity note;

    report "F-06 : Trames valides = " &
        integer'image(mon_ok) severity note;

    report "F-06 : Trames invalides = " &
        integer'image(mon_bad) severity note;

    report "F-06 : Erreurs protocole = " &
        integer'image(mon_proto) severity note;

    report "F-06 : ALERT = " &
        integer'image(evt_alerts) severity note;

    report "F-06 : FRAME = " &
        integer'image(evt_frames) severity note;

end if;


-- F-07 : Injection DELAY
if G_TEST = 7 then

    report "=== F-07 : DELAY ===" severity note;

    -- Reset du FIJ
    aresetn <= '0';

    for i in 1 to 10 loop
        wait until rising_edge(aclk);
    end loop;

    aresetn <= '1';
    wait until rising_edge(aclk);

    -- Configuration du FIJ
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000000");

    -- Mode DELAY
    axil_write(aclk, axil_m2s, axil_s2m,
        16#20#, x"00000004");

    -- Trame cible : index 1
    axil_write(aclk, axil_m2s, axil_s2m,
        16#24#, x"00000001");

    -- Mot cible : index 4
    axil_write(aclk, axil_m2s, axil_s2m,
        16#28#, x"00000004");

    -- Retard de 10 cycles
    axil_write(aclk, axil_m2s, axil_s2m,
        16#2C#, x"0000000A");

    -- Injection unique
    axil_write(aclk, axil_m2s, axil_s2m,
        16#30#, x"00000000");

    -- Armement securise
    axil_write(aclk, axil_m2s, axil_s2m,
        16#40#, x"FA17C0DE");

    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000020");

    axil_check_mask(aclk, axil_m2s, axil_s2m,
        TP_REG_STATUS, x"00000100", x"00000100",
        "F-07 FIJ arme", errs);

    -- Demarrage du flux
    src_start <= '1';

    for i in 1 to 200000 loop
        wait until rising_edge(aclk);
        exit when src_done = '1' and snk_done = '1';
    end loop;

    if src_done /= '1' or snk_done /= '1' then
        errs := errs + 1;
        report "F-07 : TIMEOUT" severity error;
    end if;

    for i in 1 to 20 loop
        wait until rising_edge(aclk);
    end loop;

    -- Verification du nombre de trames
    if src_frames /= 5 or snk_frames /= 5 then
        errs := errs + 1;
        report "F-07 : Nombre de trames incorrect"
            severity error;
    end if;

    -- Aucun mot ne doit etre modifie ou perdu
    if snk_words /= 55 then
        errs := errs + 1;
        report "F-07 : Nombre de mots incorrect"
            severity error;
    end if;

    errs := errs + snk_errors + mon_proto;

    -- Toutes les trames doivent rester valides
    if mon_ok /= 5 or mon_bad /= 0 then
        errs := errs + 1;
        report "F-07 : Trame invalide"
            severity error;
    end if;

    -- Verification du retard exact
    if delay_cycles /= 10 then
        errs := errs + 1;
        report "F-07 : Retard incorrect"
            severity error;
    end if;

    -- Verification des registres
    axil_check(aclk, axil_m2s, axil_s2m,
        16#38#, x"00000001",
        "F-07 INJ_CNT", errs);

    axil_check(aclk, axil_m2s, axil_s2m,
        16#3C#, x"00010400",
        "F-07 LAST_INJ", errs);

    -- Verification des evenements
    if evt_alerts /= 1 then
        errs := errs + 1;
        report "F-07 : Nombre ALERT incorrect"
            severity error;
    end if;

    if evt_frames /= 5 then
        errs := errs + 1;
        report "F-07 : Nombre FRAME incorrect"
            severity error;
    end if;

    -- Affichage des resultats
    report "F-07 : Trames recues = " &
        integer'image(snk_frames) severity note;

    report "F-07 : Mots recus = " &
        integer'image(snk_words) severity note;

    report "F-07 : Differences = " &
        integer'image(snk_errors) severity note;

    report "F-07 : Trames valides = " &
        integer'image(mon_ok) severity note;

    report "F-07 : Trames invalides = " &
        integer'image(mon_bad) severity note;

    report "F-07 : Erreurs protocole = " &
        integer'image(mon_proto) severity note;

    report "F-07 : Retard mesure = " &
        integer'image(delay_cycles) & " cycles"
        severity note;

    report "F-07 : ALERT = " &
        integer'image(evt_alerts) severity note;

    report "F-07 : FRAME = " &
        integer'image(evt_frames) severity note;

end if;



-- F-08 : Injection MAGIC
if G_TEST = 8 then

    report "=== F-08 : MAGIC ===" severity note;

    -- Reset du FIJ
    aresetn <= '0';

    for i in 1 to 10 loop
        wait until rising_edge(aclk);
    end loop;

    aresetn <= '1';
    wait until rising_edge(aclk);

    -- Configuration du FIJ
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000000");

    -- Mode MAGIC
    axil_write(aclk, axil_m2s, axil_s2m,
        16#20#, x"00000005");

    -- Trame cible : index 2
    axil_write(aclk, axil_m2s, axil_s2m,
        16#24#, x"00000002");

    -- Mot cible : header
    axil_write(aclk, axil_m2s, axil_s2m,
        16#28#, x"00000000");

    axil_write(aclk, axil_m2s, axil_s2m,
        16#2C#, x"00000000");

    -- Injection unique
    axil_write(aclk, axil_m2s, axil_s2m,
        16#30#, x"00000000");

    -- Armement securise
    axil_write(aclk, axil_m2s, axil_s2m,
        16#40#, x"FA17C0DE");

    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000020");

    axil_check_mask(aclk, axil_m2s, axil_s2m,
        TP_REG_STATUS, x"00000100", x"00000100",
        "F-08 FIJ arme", errs);

    -- Demarrage du flux
    src_start <= '1';

    for i in 1 to 200000 loop
        wait until rising_edge(aclk);
        exit when src_done = '1' and snk_done = '1';
    end loop;

    if src_done /= '1' or snk_done /= '1' then
        errs := errs + 1;
        report "F-08 : TIMEOUT" severity error;
    end if;

    for i in 1 to 20 loop
        wait until rising_edge(aclk);
    end loop;

    -- Verification du nombre de trames
    if src_frames /= 5 or snk_frames /= 5 then
        errs := errs + 1;
        report "F-08 : Nombre de trames incorrect"
            severity error;
    end if;

    -- Aucun mot ajoute ou supprime
    if snk_words /= 55 then
        errs := errs + 1;
        report "F-08 : Nombre de mots incorrect"
            severity error;
    end if;

    -- Verification des donnees et du protocole
    errs := errs + snk_errors + mon_proto;

    -- Une seule trame doit etre invalide
    if mon_ok /= 4 or mon_bad /= 1 then
        errs := errs + 1;
        report "F-08 : Corruption inattendue"
            severity error;
    end if;

    -- Verification des registres
    axil_check(aclk, axil_m2s, axil_s2m,
        16#38#, x"00000001",
        "F-08 INJ_CNT", errs);

    axil_check(aclk, axil_m2s, axil_s2m,
        16#3C#, x"00020000",
        "F-08 LAST_INJ", errs);

    -- Verification des evenements
    if evt_alerts /= 1 then
        errs := errs + 1;
        report "F-08 : Nombre ALERT incorrect"
            severity error;
    end if;

    if evt_frames /= 5 then
        errs := errs + 1;
        report "F-08 : Nombre FRAME incorrect"
            severity error;
    end if;

    -- Affichage des resultats
    report "F-08 : Trames recues = " &
        integer'image(snk_frames) severity note;

    report "F-08 : Mots recus = " &
        integer'image(snk_words) severity note;

    report "F-08 : Differences = " &
        integer'image(snk_errors) severity note;

    report "F-08 : Trames valides = " &
        integer'image(mon_ok) severity note;

    report "F-08 : Trames invalides = " &
        integer'image(mon_bad) severity note;

    report "F-08 : Erreurs protocole = " &
        integer'image(mon_proto) severity note;

    report "F-08 : ALERT = " &
        integer'image(evt_alerts) severity note;

    report "F-08 : FRAME = " &
        integer'image(evt_frames) severity note;

end if;





-- F-09 : Injection TRUNCATE
if G_TEST = 9 then

    report "=== F-09 : TRUNCATE ===" severity note;

    -- Reset du FIJ
    aresetn <= '0';

    for i in 1 to 10 loop
        wait until rising_edge(aclk);
    end loop;

    aresetn <= '1';
    wait until rising_edge(aclk);

    -- Configuration du FIJ
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000000");

    -- Mode TRUNCATE
    axil_write(aclk, axil_m2s, axil_s2m,
        16#20#, x"00000006");

    -- Trame cible : index 2
    axil_write(aclk, axil_m2s, axil_s2m,
        16#24#, x"00000002");

    -- Mot cible : index 4
    axil_write(aclk, axil_m2s, axil_s2m,
        16#28#, x"00000004");

    axil_write(aclk, axil_m2s, axil_s2m,
        16#2C#, x"00000000");

    -- Injection unique
    axil_write(aclk, axil_m2s, axil_s2m,
        16#30#, x"00000000");

    -- Armement securise
    axil_write(aclk, axil_m2s, axil_s2m,
        16#40#, x"FA17C0DE");

    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000020");

    axil_check_mask(aclk, axil_m2s, axil_s2m,
        TP_REG_STATUS, x"00000100", x"00000100",
        "F-09 FIJ arme", errs);

    -- Demarrage du flux
    src_start <= '1';

    for i in 1 to 200000 loop
        wait until rising_edge(aclk);
        exit when src_done = '1' and snk_done = '1';
    end loop;

    -- Verification du timeout
    if src_done /= '1' or snk_done /= '1' then
        errs := errs + 1;
        report "F-09 : TIMEOUT" severity error;
    end if;

    for i in 1 to 20 loop
        wait until rising_edge(aclk);
    end loop;

    -- Verification du nombre de trames
    if src_frames /= 5 or snk_frames /= 5 then
        errs := errs + 1;
        report "F-09 : Nombre de trames incorrect"
            severity error;
    end if;

    -- Six mots doivent etre supprimes
    if snk_words /= 49 then
        errs := errs + 1;
        report "F-09 : Nombre de mots incorrect"
            severity error;
    end if;

    -- Verification des donnees, TLAST et protocole
    errs := errs + snk_errors + mon_proto;

    -- Une seule trame doit etre invalide
    if mon_ok /= 4 or mon_bad /= 1 then
        errs := errs + 1;
        report "F-09 : Corruption inattendue"
            severity error;
    end if;

    -- Verification des registres
    axil_check(aclk, axil_m2s, axil_s2m,
        16#38#, x"00000001",
        "F-09 INJ_CNT", errs);

    axil_check(aclk, axil_m2s, axil_s2m,
        16#3C#, x"00020400",
        "F-09 LAST_INJ", errs);

    -- Verification des evenements
    if evt_alerts /= 1 then
        errs := errs + 1;
        report "F-09 : Nombre ALERT incorrect"
            severity error;
    end if;

    if evt_frames /= 5 then
        errs := errs + 1;
        report "F-09 : Nombre FRAME incorrect"
            severity error;
    end if;

    -- Affichage des resultats
    report "F-09 : Trames recues = " &
        integer'image(snk_frames) severity note;

    report "F-09 : Mots recus = " &
        integer'image(snk_words) severity note;

    report "F-09 : Differences = " &
        integer'image(snk_errors) severity note;

    report "F-09 : Trames valides = " &
        integer'image(mon_ok) severity note;

    report "F-09 : Trames invalides = " &
        integer'image(mon_bad) severity note;

    report "F-09 : Erreurs protocole = " &
        integer'image(mon_proto) severity note;

    report "F-09 : ALERT = " &
        integer'image(evt_alerts) severity note;

    report "F-09 : FRAME = " &
        integer'image(evt_frames) severity note;

end if;




-- F-10 : BYPASS
if G_TEST = 10 then

    report "=== F-10 : BYPASS ===" severity note;

    -- Reset du FIJ
    aresetn <= '0';

    for i in 1 to 10 loop
        wait until rising_edge(aclk);
    end loop;

    aresetn <= '1';
    wait until rising_edge(aclk);

    -- Configuration du FIJ
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000000");

    -- Mode BITFLIP
    axil_write(aclk, axil_m2s, axil_s2m,
        16#20#, x"00000001");

    -- Trame cible : index 2
    axil_write(aclk, axil_m2s, axil_s2m,
        16#24#, x"00000002");

    -- Mot cible : index 3
    axil_write(aclk, axil_m2s, axil_s2m,
        16#28#, x"00000003");

    -- Bit cible : 5
    axil_write(aclk, axil_m2s, axil_s2m,
        16#2C#, x"00000005");

    -- Injection unique
    axil_write(aclk, axil_m2s, axil_s2m,
        16#30#, x"00000000");

    -- Cle d'armement
    axil_write(aclk, axil_m2s, axil_s2m,
        16#40#, x"FA17C0DE");

    -- Armement du FIJ
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000020");

    axil_check_mask(aclk, axil_m2s, axil_s2m,
        TP_REG_STATUS, x"00000100", x"00000100",
        "F-10 FIJ arme", errs);

    -- Activation BYPASS : bit 3
    -- ARM reste actif : bit 5
    axil_write(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000028");

    axil_check(aclk, axil_m2s, axil_s2m,
        TP_REG_CONTROL, x"00000028",
        "F-10 ARM et BYPASS actifs", errs);

    -- Verification que le FIJ reste arme
    axil_check_mask(aclk, axil_m2s, axil_s2m,
        TP_REG_STATUS, x"00000100", x"00000100",
        "F-10 FIJ toujours arme", errs);

    -- Demarrage du flux
    src_start <= '1';

    for i in 1 to 200000 loop
        wait until rising_edge(aclk);
        exit when src_done = '1' and snk_done = '1';
    end loop;

    if src_done /= '1' or snk_done /= '1' then
        errs := errs + 1;
        report "F-10 : TIMEOUT" severity error;
    end if;

    for i in 1 to 20 loop
        wait until rising_edge(aclk);
    end loop;

    -- Toutes les trames doivent etre transmises
    if src_frames /= 5 or snk_frames /= 5 then
        errs := errs + 1;
        report "F-10 : Nombre de trames incorrect"
            severity error;
    end if;

    if snk_words /= 55 then
        errs := errs + 1;
        report "F-10 : Nombre de mots incorrect"
            severity error;
    end if;

    -- Aucune modification des donnees
    errs := errs + snk_errors + mon_proto;

    if mon_ok /= 5 or mon_bad /= 0 then
        errs := errs + 1;
        report "F-10 : Trame invalide"
            severity error;
    end if;

    -- Aucune injection autorisee
    axil_check(aclk, axil_m2s, axil_s2m,
        16#38#, x"00000000",
        "F-10 INJ_CNT", errs);

    axil_check(aclk, axil_m2s, axil_s2m,
        16#3C#, x"00000000",
        "F-10 LAST_INJ", errs);

    -- Aucun evenement ALERT
    if evt_alerts /= 0 then
        errs := errs + 1;
        report "F-10 : Injection malgre BYPASS"
            severity error;
    end if;

    if evt_frames /= 5 then
        errs := errs + 1;
        report "F-10 : Nombre FRAME incorrect"
            severity error;
    end if;

    -- Affichage des resultats
    report "F-10 : Trames recues = " &
        integer'image(snk_frames) severity note;

    report "F-10 : Mots recus = " &
        integer'image(snk_words) severity note;

    report "F-10 : Differences = " &
        integer'image(snk_errors) severity note;

    report "F-10 : Trames valides = " &
        integer'image(mon_ok) severity note;

    report "F-10 : Trames invalides = " &
        integer'image(mon_bad) severity note;

    report "F-10 : Erreurs protocole = " &
        integer'image(mon_proto) severity note;

    report "F-10 : ALERT = " &
        integer'image(evt_alerts) severity note;

    report "F-10 : FRAME = " &
        integer'image(evt_frames) severity note;

end if;


    -- Verdict
    if errs = 0 then
        report "RESULTAT : PASS" severity note;
    else
        report "RESULTAT : FAIL ("
            & integer'image(errs)
            & " erreur(s))" severity error;
    end if;

    running <= false;
    wait for 5 * T_CLK;
    std.env.stop;
    wait;

end process;

end architecture tb;
