-------------------------------------------------------------------------------
-- TP-SecureNode -- Projet fil rouge SoC IoT securise (ZedBoard Zynq-7000)
-- Fichier      : tp_pkg.vhd
-- Role         : constantes communes (contrat Partie I du CdC v2.1)
-- Norme        : VHDL-93/2002 (synthetisable, compatible module reference)
-- NE PAS MODIFIER sans accord de l'encadrant : c'est le contrat commun.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package tp_pkg is

  -- Largeur d'adresse AXI4-Lite des IP (slot de 64 Ko)
  constant TP_AXIL_ADDR_W : natural := 16;

  -- Identifiant commun (registre ID [31:16])
  constant TP_ID_MAGIC : std_logic_vector(15 downto 0) := x"5450";  -- "TP"

  -- Numeros de module (registre ID [15:8], champ SRC des trames)
  constant TP_MOD_AES       : natural := 16#01#;
  constant TP_MOD_SHA       : natural := 16#02#;
  constant TP_MOD_TGEN      : natural := 16#03#;
  constant TP_MOD_SPI       : natural := 16#04#;
  constant TP_MOD_ANOM      : natural := 16#05#;
  constant TP_MOD_RLE       : natural := 16#06#;
  constant TP_MOD_STREAMCTL : natural := 16#07#;
  constant TP_MOD_FILT      : natural := 16#08#;
  constant TP_MOD_EVT       : natural := 16#09#;
  constant TP_MOD_FIJ       : natural := 16#0A#;

  -- Registres communs (offsets en octets)
  constant TP_REG_CONTROL : natural := 16#00#;
  constant TP_REG_STATUS  : natural := 16#04#;
  constant TP_REG_IRQ_ACK : natural := 16#08#;
  constant TP_REG_ID      : natural := 16#0C#;
  constant TP_REG_SCRATCH : natural := 16#10#;
  constant TP_REG_USER    : natural := 16#20#;  -- debut de l'espace specifique

  -- Bits de CONTROL
  constant TP_CTRL_START      : natural := 0;
  constant TP_CTRL_SOFT_RESET : natural := 1;
  constant TP_CTRL_IRQ_EN     : natural := 2;
  constant TP_CTRL_BYPASS     : natural := 3;
  constant TP_CTRL_ENABLE     : natural := 4;

  -- Bits de STATUS / IRQ_ACK
  constant TP_STS_BUSY        : natural := 0;
  constant TP_STS_DONE        : natural := 1;
  constant TP_STS_ERROR       : natural := 2;
  constant TP_STS_IRQ_PENDING : natural := 3;

  -- Bus d'evenements evt_o[3:0] (impulsions d'un cycle)
  constant TP_EVT_DONE  : natural := 0;
  constant TP_EVT_ERROR : natural := 1;
  constant TP_EVT_ALERT : natural := 2;
  constant TP_EVT_FRAME : natural := 3;

  -- Format de trame TPF
  constant TPF_MAGIC         : std_logic_vector(7 downto 0) := x"A5";
  constant TPF_TYPE_SAMPLES  : std_logic_vector(7 downto 0) := x"01";
  constant TPF_TYPE_GENERIC  : std_logic_vector(7 downto 0) := x"02";
  constant TPF_TYPE_TEST     : std_logic_vector(7 downto 0) := x"03";
  constant TPF_MAX_PAYLOAD   : natural := 256;                 -- mots
  constant TPF_MAX_FRAME     : natural := TPF_MAX_PAYLOAD + 3;  -- 259 mots
  constant TPF_FLAG_COMPRESSED : natural := 0;                 -- bit de FLAGS

  -- Fonction utilitaire : valeur du registre ID
  function tp_id_value(module_id : natural; version : natural) return std_logic_vector;

end package tp_pkg;

package body tp_pkg is

  function tp_id_value(module_id : natural; version : natural) return std_logic_vector is
  begin
    return TP_ID_MAGIC
         & std_logic_vector(to_unsigned(module_id, 8))
         & std_logic_vector(to_unsigned(version, 8));
  end function;

end package body tp_pkg;
