-------------------------------------------------------------------------------
-- TP-SecureNode / equipe 10 / FIJ
-- Correction timing : modulo RANDOM sequentiel (9 cycles) + PLAN_SEND.
-- Interfaces et registres du contrat conserves.
-- Candidat a valider par simulation et implementation Vivado.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
library work;
use work.tp_pkg.all;

entity tp_10_fij is
  port (
    aclk          : in  std_logic;
    aresetn       : in  std_logic;
    s_axi_awaddr  : in  std_logic_vector(15 downto 0);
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
    s_axi_araddr  : in  std_logic_vector(15 downto 0);
    s_axi_arprot  : in  std_logic_vector(2 downto 0);
    s_axi_arvalid : in  std_logic;
    s_axi_arready : out std_logic;
    s_axi_rdata   : out std_logic_vector(31 downto 0);
    s_axi_rresp   : out std_logic_vector(1 downto 0);
    s_axi_rvalid  : out std_logic;
    s_axi_rready  : in  std_logic;
    irq           : out std_logic;
    evt_o         : out std_logic_vector(3 downto 0);
    s_axis_tdata  : in  std_logic_vector(31 downto 0);
    s_axis_tlast  : in  std_logic;
    s_axis_tvalid : in  std_logic;
    s_axis_tready : out std_logic;
    m_axis_tdata  : out std_logic_vector(31 downto 0);
    m_axis_tlast  : out std_logic;
    m_axis_tvalid : out std_logic;
    m_axis_tready : in  std_logic
  );
  attribute X_INTERFACE_INFO : string;
  attribute X_INTERFACE_PARAMETER : string;
  attribute X_INTERFACE_INFO of aclk : signal is "xilinx.com:signal:clock:1.0 aclk CLK";
  attribute X_INTERFACE_PARAMETER of aclk : signal is "XIL_INTERFACENAME aclk, ASSOCIATED_BUSIF s_axi:s_axis:m_axis, ASSOCIATED_RESET aresetn";
  attribute X_INTERFACE_INFO of aresetn : signal is "xilinx.com:signal:reset:1.0 aresetn RST";
  attribute X_INTERFACE_PARAMETER of aresetn : signal is "XIL_INTERFACENAME aresetn, POLARITY ACTIVE_LOW";
  attribute X_INTERFACE_INFO of irq : signal is "xilinx.com:signal:interrupt:1.0 irq INTERRUPT";
  attribute X_INTERFACE_PARAMETER of irq : signal is "XIL_INTERFACENAME irq, SENSITIVITY LEVEL_HIGH";
  attribute X_INTERFACE_INFO of s_axi_awaddr : signal is "xilinx.com:interface:aximm:1.0 s_axi AWADDR";
  attribute X_INTERFACE_INFO of s_axi_awprot : signal is "xilinx.com:interface:aximm:1.0 s_axi AWPROT";
  attribute X_INTERFACE_INFO of s_axi_awvalid : signal is "xilinx.com:interface:aximm:1.0 s_axi AWVALID";
  attribute X_INTERFACE_INFO of s_axi_awready : signal is "xilinx.com:interface:aximm:1.0 s_axi AWREADY";
  attribute X_INTERFACE_INFO of s_axi_wdata : signal is "xilinx.com:interface:aximm:1.0 s_axi WDATA";
  attribute X_INTERFACE_INFO of s_axi_wstrb : signal is "xilinx.com:interface:aximm:1.0 s_axi WSTRB";
  attribute X_INTERFACE_INFO of s_axi_wvalid : signal is "xilinx.com:interface:aximm:1.0 s_axi WVALID";
  attribute X_INTERFACE_INFO of s_axi_wready : signal is "xilinx.com:interface:aximm:1.0 s_axi WREADY";
  attribute X_INTERFACE_INFO of s_axi_bresp : signal is "xilinx.com:interface:aximm:1.0 s_axi BRESP";
  attribute X_INTERFACE_INFO of s_axi_bvalid : signal is "xilinx.com:interface:aximm:1.0 s_axi BVALID";
  attribute X_INTERFACE_INFO of s_axi_bready : signal is "xilinx.com:interface:aximm:1.0 s_axi BREADY";
  attribute X_INTERFACE_INFO of s_axi_araddr : signal is "xilinx.com:interface:aximm:1.0 s_axi ARADDR";
  attribute X_INTERFACE_INFO of s_axi_arprot : signal is "xilinx.com:interface:aximm:1.0 s_axi ARPROT";
  attribute X_INTERFACE_INFO of s_axi_arvalid : signal is "xilinx.com:interface:aximm:1.0 s_axi ARVALID";
  attribute X_INTERFACE_INFO of s_axi_arready : signal is "xilinx.com:interface:aximm:1.0 s_axi ARREADY";
  attribute X_INTERFACE_INFO of s_axi_rdata : signal is "xilinx.com:interface:aximm:1.0 s_axi RDATA";
  attribute X_INTERFACE_INFO of s_axi_rresp : signal is "xilinx.com:interface:aximm:1.0 s_axi RRESP";
  attribute X_INTERFACE_INFO of s_axi_rvalid : signal is "xilinx.com:interface:aximm:1.0 s_axi RVALID";
  attribute X_INTERFACE_INFO of s_axi_rready : signal is "xilinx.com:interface:aximm:1.0 s_axi RREADY";
  attribute X_INTERFACE_PARAMETER of s_axi_awaddr : signal is "XIL_INTERFACENAME s_axi, PROTOCOL AXI4LITE, DATA_WIDTH 32, ADDR_WIDTH 16";
  attribute X_INTERFACE_INFO of s_axis_tdata : signal is "xilinx.com:interface:axis:1.0 s_axis TDATA";
  attribute X_INTERFACE_INFO of s_axis_tlast : signal is "xilinx.com:interface:axis:1.0 s_axis TLAST";
  attribute X_INTERFACE_INFO of s_axis_tvalid : signal is "xilinx.com:interface:axis:1.0 s_axis TVALID";
  attribute X_INTERFACE_INFO of s_axis_tready : signal is "xilinx.com:interface:axis:1.0 s_axis TREADY";
  attribute X_INTERFACE_PARAMETER of s_axis_tdata : signal is "XIL_INTERFACENAME s_axis, TDATA_NUM_BYTES 4, HAS_TLAST 1, HAS_TREADY 1, HAS_TKEEP 0, HAS_TSTRB 0, TUSER_WIDTH 0, TID_WIDTH 0, TDEST_WIDTH 0";
  attribute X_INTERFACE_INFO of m_axis_tdata : signal is "xilinx.com:interface:axis:1.0 m_axis TDATA";
  attribute X_INTERFACE_INFO of m_axis_tlast : signal is "xilinx.com:interface:axis:1.0 m_axis TLAST";
  attribute X_INTERFACE_INFO of m_axis_tvalid : signal is "xilinx.com:interface:axis:1.0 m_axis TVALID";
  attribute X_INTERFACE_INFO of m_axis_tready : signal is "xilinx.com:interface:axis:1.0 m_axis TREADY";
  attribute X_INTERFACE_PARAMETER of m_axis_tdata : signal is "XIL_INTERFACENAME m_axis, TDATA_NUM_BYTES 4, HAS_TLAST 1, HAS_TREADY 1, HAS_TKEEP 0, HAS_TSTRB 0, TUSER_WIDTH 0, TID_WIDTH 0, TDEST_WIDTH 0";
