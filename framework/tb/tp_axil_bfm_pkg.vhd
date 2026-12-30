-------------------------------------------------------------------------------
-- TP-SecureNode -- Kit de verification
-- Fichier      : tp_axil_bfm_pkg.vhd   (VHDL-2008, simulation uniquement)
-- Role         : maitre AXI4-Lite pour testbench (procedures write/read/check)
--
-- Utilisation dans un testbench :
--   signal axil_m2s : t_axil_m2s := C_AXIL_M2S_IDLE;
--   signal axil_s2m : t_axil_s2m;
--   ... port map (s_axi_awaddr => axil_m2s.awaddr(15 downto 0), s_axi_awready => axil_s2m.awready, ...)
--   (adresses 32 bits : permet de simuler la carte d'adresses reelle 0x43Cn_0000)
--   process
--     variable d    : std_logic_vector(31 downto 0);
--     variable errs : natural := 0;
--   begin
--     axil_write(aclk, axil_m2s, axil_s2m, 16#10#, x"CAFE0001");
--     axil_read (aclk, axil_m2s, axil_s2m, 16#10#, d);
--     axil_check(aclk, axil_m2s, axil_s2m, 16#10#, x"CAFE0001", "SCRATCH", errs);
--     axil_check_mask(aclk, axil_m2s, axil_s2m, 16#04#, x"00000002", x"00000002", "DONE", errs);
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package tp_axil_bfm_pkg is

  type t_axil_m2s is record
    awaddr  : std_logic_vector(31 downto 0);  -- relier (15 downto 0) a l'IP
    awprot  : std_logic_vector(2 downto 0);
    awvalid : std_logic;
    wdata   : std_logic_vector(31 downto 0);
    wstrb   : std_logic_vector(3 downto 0);
    wvalid  : std_logic;
    bready  : std_logic;
    araddr  : std_logic_vector(31 downto 0);  -- relier (15 downto 0) a l'IP
    arprot  : std_logic_vector(2 downto 0);
    arvalid : std_logic;
    rready  : std_logic;
  end record;

  type t_axil_s2m is record
    awready : std_logic;
    wready  : std_logic;
    bresp   : std_logic_vector(1 downto 0);
    bvalid  : std_logic;
    arready : std_logic;
    rdata   : std_logic_vector(31 downto 0);
    rresp   : std_logic_vector(1 downto 0);
    rvalid  : std_logic;
  end record;

  constant C_AXIL_M2S_IDLE : t_axil_m2s := (
    awaddr => (others => '0'), awprot => "000", awvalid => '0',
    wdata => (others => '0'), wstrb => "0000", wvalid => '0', bready => '0',
    araddr => (others => '0'), arprot => "000", arvalid => '0', rready => '0');

  constant C_AXIL_TIMEOUT : natural := 1000;  -- cycles

  procedure axil_write(signal   clk  : in  std_logic;
                       signal   m2s  : out t_axil_m2s;
                       signal   s2m  : in  t_axil_s2m;
                       constant addr : in  natural;
                       constant data : in  std_logic_vector(31 downto 0);
                       constant strb : in  std_logic_vector(3 downto 0) := "1111");

  procedure axil_read(signal   clk  : in  std_logic;
                      signal   m2s  : out t_axil_m2s;
                      signal   s2m  : in  t_axil_s2m;
                      constant addr : in  natural;
                      variable data : out std_logic_vector(31 downto 0));

  procedure axil_check(signal   clk      : in  std_logic;
                       signal   m2s      : out t_axil_m2s;
                       signal   s2m      : in  t_axil_s2m;
                       constant addr     : in  natural;
                       constant expected : in  std_logic_vector(31 downto 0);
                       constant msg      : in  string;
                       variable errors   : inout natural);

  procedure axil_check_mask(signal   clk      : in  std_logic;
                            signal   m2s      : out t_axil_m2s;
                            signal   s2m      : in  t_axil_s2m;
                            constant addr     : in  natural;
                            constant expected : in  std_logic_vector(31 downto 0);
                            constant mask     : in  std_logic_vector(31 downto 0);
                            constant msg      : in  string;
                            variable errors   : inout natural);

  -- Attend que (registre and mask) = expected, avec delai maximal en lectures
  procedure axil_poll(signal   clk       : in  std_logic;
                      signal   m2s       : out t_axil_m2s;
                      signal   s2m       : in  t_axil_s2m;
                      constant addr      : in  natural;
                      constant expected  : in  std_logic_vector(31 downto 0);
                      constant mask      : in  std_logic_vector(31 downto 0);
                      constant max_reads : in  natural;
                      constant msg       : in  string;
                      variable errors    : inout natural);

  function hex(v : std_logic_vector) return string;

end package tp_axil_bfm_pkg;

package body tp_axil_bfm_pkg is

  function hex(v : std_logic_vector) return string is
  begin
    return to_hstring(v);
  end function;

  procedure axil_write(signal   clk  : in  std_logic;
                       signal   m2s  : out t_axil_m2s;
                       signal   s2m  : in  t_axil_s2m;
                       constant addr : in  natural;
                       constant data : in  std_logic_vector(31 downto 0);
                       constant strb : in  std_logic_vector(3 downto 0) := "1111") is
    variable aw_done, w_done : boolean := false;
    variable n : natural := 0;
  begin
    m2s.awaddr  <= std_logic_vector(to_unsigned(addr, 32));
    m2s.awprot  <= "000";
    m2s.awvalid <= '1';
    m2s.wdata   <= data;
    m2s.wstrb   <= strb;
    m2s.wvalid  <= '1';
    m2s.bready  <= '1';
    while not (aw_done and w_done) loop
      wait until rising_edge(clk);
      if not aw_done and s2m.awready = '1' then
        aw_done := true;
        m2s.awvalid <= '0';
      end if;
      if not w_done and s2m.wready = '1' then
        w_done := true;
        m2s.wvalid <= '0';
      end if;
      n := n + 1;
      assert n < C_AXIL_TIMEOUT
        report "axil_write 0x" & to_hstring(to_unsigned(addr, 32)) & " : timeout AW/W" severity failure;
    end loop;
    n := 0;
    loop
      wait until rising_edge(clk);
      exit when s2m.bvalid = '1';
      n := n + 1;
      assert n < C_AXIL_TIMEOUT
        report "axil_write 0x" & to_hstring(to_unsigned(addr, 32)) & " : timeout B" severity failure;
    end loop;
    assert s2m.bresp = "00"
      report "axil_write 0x" & to_hstring(to_unsigned(addr, 32)) & " : BRESP /= OKAY" severity error;
    m2s.bready <= '0';
  end procedure;

  procedure axil_read(signal   clk  : in  std_logic;
                      signal   m2s  : out t_axil_m2s;
                      signal   s2m  : in  t_axil_s2m;
                      constant addr : in  natural;
                      variable data : out std_logic_vector(31 downto 0)) is
    variable n : natural := 0;
  begin
    m2s.araddr  <= std_logic_vector(to_unsigned(addr, 32));
    m2s.arprot  <= "000";
    m2s.arvalid <= '1';
    m2s.rready  <= '1';
    loop
      wait until rising_edge(clk);
      exit when s2m.arready = '1';
      n := n + 1;
      assert n < C_AXIL_TIMEOUT
        report "axil_read 0x" & to_hstring(to_unsigned(addr, 32)) & " : timeout AR" severity failure;
    end loop;
    m2s.arvalid <= '0';
    n := 0;
    loop
      wait until rising_edge(clk);
      exit when s2m.rvalid = '1';
      n := n + 1;
      assert n < C_AXIL_TIMEOUT
        report "axil_read 0x" & to_hstring(to_unsigned(addr, 32)) & " : timeout R" severity failure;
    end loop;
    data := s2m.rdata;
    assert s2m.rresp = "00"
      report "axil_read 0x" & to_hstring(to_unsigned(addr, 32)) & " : RRESP /= OKAY" severity error;
    m2s.rready <= '0';
  end procedure;

  procedure axil_check(signal   clk      : in  std_logic;
                       signal   m2s      : out t_axil_m2s;
                       signal   s2m      : in  t_axil_s2m;
                       constant addr     : in  natural;
                       constant expected : in  std_logic_vector(31 downto 0);
                       constant msg      : in  string;
                       variable errors   : inout natural) is
  begin
    axil_check_mask(clk, m2s, s2m, addr, expected, x"FFFFFFFF", msg, errors);
  end procedure;

  procedure axil_check_mask(signal   clk      : in  std_logic;
                            signal   m2s      : out t_axil_m2s;
                            signal   s2m      : in  t_axil_s2m;
                            constant addr     : in  natural;
                            constant expected : in  std_logic_vector(31 downto 0);
                            constant mask     : in  std_logic_vector(31 downto 0);
                            constant msg      : in  string;
                            variable errors   : inout natural) is
    variable d : std_logic_vector(31 downto 0);
  begin
    axil_read(clk, m2s, s2m, addr, d);
    if (d and mask) /= (expected and mask) then
      errors := errors + 1;
      report "ECHEC " & msg & " @0x" & to_hstring(to_unsigned(addr, 32)) & " : lu 0x" & to_hstring(d)
           & " attendu 0x" & to_hstring(expected) & " masque 0x" & to_hstring(mask) severity error;
    else
      report "ok    " & msg & " @0x" & to_hstring(to_unsigned(addr, 32)) & " = 0x" & to_hstring(d) severity note;
    end if;
  end procedure;

  procedure axil_poll(signal   clk       : in  std_logic;
                      signal   m2s       : out t_axil_m2s;
                      signal   s2m       : in  t_axil_s2m;
                      constant addr      : in  natural;
                      constant expected  : in  std_logic_vector(31 downto 0);
                      constant mask      : in  std_logic_vector(31 downto 0);
                      constant max_reads : in  natural;
                      constant msg       : in  string;
                      variable errors    : inout natural) is
    variable d : std_logic_vector(31 downto 0);
  begin
    for i in 1 to max_reads loop
      axil_read(clk, m2s, s2m, addr, d);
      if (d and mask) = (expected and mask) then
        report "ok    " & msg & " (apres " & integer'image(i) & " lecture(s))" severity note;
        return;
      end if;
    end loop;
    errors := errors + 1;
    report "ECHEC " & msg & " : delai depasse, dernier 0x" & to_hstring(d) severity error;
  end procedure;

end package body tp_axil_bfm_pkg;
