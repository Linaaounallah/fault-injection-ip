-------------------------------------------------------------------------------
-- TP-SecureNode -- Projet fil rouge SoC IoT securise (ZedBoard Zynq-7000)
-- Fichier      : tp_axil_core.vhd
-- Role         : esclave AXI4-Lite VALIDE implementant le contrat de
--                registres commun (CdC Partie I.5) + un port simple vers
--                l'espace de registres specifique du module (offset >= 0x20).
-- Norme        : VHDL-93/2002 (synthetisable)
--
-- Carte commune :
--   0x00 CONTROL  R/W  b0 START (auto-efface, lu 0), b1 SOFT_RESET (auto-
--                      efface, lu 0), b2 IRQ_EN, b3 BYPASS, b4 ENABLE,
--                      b5..b31 libres pour le module (lus/ecrits tels quels)
--   0x04 STATUS   R    b0 BUSY, b1 DONE (collant), b2 ERROR (collant),
--                      b3 IRQ_PENDING, b15..b8 status_spec_i
--   0x08 IRQ_ACK  W1C  ecrire 1 efface b1 DONE / b2 ERROR / b3 IRQ_PENDING
--   0x0C ID       R    0x5450 & G_MODULE_ID & G_VERSION
--   0x10 SCRATCH  R/W  registre libre (test d'acces)
--   0x14..0x1C    -    reserves : lecture 0, ecriture ignoree
--   >= 0x20       -    transmis au module via usr_*
-- Toute reponse est OKAY.
--
-- Port utilisateur (meme cycle que la poignee de main AXI) :
--   usr_wr_o   = 1 pendant 1 cycle : ecrire usr_wdata_o a l'adresse usr_waddr_o
--   usr_rd_o   = 1 pendant 1 cycle : lecture de usr_raddr_o ; le module doit
--                presenter usr_rdata_i COMBINATOIREMENT en fonction de
--                usr_raddr_o (usr_rd_o sert aux effets de bord : depiler FIFO)
--   Adresses non utilisees par le module : renvoyer 0 sur usr_rdata_i.
--
-- Semantique : START efface DONE. IRQ_PENDING est leve par done_set_i ou
-- error_set_i. irq_o = IRQ_PENDING and IRQ_EN (niveau haut).
-- SOFT_RESET efface DONE, ERROR, IRQ_PENDING ; les bits de configuration de
-- CONTROL sont conserves. soft_reset_o doit reinitialiser l'etat du module.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.tp_pkg.all;

entity tp_axil_core is
  generic (
    G_MODULE_ID : natural range 0 to 255 := 0;
    G_VERSION   : natural range 0 to 255 := 1;
    G_ADDR_W    : natural := TP_AXIL_ADDR_W
  );
  port (
    aclk          : in  std_logic;
    aresetn       : in  std_logic;
    -- AXI4-Lite esclave
    s_axi_awaddr  : in  std_logic_vector(G_ADDR_W-1 downto 0);
    s_axi_awprot  : in  std_logic_vector(2 downto 0);
    s_axi_awvalid : in  std_logic;
    s_axi_awready : out std_logic;
    s_axi_wdata   : in  std_logic_vector(31 downto 0);
    s_axi_wstrb   : in  std_logic_vector(3 downto 0);
    s_axi_wvalid  : in  std_logic;
    s_axi_wready  : out std_logic;
    s_axi_bresp   : out std_logic_vector(1 downto 0);
    s_axi_bvalid  : out std_logic;
    s_axi_bready  : in  std_logic;
    s_axi_araddr  : in  std_logic_vector(G_ADDR_W-1 downto 0);
    s_axi_arprot  : in  std_logic_vector(2 downto 0);
    s_axi_arvalid : in  std_logic;
    s_axi_arready : out std_logic;
    s_axi_rdata   : out std_logic_vector(31 downto 0);
    s_axi_rresp   : out std_logic_vector(1 downto 0);
    s_axi_rvalid  : out std_logic;
    s_axi_rready  : in  std_logic;
    -- Commande commune
    ctrl_o        : out std_logic_vector(31 downto 0);  -- CONTROL (b0,b1 = 0)
    start_o       : out std_logic;                      -- impulsion 1 cycle
    soft_reset_o  : out std_logic;                      -- impulsion 1 cycle
    -- Etat commun
    busy_i        : in  std_logic;
    done_set_i    : in  std_logic;                      -- impulsion : leve DONE
    error_set_i   : in  std_logic;                      -- impulsion : leve ERROR
    status_spec_i : in  std_logic_vector(7 downto 0);   -- STATUS[15:8]
    irq_o         : out std_logic;
    -- Espace de registres specifique (offset >= 0x20)
    usr_wr_o      : out std_logic;
    usr_waddr_o   : out std_logic_vector(G_ADDR_W-1 downto 0);
    usr_wdata_o   : out std_logic_vector(31 downto 0);
    usr_wstrb_o   : out std_logic_vector(3 downto 0);
    usr_rd_o      : out std_logic;
    usr_raddr_o   : out std_logic_vector(G_ADDR_W-1 downto 0);
    usr_rdata_i   : in  std_logic_vector(31 downto 0)
  );
end entity tp_axil_core;

architecture rtl of tp_axil_core is

  signal awready_r : std_logic := '0';
  signal bvalid_r  : std_logic := '0';
  signal arready_r : std_logic := '0';
  signal rvalid_r  : std_logic := '0';
  signal rdata_r   : std_logic_vector(31 downto 0) := (others => '0');

  signal ctrl_r    : std_logic_vector(31 downto 0) := (others => '0');
  signal scratch_r : std_logic_vector(31 downto 0) := (others => '0');
  signal done_r    : std_logic := '0';
  signal error_r   : std_logic := '0';
  signal pend_r    : std_logic := '0';
  signal start_r   : std_logic := '0';
  signal sreset_r  : std_logic := '0';

  signal wr_hs     : std_logic;  -- poignee de main ecriture (AW et W) ce cycle
  signal rd_hs     : std_logic;  -- poignee de main lecture (AR) ce cycle
  signal waddr_int : natural range 0 to 2**G_ADDR_W-1;
  signal raddr_int : natural range 0 to 2**G_ADDR_W-1;
  signal w_is_usr  : std_logic;
  signal r_is_usr  : std_logic;

  -- Applique WSTRB octet par octet
  function apply_strb(old_v : std_logic_vector(31 downto 0);
                      new_v : std_logic_vector(31 downto 0);
                      strb  : std_logic_vector(3 downto 0)) return std_logic_vector is
    variable r : std_logic_vector(31 downto 0);
  begin
    r := old_v;
    for i in 0 to 3 loop
      if strb(i) = '1' then
        r(8*i+7 downto 8*i) := new_v(8*i+7 downto 8*i);
      end if;
    end loop;
    return r;
  end function;

begin

  -- La poignee de main a lieu au cycle ou awready_r = 1 (AWVALID et WVALID
  -- sont maintenus par le maitre jusqu'a READY, donc donnees stables).
  wr_hs     <= awready_r;
  rd_hs     <= arready_r;
  waddr_int <= to_integer(unsigned(s_axi_awaddr));
  raddr_int <= to_integer(unsigned(s_axi_araddr));
  w_is_usr  <= '1' when waddr_int >= TP_REG_USER else '0';
  r_is_usr  <= '1' when raddr_int >= TP_REG_USER else '0';

  s_axi_awready <= awready_r;
  s_axi_wready  <= awready_r;
  s_axi_bvalid  <= bvalid_r;
  s_axi_bresp   <= "00";
  s_axi_arready <= arready_r;
  s_axi_rvalid  <= rvalid_r;
  s_axi_rdata   <= rdata_r;
  s_axi_rresp   <= "00";

  usr_wr_o    <= wr_hs and w_is_usr;
  usr_waddr_o <= s_axi_awaddr;
  usr_wdata_o <= s_axi_wdata;
  usr_wstrb_o <= s_axi_wstrb;
  usr_rd_o    <= rd_hs and r_is_usr;
  usr_raddr_o <= s_axi_araddr;

  ctrl_o       <= ctrl_r(31 downto 2) & "00";
  start_o      <= start_r;
  soft_reset_o <= sreset_r;
  irq_o        <= pend_r and ctrl_r(TP_CTRL_IRQ_EN);

  ---------------------------------------------------------------------------
  -- Canal ecriture : AW+W acceptes ensemble, puis reponse B
  ---------------------------------------------------------------------------
  p_write : process (aclk)
    variable ack : std_logic_vector(31 downto 0);
  begin
    if rising_edge(aclk) then
      if aresetn = '0' then
        awready_r <= '0';
        bvalid_r  <= '0';
        ctrl_r    <= (others => '0');
        scratch_r <= (others => '0');
        done_r    <= '0';
        error_r   <= '0';
        pend_r    <= '0';
        start_r   <= '0';
        sreset_r  <= '0';
      else
        awready_r <= '0';
        start_r   <= '0';
        sreset_r  <= '0';

        if bvalid_r = '1' and s_axi_bready = '1' then
          bvalid_r <= '0';
        end if;

        if awready_r = '1' then
          -- poignee de main en cours : reponse au cycle suivant
          bvalid_r <= '1';
        elsif bvalid_r = '0' and s_axi_awvalid = '1' and s_axi_wvalid = '1' then
          awready_r <= '1';
        end if;

        -- Evenements materiels (prioritaires sur l'acquittement logiciel)
        ack := (others => '0');
        if wr_hs = '1' then
          case waddr_int is
            when TP_REG_CONTROL =>
              ctrl_r <= apply_strb(ctrl_r, s_axi_wdata, s_axi_wstrb);
              ctrl_r(TP_CTRL_START)      <= '0';
              ctrl_r(TP_CTRL_SOFT_RESET) <= '0';
              if s_axi_wstrb(0) = '1' then
                start_r  <= s_axi_wdata(TP_CTRL_START);
                sreset_r <= s_axi_wdata(TP_CTRL_SOFT_RESET);
              end if;
            when TP_REG_IRQ_ACK =>
              if s_axi_wstrb(0) = '1' then
                ack := s_axi_wdata;
              end if;
            when TP_REG_SCRATCH =>
              scratch_r <= apply_strb(scratch_r, s_axi_wdata, s_axi_wstrb);
            when others =>
              null;  -- ID, STATUS, reserves : ecriture ignoree
          end case;
        end if;

        -- DONE : efface par START, SOFT_RESET ou W1C ; leve par done_set_i
        if done_set_i = '1' then
          done_r <= '1';
        elsif ack(TP_STS_DONE) = '1' or start_r = '1' or sreset_r = '1' then
          done_r <= '0';
        end if;
        -- ERROR
        if error_set_i = '1' then
          error_r <= '1';
        elsif ack(TP_STS_ERROR) = '1' or sreset_r = '1' then
          error_r <= '0';
        end if;
        -- IRQ_PENDING
        if done_set_i = '1' or error_set_i = '1' then
          pend_r <= '1';
        elsif ack(TP_STS_IRQ_PENDING) = '1' or sreset_r = '1' then
          pend_r <= '0';
        end if;
      end if;
    end if;
  end process;

  ---------------------------------------------------------------------------
  -- Canal lecture : AR accepte, donnee registree, puis R
  ---------------------------------------------------------------------------
  p_read : process (aclk)
  begin
    if rising_edge(aclk) then
      if aresetn = '0' then
        arready_r <= '0';
        rvalid_r  <= '0';
        rdata_r   <= (others => '0');
      else
        arready_r <= '0';
        if rvalid_r = '1' and s_axi_rready = '1' then
          rvalid_r <= '0';
        end if;

        if arready_r = '1' then
          rvalid_r <= '1';
          if r_is_usr = '1' then
            rdata_r <= usr_rdata_i;
          else
            rdata_r <= (others => '0');
            case raddr_int is
              when TP_REG_CONTROL =>
                rdata_r <= ctrl_r(31 downto 2) & "00";
              when TP_REG_STATUS =>
                rdata_r(TP_STS_BUSY)        <= busy_i;
                rdata_r(TP_STS_DONE)        <= done_r;
                rdata_r(TP_STS_ERROR)       <= error_r;
                rdata_r(TP_STS_IRQ_PENDING) <= pend_r;
                rdata_r(15 downto 8)        <= status_spec_i;
              when TP_REG_ID =>
                rdata_r <= tp_id_value(G_MODULE_ID, G_VERSION);
              when TP_REG_SCRATCH =>
                rdata_r <= scratch_r;
              when others =>
                null;  -- IRQ_ACK et reserves : lus 0
            end case;
          end if;
        elsif rvalid_r = '0' and s_axi_arvalid = '1' then
          arready_r <= '1';
        end if;
      end if;
    end if;
  end process;

end architecture rtl;
