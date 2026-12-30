/*
 * TP-SecureNode -- pilote du module 10 : FIJ, injecteur de fautes
 * Fichier : ip/10_fij/driver/tp_10.c               (equipe 10)
 * Contrat : common/sw/tp_drivers.h, section 10. Registres : tp_regs_10.h.
 */
#include <stddef.h>
#include "tp_drivers.h"
#include "tp_regs_10.h"

#define FIJ  TP_BASE_FIJ

static int fij_present(void)
{
  return tp_slot_probe(TP_MOD_FIJ, NULL);
}

static int fij_is_armed(void)
{
  return (TP_RD(FIJ, TP_REG_STATUS) & TP10_STS_ARMED_MASK) != 0u;
}

/* Remet le FIJ au repos : desarme, BYPASS = 0, RANDOM = 0, compteurs a 0. */
int tp_fij_init(void)
{
  int rc = fij_present();
  if (rc != TP_OK) {
    return rc;
  }
  TP_WR(FIJ, TP_REG_CONTROL, TP_CTRL_SOFT_RESET);
  TP_WR(FIJ, TP_REG_IRQ_ACK, TP_STS_DONE | TP_STS_ERROR | TP_STS_IRQ_PENDING);
  return TP_OK;
}

/* A appeler desarme : les registres 0x20-0x34 sont verrouilles quand ARMED = 1. */
int tp_fij_configure(const tp_fij_cfg *cfg)
{
  uint32_t ctrl, max;
  int rc;

  if (cfg == NULL || cfg->mode > TP_FIJ_TRUNCATE) {
    return TP_ERR_ARG;
  }
  /* TGT_BIT_DLY : un numero de bit en mode 1, un nombre de cycles sinon */
  max = (cfg->mode == TP_FIJ_BITFLIP) ? TP10_TGT_BIT_MASK : TP10_TGT_DLY_MASK;
  if (cfg->tgt_word > TP10_TGT_WORD_MASK ||
      cfg->tgt_bit_or_delay > max ||
      cfg->repeat > TP10_REPEAT_MASK) {
    return TP_ERR_ARG;
  }

  rc = fij_present();
  if (rc != TP_OK) {
    return rc;
  }
  if (fij_is_armed()) {
    return TP_ERR_BUSY;
  }

  TP_WR(FIJ, TP10_REG_FAULT_MODE,  cfg->mode);
  TP_WR(FIJ, TP10_REG_TGT_FRAME,   cfg->tgt_frame);
  TP_WR(FIJ, TP10_REG_TGT_WORD,    cfg->tgt_word);
  TP_WR(FIJ, TP10_REG_TGT_BIT_DLY, cfg->tgt_bit_or_delay);
  TP_WR(FIJ, TP10_REG_REPEAT,      cfg->repeat);
  TP_WR(FIJ, TP10_REG_SEED,        cfg->seed);

  ctrl = TP_RD(FIJ, TP_REG_CONTROL) & ~TP10_CTRL_RANDOM_MASK;
  if (cfg->random != 0u) {
    ctrl |= TP10_CTRL_RANDOM_MASK;
  }
  TP_WR(FIJ, TP_REG_CONTROL, ctrl);
  return TP_OK;
}

/* ARM repasse d'abord par 0 : le FIJ ne reagit qu'au passage de 0 a 1.
 * On relit CONTROL pour garder RANDOM et IRQ_EN. */
int tp_fij_arm(void)
{
  uint32_t ctrl;
  int rc = fij_present();
  if (rc != TP_OK) {
    return rc;
  }
  ctrl = TP_RD(FIJ, TP_REG_CONTROL) & ~TP10_CTRL_ARM_MASK;
  TP_WR(FIJ, TP_REG_CONTROL, ctrl);
  TP_WR(FIJ, TP10_REG_ARM_KEY, TP10_ARM_KEY_VALUE);
  TP_WR(FIJ, TP_REG_CONTROL, ctrl | TP10_CTRL_ARM_MASK);
  return fij_is_armed() ? TP_OK : TP_ERR_HW;
}

int tp_fij_disarm(void)
{
  int rc = fij_present();
  if (rc != TP_OK) {
    return rc;
  }
  TP_WR(FIJ, TP_REG_CONTROL, TP_RD(FIJ, TP_REG_CONTROL) & ~TP10_CTRL_ARM_MASK);
  return fij_is_armed() ? TP_ERR_HW : TP_OK;
}

uint32_t tp_fij_count(void)
{
  return TP_RD(FIJ, TP10_REG_INJ_CNT);
}

int tp_fij_last(tp_fij_injection *inj)
{
  uint32_t v;
  int rc;

  if (inj == NULL) {
    return TP_ERR_ARG;
  }
  rc = fij_present();
  if (rc != TP_OK) {
    return rc;
  }
  if (tp_fij_count() == 0u) {
    return TP_ERR_EMPTY;
  }
  v = TP_RD(FIJ, TP10_REG_LAST_INJ);
  inj->seq  = (uint16_t)TP10_LAST_SEQ_OF(v);
  inj->word = (uint8_t)TP10_LAST_WORD_OF(v);
  inj->bit  = (uint8_t)TP10_LAST_BIT_OF(v);
  return TP_OK;
}