end entity tp_10_fij;

architecture rtl of tp_10_fij is
  -- 1. Configuration et interface du coeur AXI4-Lite
  constant C_REG_FAULT_MODE  : std_logic_vector(15 downto 0) := x"0020";
  constant C_REG_TGT_FRAME   : std_logic_vector(15 downto 0) := x"0024";
  constant C_REG_TGT_WORD    : std_logic_vector(15 downto 0) := x"0028";
  constant C_REG_TGT_BIT_DLY : std_logic_vector(15 downto 0) := x"002C";
  constant C_REG_REPEAT      : std_logic_vector(15 downto 0) := x"0030";
  constant C_REG_SEED        : std_logic_vector(15 downto 0) := x"0034";
  constant C_REG_INJ_CNT     : std_logic_vector(15 downto 0) := x"0038";
  constant C_REG_LAST_INJ    : std_logic_vector(15 downto 0) := x"003C";
  constant C_REG_ARM_KEY     : std_logic_vector(15 downto 0) := x"0040";
  constant C_ARM_KEY : std_logic_vector(31 downto 0) := x"FA17C0DE";
  constant C_MAX_WORDS : natural := 259;
  signal ctrl, usr_wdata, usr_rdata : std_logic_vector(31 downto 0);
  signal usr_waddr, usr_raddr : std_logic_vector(15 downto 0);
  signal usr_wstrb : std_logic_vector(3 downto 0);
  signal usr_wr, soft_reset : std_logic;
  signal status_spec : std_logic_vector(7 downto 0);
  signal fault_mode_r : std_logic_vector(2 downto 0);
  signal tgt_frame_r, seed_r : std_logic_vector(31 downto 0);
  signal tgt_word_r : std_logic_vector(8 downto 0);
  signal tgt_bit_dly_r, repeat_r : std_logic_vector(15 downto 0);
  signal inj_cnt_r, error_cnt_r : unsigned(31 downto 0);
  -- Conserver le compteur interne I.6 (aucun offset libre attribue).
  attribute keep : string;
  attribute keep of error_cnt_r : signal is "true";
  signal last_inj_r : std_logic_vector(31 downto 0);
  signal armed_r, key_ok_r, arm_prev_r, arm_accept : std_logic;
  signal busy_s, permit_s, ready_s : std_logic;
  signal evt_r : std_logic_vector(3 downto 0);
  signal done_set_s, error_set_s : std_logic;

  -- 2. Memoire de trame : lecture et ecriture synchrones.
  -- Une trame trop longue est retransmise par blocs, sans inventer TLAST.
  type frame_mem_t is array (0 to C_MAX_WORDS-1) of std_logic_vector(31 downto 0);
  signal mem : frame_mem_t;
  -- Le modulo RANDOM est calcule bit par bit sur 9 cycles.
  type state_t is (CAPTURE, CALC_MOD, PLAN_SEND, SEND_FRAME);
  signal state_r : state_t;
  -- Registres intermediaires entre la capture, le modulo et le plan d'envoi.
  signal pending_mode_r : natural range 0 to 6;
  signal pending_word_r : natural range 0 to 511;
  signal mod_dividend_r, mod_divisor_r, mod_remainder_r : unsigned(8 downto 0);
  signal mod_step_r : natural range 0 to 8;
  signal wr_index_r : natural range 0 to C_MAX_WORDS-1;
  signal stored_count_r : natural range 1 to C_MAX_WORDS;
  signal send_index_r : natural range 0 to C_MAX_WORDS+1;
  signal send_count_r : natural range 1 to C_MAX_WORDS+1;
  signal final_chunk_r, continuation_r : std_logic;
  signal header_bad_r : std_logic;
  signal expected_last_r : natural range 0 to 258;
  signal xor_r : std_logic_vector(31 downto 0);
  signal seq_r : std_logic_vector(15 downto 0);
  -- 3. Ciblage. Le compte a rebours porte sur les debuts de trames.
  signal countdown_r : unsigned(31 downto 0);
  signal schedule_r, selected_r : std_logic;
  signal lfsr_r, random_sample_r : unsigned(31 downto 0);
  signal random_frame_r : std_logic;
  signal plan_mode_r : natural range 0 to 6;
  signal plan_word_r : natural range 0 to 258;
  signal plan_bit_r : natural range 0 to 31;
  signal delay_left_r : unsigned(15 downto 0);
  signal delay_started_r, committed_r, suppress_r : std_logic;
  signal frame_injected_r : std_logic;
  -- 4. Sortie enregistree : conserve les signaux sous contre-pression.
  signal out_data_r : std_logic_vector(31 downto 0);
  signal out_valid_r, out_last_r, out_inj_r : std_logic;

  -- LFSR 32 bits, polynome x^32+x^22+x^2+x+1 (choix equipe).
  function lfsr_next(v : unsigned(31 downto 0)) return unsigned is
  begin
    return v(30 downto 0) & (v(31) xor v(21) xor v(1) xor v(0));
  end function;
  function merge_bytes(old_v, new_v : std_logic_vector(31 downto 0);
                       strb : std_logic_vector(3 downto 0)) return std_logic_vector is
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
  u_core : entity work.tp_axil_core
    generic map (G_MODULE_ID => 10, G_VERSION => 1)
    port map (
      aclk => aclk,
      aresetn => aresetn,
      s_axi_awaddr => s_axi_awaddr,
      s_axi_awprot => s_axi_awprot,
      s_axi_awvalid => s_axi_awvalid,
      s_axi_awready => s_axi_awready,
      s_axi_wdata => s_axi_wdata,
      s_axi_wstrb => s_axi_wstrb,
      s_axi_wvalid => s_axi_wvalid,
      s_axi_wready => s_axi_wready,
      s_axi_bresp => s_axi_bresp,
      s_axi_bvalid => s_axi_bvalid,
      s_axi_bready => s_axi_bready,
      s_axi_araddr => s_axi_araddr,
      s_axi_arprot => s_axi_arprot,
      s_axi_arvalid => s_axi_arvalid,
      s_axi_arready => s_axi_arready,
      s_axi_rdata => s_axi_rdata,
      s_axi_rresp => s_axi_rresp,
      s_axi_rvalid => s_axi_rvalid,
      s_axi_rready => s_axi_rready,
      ctrl_o => ctrl,
      start_o => open,
      soft_reset_o => soft_reset,
      busy_i => busy_s,
      done_set_i => done_set_s,
      error_set_i => error_set_s,
      status_spec_i => status_spec,
      irq_o => irq,
      usr_wr_o => usr_wr,
      usr_waddr_o => usr_waddr,
      usr_wdata_o => usr_wdata,
      usr_wstrb_o => usr_wstrb,
      usr_rd_o => open,
      usr_raddr_o => usr_raddr,
      usr_rdata_i => usr_rdata
    );

  status_spec <= (0 => armed_r, others => '0');
  arm_accept <= '1' when ctrl(5) = '1' and arm_prev_r = '0'
                         and key_ok_r = '1' and soft_reset = '0' else '0';
  permit_s <= armed_r and ctrl(5) and not ctrl(3) and not soft_reset;
  ready_s <= '1' when state_r = CAPTURE and arm_accept = '0'
                       and soft_reset = '0' and aresetn = '1' else '0';
  s_axis_tready <= ready_s;
  m_axis_tvalid <= out_valid_r;
  m_axis_tdata <= out_data_r;
  m_axis_tlast <= out_last_r;
  evt_o <= evt_r;
  -- Masquage pendant SOFT_RESET : le coeur donne priorite aux evenements.
  done_set_s <= evt_r(2) and not soft_reset;
  error_set_s <= evt_r(1) and not soft_reset;
  busy_s <= '1' when selected_r = '1' or
                    ((state_r = CALC_MOD or state_r = PLAN_SEND) and pending_mode_r /= 0) or
                    (state_r = SEND_FRAME and plan_mode_r /= 0) else '0';

  -- 5. Registres R/W (WSTRB par octet, configuration figee si arme).
  p_registers : process(aclk)
    variable v : std_logic_vector(31 downto 0);
  begin
    if rising_edge(aclk) then
      if aresetn = '0' then
        fault_mode_r <= (others => '0'); tgt_frame_r <= (others => '0');
        tgt_word_r <= (others => '0'); tgt_bit_dly_r <= (others => '0');
        repeat_r <= (others => '0'); seed_r <= (others => '0');
      elsif usr_wr = '1' and armed_r = '0' and arm_accept = '0' and soft_reset = '0' then
        case usr_waddr is
          when C_REG_FAULT_MODE =>
            if usr_wstrb(0) = '1' then fault_mode_r <= usr_wdata(2 downto 0); end if;
          when C_REG_TGT_FRAME =>
            tgt_frame_r <= merge_bytes(tgt_frame_r, usr_wdata, usr_wstrb);
          when C_REG_TGT_WORD =>
            v := merge_bytes((31 downto 9 => '0') & tgt_word_r, usr_wdata, usr_wstrb);
            tgt_word_r <= v(8 downto 0);
          when C_REG_TGT_BIT_DLY =>
            v := merge_bytes(x"0000" & tgt_bit_dly_r, usr_wdata, usr_wstrb);
            tgt_bit_dly_r <= v(15 downto 0);
          when C_REG_REPEAT =>
            v := merge_bytes(x"0000" & repeat_r, usr_wdata, usr_wstrb);
            repeat_r <= v(15 downto 0);
          when C_REG_SEED =>
            seed_r <= merge_bytes(seed_r, usr_wdata, usr_wstrb);
          when others => null;
        end case;
      end if;
    end if;
  end process;

  with usr_raddr select usr_rdata <=
    (31 downto 3 => '0') & fault_mode_r when C_REG_FAULT_MODE,
    tgt_frame_r when C_REG_TGT_FRAME,
    (31 downto 9 => '0') & tgt_word_r when C_REG_TGT_WORD,
    x"0000" & tgt_bit_dly_r when C_REG_TGT_BIT_DLY,
    x"0000" & repeat_r when C_REG_REPEAT,
    seed_r when C_REG_SEED,
    std_logic_vector(inj_cnt_r) when C_REG_INJ_CNT,
    last_inj_r when C_REG_LAST_INJ,
    (others => '0') when others;

  -- 6. Armement protege : cle complete, valide pour une seule tentative.
  p_armement : process(aclk)
  begin
    if rising_edge(aclk) then
      if aresetn = '0' then
        armed_r <= '0'; key_ok_r <= '0'; arm_prev_r <= '0';
      elsif soft_reset = '1' then
        armed_r <= '0'; key_ok_r <= '0'; arm_prev_r <= ctrl(5);
      else
        arm_prev_r <= ctrl(5);
        if usr_wr = '1' and usr_waddr = C_REG_ARM_KEY then
          if usr_wstrb = "1111" and usr_wdata = C_ARM_KEY and ctrl(5) = '0' and armed_r = '0' then
            key_ok_r <= '1';
          else
            key_ok_r <= '0';
          end if;
        end if;
        if ctrl(5) = '0' then
          armed_r <= '0';
        elsif arm_prev_r = '0' then
          armed_r <= key_ok_r;
          key_ok_r <= '0';
        end if;
      end if;
    end if;
  end process;

  -- 7. Moteur de flux. Aucun chemin combinatoire entre les handshakes.
  -- CAPTURE : memoriser et verifier la trame originale.
  -- CALC_MOD : calcul sequentiel du reste, un bit par cycle.
  -- PLAN_SEND : calcul du nombre de mots a transmettre, a partir des registres.
  -- SEND_FRAME : produire les mots modifies dans un registre de sortie.
  -- La memoire n'est pas remise a zero : seuls les mots valides sont lus.
  p_stream : process(aclk)
    variable mode_v : natural range 0 to 7;
    variable word_v : natural range 0 to 511;
    variable bit_v : natural range 0 to 31;
    variable count_v : natural range 1 to C_MAX_WORDS;
    variable total_v : natural range 1 to C_MAX_WORDS+1;
    variable index_v : natural range 0 to C_MAX_WORDS;
    variable data_v : std_logic_vector(31 downto 0);
    variable length_v : natural range 0 to 65535;
    variable bad_v, selected_v, mark_v, random_v : std_logic;
    variable sample_v : unsigned(31 downto 0);
    -- Un bit de plus pour le reste decale avant la soustraction.
    variable mod_next_v : unsigned(9 downto 0);
  begin
    if rising_edge(aclk) then
      if aresetn = '0' then
        state_r <= CAPTURE; wr_index_r <= 0; stored_count_r <= 1;
        send_index_r <= 0; send_count_r <= 1;
        pending_mode_r <= 0; pending_word_r <= 0;
        mod_dividend_r <= (others => '0');
        mod_divisor_r <= to_unsigned(1, 9);
        mod_remainder_r <= (others => '0'); mod_step_r <= 0;
        final_chunk_r <= '0'; continuation_r <= '0';
        header_bad_r <= '0'; expected_last_r <= 0; xor_r <= (others => '0'); seq_r <= (others => '0');
        countdown_r <= (others => '0'); schedule_r <= '0'; selected_r <= '0';
        lfsr_r <= to_unsigned(1,32); random_sample_r <= to_unsigned(1,32); random_frame_r <= '0';
        plan_mode_r <= 0; plan_word_r <= 0; plan_bit_r <= 0;
        delay_left_r <= (others => '0'); delay_started_r <= '0'; committed_r <= '0';
        suppress_r <= '0'; frame_injected_r <= '0';
        out_data_r <= (others => '0'); out_valid_r <= '0'; out_last_r <= '0'; out_inj_r <= '0';
        inj_cnt_r <= (others => '0'); last_inj_r <= (others => '0');
        error_cnt_r <= (others => '0'); evt_r <= (others => '0');
      else
        evt_r <= (others => '0');

        -- Reinitialisation de la campagne au nouvel armement.
        if arm_accept = '1' then
          countdown_r <= unsigned(tgt_frame_r); schedule_r <= '1'; selected_r <= '0';
          if unsigned(seed_r) = 0 then lfsr_r <= to_unsigned(1,32);
          else lfsr_r <= unsigned(seed_r); end if;
        elsif ctrl(5) = '0' or soft_reset = '1' then
          schedule_r <= '0'; selected_r <= '0';
        end if;

        case state_r is
          when CAPTURE =>
            if ready_s = '1' and s_axis_tvalid = '1' then
              mem(wr_index_r) <= s_axis_tdata;
              count_v := wr_index_r + 1;
              bad_v := header_bad_r;
              selected_v := selected_r;
              sample_v := random_sample_r;
              random_v := random_frame_r;

              if wr_index_r = 0 and continuation_r = '0' then
                -- Debut d'une nouvelle trame : calculer son eligibilite.
                selected_v := '0'; random_v := ctrl(6); sample_v := lfsr_r;
                seq_r <= (others => '0');
                if armed_r = '1' and ctrl(5) = '1' and schedule_r = '1' then
                  if countdown_r = 0 then
                    if ctrl(3) = '0' then selected_v := '1'; end if;
                    if unsigned(repeat_r) = 0 then schedule_r <= '0';
                    else countdown_r <= resize(unsigned(repeat_r),32) - 1; end if;
                    if ctrl(6) = '1' then lfsr_r <= lfsr_next(lfsr_r); end if;
                  else
                    countdown_r <= countdown_r - 1;
                  end if;
                end if;
                selected_r <= selected_v; random_frame_r <= random_v; random_sample_r <= sample_v;
                -- Validation structurelle du flux ORIGINAL.
                bad_v := '0';
                length_v := to_integer(unsigned(s_axis_tdata(15 downto 0)));
                if s_axis_tdata(31 downto 24) /= x"A5" or length_v < 1 or length_v > 256 then
                  bad_v := '1'; expected_last_r <= 0;
                else expected_last_r <= length_v + 2; end if;
                if s_axis_tdata(23 downto 16) /= x"01" and
                   s_axis_tdata(23 downto 16) /= x"02" and
                   s_axis_tdata(23 downto 16) /= x"03" then bad_v := '1'; end if;
                header_bad_r <= bad_v;
                xor_r <= s_axis_tdata;
              elsif continuation_r = '0' then
                if wr_index_r = 1 then seq_r <= s_axis_tdata(15 downto 0); end if;
                if s_axis_tlast = '0' then xor_r <= xor_r xor s_axis_tdata; end if;
              end if;

              if s_axis_tlast = '1' or wr_index_r = C_MAX_WORDS-1 then
                -- Fin de trame ou bloc maximal d'une trame malformee.
                if continuation_r = '0' then
                  if s_axis_tlast = '0' or wr_index_r < 3 or wr_index_r /= expected_last_r
                     or s_axis_tdata /= xor_r then bad_v := '1'; end if;
                  if bad_v = '1' then
                    evt_r(1) <= '1'; error_cnt_r <= error_cnt_r + 1;
                  end if;
                else bad_v := '1'; end if;

                -- Figer la configuration a la fin de la capture.
                mode_v := 0; word_v := 0; bit_v := 0;
                if bad_v = '0' and selected_v = '1' and permit_s = '1' then
                  mode_v := to_integer(unsigned(fault_mode_r));
                  if mode_v = 7 then mode_v := 0; end if;
                  if mode_v = 4 and unsigned(tgt_bit_dly_r) = 0 then mode_v := 0; end if;
                  if mode_v /= 0 and mode_v /= 5 and random_v = '0' then
                    word_v := to_integer(unsigned(tgt_word_r));
                  end if;
                  if mode_v = 1 then
                    if random_v = '1' then bit_v := to_integer(sample_v(13 downto 9));
                    else bit_v := to_integer(unsigned(tgt_bit_dly_r(4 downto 0))); end if;
                  end if;
                end if;

                stored_count_r <= count_v; send_index_r <= 0;
                pending_mode_r <= mode_v; pending_word_r <= word_v;
                plan_bit_r <= bit_v;
                final_chunk_r <= s_axis_tlast;
                delay_left_r <= (others => '0'); delay_started_r <= '0'; committed_r <= '0';
                suppress_r <= '0'; frame_injected_r <= '0';

                if mode_v = 0 then
                  -- Flux transparent : conserver la latence initiale.
                  send_count_r <= count_v;
                  plan_mode_r <= 0; plan_word_r <= 0;
                  state_r <= SEND_FRAME;
                elsif random_v = '1' and mode_v /= 5 then
                  -- Les trames valides ont au moins 4 mots : diviseur non nul.
                  mod_dividend_r <= sample_v(8 downto 0);
                  if mode_v = 6 then
                    mod_divisor_r <= to_unsigned(count_v-1, 9);
                  else
                    mod_divisor_r <= to_unsigned(count_v, 9);
                  end if;
                  mod_remainder_r <= (others => '0'); mod_step_r <= 0;
                  state_r <= CALC_MOD;
                else
                  -- Ciblage deterministe ou MAGIC : aucun modulo necessaire.
                  state_r <= PLAN_SEND;
                end if;
              else wr_index_r <= wr_index_r + 1; end if;
            end if;

          when CALC_MOD =>
            -- Annuler toute faute non encore presentee en cas de desarmement,
            -- BYPASS ou SOFT_RESET. La trame memorisee reste intacte.
            if permit_s = '0' then
              pending_mode_r <= 0; pending_word_r <= 0;
              state_r <= PLAN_SEND;
            else
              -- Division binaire avec reste : traiter un bit du dividende.
              -- Reste' = 2 * reste + bit suivant ; au plus une soustraction.
              mod_next_v := mod_remainder_r & mod_dividend_r(8);
              if mod_next_v >= resize(mod_divisor_r, 10) then
                mod_next_v := mod_next_v - resize(mod_divisor_r, 10);
              end if;
              mod_remainder_r <= mod_next_v(8 downto 0);
              mod_dividend_r <= mod_dividend_r(7 downto 0) & '0';
              if mod_step_r = 8 then
                pending_word_r <= to_integer(mod_next_v(8 downto 0));
                state_r <= PLAN_SEND;
              else
                mod_step_r <= mod_step_r + 1;
              end if;
            end if;

          when PLAN_SEND =>
            -- Le nombre de mots n'est plus calcule dans le cycle du modulo.
            mode_v := pending_mode_r; word_v := pending_word_r;
            count_v := stored_count_r; total_v := count_v;
            if permit_s = '0' or word_v >= count_v then
              mode_v := 0; word_v := 0;
            end if;
            case mode_v is
              when 2 => total_v := count_v - 1;
              when 3 => total_v := count_v + 1;
              when 6 =>
                if word_v = count_v-1 then mode_v := 0;
                else total_v := word_v+1; end if;
              when others => null;
            end case;
            send_count_r <= total_v;
            plan_mode_r <= mode_v; plan_word_r <= word_v;
            pending_mode_r <= 0;
            state_r <= SEND_FRAME;

          when SEND_FRAME =>
            -- Compter uniquement une injection effectivement acceptee en sortie.
            if out_valid_r = '1' and m_axis_tready = '1' then
              if out_inj_r = '1' and suppress_r = '0' and soft_reset = '0' then
                inj_cnt_r <= inj_cnt_r + 1;
                last_inj_r <= seq_r & std_logic_vector(resize(to_unsigned(plan_word_r,9),8)) &
                              "000" & std_logic_vector(to_unsigned(plan_bit_r,5));
                evt_r(2) <= '1'; frame_injected_r <= '1';
              end if;
              if out_last_r = '1' then
                evt_r(3) <= '1';
                if (frame_injected_r = '1' or out_inj_r = '1') and suppress_r = '0' and soft_reset = '0' then
                  evt_r(0) <= '1';
                end if;
              end if;
            end if;

            -- Annuler une faute non encore presentee si desarmement/BYPASS/reset.
            -- Une faute deja presentee doit finir pour garantir la stabilite AXIS.
            mode_v := plan_mode_r; total_v := send_count_r;
            if permit_s = '0' and committed_r = '0' then
              mode_v := 0; total_v := stored_count_r;
              plan_mode_r <= 0; send_count_r <= stored_count_r;
              delay_left_r <= (others => '0'); delay_started_r <= '0';
            end if;

            -- Un emplacement libre permet de charger le prochain mot.
            -- TVALID peut etre leve meme si TREADY = 0 lorsque la sortie est vide.
            if out_valid_r = '0' or m_axis_tready = '1' then
              out_valid_r <= '0'; out_inj_r <= '0'; out_last_r <= '0';
              if send_index_r = total_v then
                state_r <= CAPTURE; wr_index_r <= 0; selected_r <= '0';
                continuation_r <= not final_chunk_r;
                plan_mode_r <= 0; committed_r <= '0';
              elsif mode_v = 4 and send_index_r = plan_word_r and delay_started_r = '0' then
                -- Ce cycle est le premier des D cycles TVALID = 0.
                delay_started_r <= '1'; delay_left_r <= unsigned(tgt_bit_dly_r)-1;
              elsif mode_v = 4 and delay_left_r /= 0 then
                delay_left_r <= delay_left_r - 1;
              else
                index_v := send_index_r; mark_v := '0';
                if mode_v = 2 then
                  -- Sauter le mot vise ; si dernier mot, TLAST passe au precedent.
                  if send_index_r >= plan_word_r then index_v := send_index_r + 1; end if;
                  if (plan_word_r < stored_count_r-1 and send_index_r = plan_word_r) or
                     (plan_word_r = stored_count_r-1 and send_index_r = total_v-1) then mark_v := '1'; end if;
                elsif mode_v = 3 then
                  -- Dupliquer le mot ; TLAST uniquement sur la derniere occurrence.
                  if send_index_r > plan_word_r then index_v := send_index_r - 1; end if;
                  -- La premiere occurrence d'un dernier mot perd TLAST : engagement anticipe.
                  if send_index_r = plan_word_r and plan_word_r = stored_count_r-1 then committed_r <= '1'; end if;
                  if send_index_r = plan_word_r+1 then mark_v := '1'; end if;
                elsif mode_v /= 0 and send_index_r = plan_word_r then
                  mark_v := '1';
                end if;
                data_v := mem(index_v);
                if mode_v = 1 and mark_v = '1' then data_v(plan_bit_r) := not data_v(plan_bit_r);
                elsif mode_v = 5 and mark_v = '1' then data_v(31 downto 24) := x"A4"; end if;
                out_data_r <= data_v; out_valid_r <= '1'; out_inj_r <= mark_v;
                if mark_v = '1' then committed_r <= '1'; end if;
                if send_index_r = total_v-1 and final_chunk_r = '1' then out_last_r <= '1'; end if;
                send_index_r <= send_index_r + 1;
              end if;
            end if;
        end case;

        -- SOFT_RESET conserve le flux deja engage (AXIS), mais efface les resultats.
        -- Aucun nouveau scenario ne peut etre arme sans une nouvelle cle.
        if soft_reset = '1' then
          inj_cnt_r <= (others => '0'); last_inj_r <= (others => '0');
          error_cnt_r <= (others => '0'); evt_r <= (others => '0');
          selected_r <= '0'; schedule_r <= '0'; frame_injected_r <= '0';
          if state_r /= CAPTURE then suppress_r <= '1'; end if;
        end if;
      end if;
    end if;
  end process;
end architecture rtl;
