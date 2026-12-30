/*
 * TP-SecureNode -- test sur PC de la campagne FIJ (equipe 10)
 * Fichier : ip/10_fij/campagne/test_pc/faux_pilotes.c
 *
 * Modele logiciel de la chaine TGEN -> FIJ -> FILT -> DMA, avec l'EVT,
 * derriere les prototypes de tp_drivers.h. Il sert a executer le vrai code
 * de tp_campagne.c sans la carte. Les trames sont produites une par une a
 * chaque appel du DMA, de l'EVT ou de tp_tgen_frames_sent(), pour que la
 * campagne vide les files pendant l'envoi, comme sur la carte.
 *
 * Choix du modele (memes comportements que le RTL simule) :
 *   - FIJ : une faute par trame visee ; D = 0 n'est pas compte ; le retard
 *     ajoute D + 1 cycles ; cible hors trame = pas d'injection. ALERT au mot
 *     fautif, FRAME au dernier mot : meme cycle si la faute est sur le dernier.
 *   - EVT : comme le RTL de l'equipe 09, l'evenement en attente de plus petit
 *     indice sort en premier (un par cycle). FILT (30-31) passe donc avant
 *     FIJ (38-39) s'ils sont en attente ensemble.
 *   - FILT : controles dans l'ordre MAGIC, LENGTH, CHECKSUM, TYPE, SRC,
 *     REPLAY ; tp_filt_reset_replay remet aussi les compteurs a 0.
 */
#include <stdio.h>
#include <string.h>
#include "tp_common.h"
#include "tp_drivers.h"
#include "tp_tpf.h"
#include "faux_pilotes.h"

int faux_absent[TP_NUM_SLOTS + 1];
int faux_panne;

/* ------------------------------------------------------------------ temps (cycles de 10 ns) */
static uint64_t horloge;

/* ------------------------------------------------------------------ EVT */
#define EVT_PROF 512u
static tp_evt evt_file[EVT_PROF];
static uint32_t evt_tete, evt_n, evt_debord;
static uint64_t evt_masque;

static void evt_mettre(uint64_t ts, uint8_t module, uint8_t bit)
{
  if (faux_absent[TP_MOD_EVT] || !(evt_masque & (1ull << TP_EVT_INDEX(module, bit)))) {
    return;
  }
  if (evt_n == EVT_PROF) {
    evt_debord++;
    return;
  }
  evt_file[(evt_tete + evt_n) % EVT_PROF] = (tp_evt){ ts, module, bit };
  evt_n++;
}

/* Arbitrage de l'EVT 09 sur les evenements d'une trame (les trames sont
 * separees de plus de 200 cycles, elles ne se melangent pas) : a chaque
 * cycle, le plus petit indice deja arrive sort, avec son horodatage. */
static void evt_arbitrer(const tp_evt *e, uint32_t n)
{
  uint8_t sorti[8] = { 0 };
  uint64_t cycle = e[0].ts;
  uint32_t i, k, reste = n;

  for (i = 1; i < n; i++) {
    if (e[i].ts < cycle) cycle = e[i].ts;
  }
  while (reste != 0u) {
    k = n;
    for (i = 0; i < n; i++) {
      if (!sorti[i] && e[i].ts <= cycle &&
          (k == n || TP_EVT_INDEX(e[i].module, e[i].bit) < TP_EVT_INDEX(e[k].module, e[k].bit))) {
        k = i;
      }
    }
    if (k != n) {
      evt_mettre(e[k].ts, e[k].module, e[k].bit);
      sorti[k] = 1;
      reste--;
    }
    cycle++;
  }
}

/* ------------------------------------------------------------------ DMA (anneau de trames) */
#define DMA_PROF 64u
static uint32_t dma_mots[DMA_PROF][TPF_MAX_FRAME + 1];
static uint32_t dma_n_mots[DMA_PROF], dma_tete, dma_n, dma_pris, dma_marche;

/* ------------------------------------------------------------------ TGEN */
static tp_tgen_cfg tgen;
static uint16_t tgen_seq;
static uint32_t tgen_restant, tgen_envoyees;

/* ------------------------------------------------------------------ FIJ */
static tp_fij_cfg fij;
static int fij_arme;
static uint32_t fij_inj, fij_last, fij_lfsr, fij_trame;

/* ------------------------------------------------------------------ FILT */
static tp_filt_stats filt;
static uint32_t filt_regles, filt_types, filt_srcs;
static uint16_t filt_der_seq[16];
static uint8_t filt_vu[16];

static uint32_t lfsr_suivant(uint32_t x)
{
  return (x >> 1) ^ ((x & 1u) ? 0x80200003u : 0u);
}

/* Faute sur la trame t[0..*n-1]. Renvoie le retard ajoute, en cycles, et dans
 * *pos le mot fautif (-1 sans injection). */
static uint32_t fij_appliquer(uint32_t *t, uint32_t *n, int32_t *pos)
{
  uint32_t mot = fij.tgt_word, bit = fij.tgt_bit_or_delay, i, retard = 0;
  uint32_t k = fij_trame++;

  *pos = -1;
  if (!fij_arme || fij.mode == TP_FIJ_NONE || faux_panne == 1) {
    return 0;
  }
  if (k < fij.tgt_frame) {
    return 0;
  }
  if (fij.repeat == 0u ? k != fij.tgt_frame : (k - fij.tgt_frame) % fij.repeat != 0u) {
    return 0;
  }
  if (fij.mode == TP_FIJ_MAGIC) {
    mot = 0;
  } else if (fij.random) {
    fij_lfsr = lfsr_suivant(fij_lfsr);
    mot = (fij_lfsr & 0x1FFu) % (fij.mode == TP_FIJ_TRUNCATE ? *n - 1u : *n);
    bit = (fij_lfsr >> 9) & 0x1Fu;
  }
  if (mot >= *n || (fij.mode == TP_FIJ_TRUNCATE && mot >= *n - 1u) ||
      (fij.mode == TP_FIJ_DELAY && bit == 0u)) {
    return 0;                                   /* hors trame ou D = 0 */
  }
  switch (fij.mode) {
  case TP_FIJ_BITFLIP:  t[mot] ^= 1u << bit; break;
  case TP_FIJ_DROP:     for (i = mot; i + 1u < *n; i++) t[i] = t[i + 1u]; (*n)--; break;
  case TP_FIJ_DUP:      for (i = *n; i > mot; i--) t[i] = t[i - 1u]; (*n)++; break;
  case TP_FIJ_DELAY:    retard = bit + 1u; break;
  case TP_FIJ_MAGIC:    t[0] = (t[0] & 0x00FFFFFFu) | 0x5A000000u; break;
  case TP_FIJ_TRUNCATE: *n = mot + 1u; break;
  default: return 0;
  }
  fij_inj++;
  fij_last = ((t[1] & 0xFFFFu) << 16) | ((mot & 0xFFu) << 8) |
             (fij.mode == TP_FIJ_BITFLIP ? bit : 0u);
  *pos = (int32_t)mot;
  return retard;
}

/* Renvoie la cause TP_FILT_DROP_* ou -1 si la trame est acceptee */
static int filt_juger(const uint32_t *t, uint32_t n)
{
  uint32_t len = TPF_LEN_OF(t[0]), src, seq, d;

  if (!filt_regles) {
    return -1;
  }
  if ((filt_regles & TP_FILT_RULE_MAGIC) && TPF_MAGIC_OF(t[0]) != TPF_MAGIC) return TP_FILT_DROP_MAGIC;
  if ((filt_regles & TP_FILT_RULE_LENGTH) && (len < 1u || len > 256u || n != len + 3u)) return TP_FILT_DROP_LENGTH;
  if ((filt_regles & TP_FILT_RULE_CHECKSUM) && faux_panne != 2 && tpf_checksum(t, n - 1u) != t[n - 1u]) return TP_FILT_DROP_CHECKSUM;
  if ((filt_regles & TP_FILT_RULE_TYPE) && !(filt_types & (1u << (TPF_TYPE_OF(t[0]) & 31u)))) return TP_FILT_DROP_TYPE;
  src = TPF_SRC_OF(t[1]) & 0xFu;
  if ((filt_regles & TP_FILT_RULE_SRC) && !(filt_srcs & (1u << src))) return TP_FILT_DROP_SRC;
  seq = TPF_SEQ_OF(t[1]);
  if (filt_regles & TP_FILT_RULE_REPLAY) {
    d = (seq - filt_der_seq[src]) & 0xFFFFu;
    if (filt_vu[src] && (d < 1u || d > 32767u)) return TP_FILT_DROP_REPLAY;
    filt_vu[src] = 1;
    filt_der_seq[src] = (uint16_t)seq;
  }
  return -1;
}

/* Fait avancer la chaine d'une trame */
static void avancer(void)
{
  uint32_t t[TPF_MAX_FRAME + 1], charge[256], n, i, retard, ne = 0;
  uint64_t ts, fin;
  int32_t pos;
  int cause;
  tp_evt e[4];

  if (tgen_restant == 0u || (dma_marche && dma_n == DMA_PROF)) {
    return;                                     /* rien a envoyer, ou DMA plein */
  }
  for (i = 0; i < tgen.length; i++) {
    charge[i] = (uint32_t)tgen_seq * 1000u + i + 1u;
  }
  n = tpf_build(t, tgen.type, tgen.src, tgen_seq, 0, charge, tgen.length);
  tgen_seq++;
  tgen_restant--;
  tgen_envoyees++;

  horloge += n + tgen.gap;
  ts = horloge;                                 /* TLAST a la sortie du TGEN */
  e[ne++] = (tp_evt){ ts, TP_MOD_TGEN, TP_EVT_FRAME };
  retard = fij_appliquer(t, &n, &pos);
  ts += 3u;                                     /* le FIJ renvoie la trame stockee */
  if (pos >= 0) {
    e[ne++] = (tp_evt){ ts + (uint32_t)pos, TP_MOD_FIJ, TP_EVT_ALERT };
  }
  fin = ts + n - 1u + retard;
  e[ne++] = (tp_evt){ fin, TP_MOD_FIJ, TP_EVT_FRAME };

  cause = faux_absent[TP_MOD_FILT] ? -1 : filt_juger(t, n);
  e[ne++] = (tp_evt){ fin + 1u, TP_MOD_FILT, cause >= 0 ? TP_EVT_ALERT : TP_EVT_FRAME };
  evt_arbitrer(e, ne);
  if (cause >= 0) {
    filt.drop[cause]++;
    return;
  }
  filt.pass++;
  if (dma_marche) {
    uint32_t k = (dma_tete + dma_n) % DMA_PROF;
    memcpy(dma_mots[k], t, n * sizeof t[0]);
    dma_n_mots[k] = n;
    dma_n++;
  }
}

#define ABSENT(m) do { if (faux_absent[m]) return TP_ERR_STUB; } while (0)

/* ------------------------------------------------------------------ 03 TGEN */
int tp_tgen_init(void) { ABSENT(TP_MOD_TGEN); tgen_seq = 0; tgen_restant = 0; return TP_OK; }
int tp_tgen_configure(const tp_tgen_cfg *c)
{
  ABSENT(TP_MOD_TGEN);
  if (c == NULL || c->length < 1u || c->length > 256u) return TP_ERR_ARG;
  if (tgen_restant) return TP_ERR_BUSY;
  tgen = *c;
  return TP_OK;
}
int tp_tgen_start(void)
{
  ABSENT(TP_MOD_TGEN);
  tgen_restant = tgen.frame_count;
  tgen_envoyees = 0;
  return TP_OK;
}
int tp_tgen_stop(void) { ABSENT(TP_MOD_TGEN); tgen_restant = 0; return TP_OK; } /* garde SEQ_NEXT (pilote 03) */
int tp_tgen_wait_done(uint32_t t) { (void)t; return tgen_restant ? TP_ERR_TIMEOUT : TP_OK; }
uint32_t tp_tgen_frames_sent(void) { avancer(); return tgen_envoyees; }
int tp_tgen_set_seq_next(uint16_t s) { ABSENT(TP_MOD_TGEN); tgen_seq = s; return TP_OK; }

/* ------------------------------------------------------------------ 07 flux et DMA */
int tp_stream_init(void) { ABSENT(TP_MOD_STREAMCTL); return TP_OK; }
int tp_stream_select(uint8_t s, uint32_t t) { (void)t; ABSENT(TP_MOD_STREAMCTL); return s <= TP_SRC_DMA ? TP_OK : TP_ERR_ARG; }
int tp_dma_init(void) { ABSENT(TP_MOD_STREAMCTL); dma_n = 0; return TP_OK; }
int tp_dma_rx_start(void) { ABSENT(TP_MOD_STREAMCTL); dma_marche = 1; return TP_OK; }
int tp_dma_rx_get(const uint32_t **f, uint32_t *n, uint32_t t)
{
  (void)t;
  ABSENT(TP_MOD_STREAMCTL);
  avancer();
  if (dma_n == 0u) return TP_ERR_TIMEOUT;
  *f = dma_mots[dma_tete];
  *n = dma_n_mots[dma_tete];
  dma_pris = 1;
  return TP_OK;
}
int tp_dma_rx_stop(void) { ABSENT(TP_MOD_STREAMCTL); dma_marche = 0; dma_n = 0; return TP_OK; }
int tp_dma_rx_release(void)
{
  if (!dma_pris) return TP_ERR_ARG;
  dma_pris = 0;
  dma_tete = (dma_tete + 1u) % DMA_PROF;
  dma_n--;
  return TP_OK;
}

/* ------------------------------------------------------------------ 08 FILT */
int tp_filt_init(void) { ABSENT(TP_MOD_FILT); return TP_OK; }
int tp_filt_set_rules(uint32_t r, uint32_t ty, uint32_t sr)
{
  ABSENT(TP_MOD_FILT);
  if (r & ~TP_FILT_RULE_ALL) return TP_ERR_ARG;
  filt_regles = r; filt_types = ty; filt_srcs = sr;
  return TP_OK;
}
int tp_filt_get_stats(tp_filt_stats *s) { ABSENT(TP_MOD_FILT); *s = filt; return TP_OK; }
int tp_filt_reset_replay(void)
{
  ABSENT(TP_MOD_FILT);
  memset(filt_vu, 0, sizeof filt_vu);
  memset(&filt, 0, sizeof filt);               /* comme le SOFT_RESET du RTL 08 */
  return TP_OK;
}

/* ------------------------------------------------------------------ 09 EVT */
int tp_evt_init(uint64_t m) { ABSENT(TP_MOD_EVT); evt_masque = m; evt_n = 0; return TP_OK; }
int tp_evt_pop(tp_evt *e)
{
  ABSENT(TP_MOD_EVT);
  avancer();
  if (evt_n == 0u) return TP_ERR_EMPTY;
  *e = evt_file[evt_tete];
  evt_tete = (evt_tete + 1u) % EVT_PROF;
  evt_n--;
  return TP_OK;
}
uint32_t tp_evt_overflows(void) { return evt_debord; }

/* ------------------------------------------------------------------ 05 ANOM */
int tp_anom_init(void) { ABSENT(TP_MOD_ANOM); return TP_OK; }
uint32_t tp_anom_alert_count(void) { return 0; }

/* ------------------------------------------------------------------ 10 FIJ (contrat de tp_drivers.h) */
int tp_fij_init(void)
{
  ABSENT(TP_MOD_FIJ);
  fij_arme = 0; fij_inj = 0; fij_last = 0;
  memset(&fij, 0, sizeof fij);
  return TP_OK;
}
int tp_fij_configure(const tp_fij_cfg *c)
{
  uint32_t max;
  if (c == NULL || c->mode > TP_FIJ_TRUNCATE) return TP_ERR_ARG;
  max = c->mode == TP_FIJ_BITFLIP ? 31u : 0xFFFFu;
  if (c->tgt_word > 0x1FFu || c->tgt_bit_or_delay > max || c->repeat > 0xFFFFu) return TP_ERR_ARG;
  ABSENT(TP_MOD_FIJ);
  if (fij_arme) return TP_ERR_BUSY;
  fij = *c;
  return TP_OK;
}
int tp_fij_arm(void)
{
  ABSENT(TP_MOD_FIJ);
  fij_arme = 1;
  fij_trame = 0;
  fij_lfsr = fij.seed ? fij.seed : 1u;
  return TP_OK;
}
int tp_fij_disarm(void) { ABSENT(TP_MOD_FIJ); fij_arme = 0; return TP_OK; }
uint32_t tp_fij_count(void) { return fij_inj; }
int tp_fij_last(tp_fij_injection *i)
{
  ABSENT(TP_MOD_FIJ);
  if (fij_inj == 0u) return TP_ERR_EMPTY;
  i->seq = (uint16_t)(fij_last >> 16);
  i->word = (uint8_t)(fij_last >> 8);
  i->bit = (uint8_t)(fij_last & 0x1Fu);
  return TP_OK;
}

/* Etat laisse par la campagne, pour verifier qu'elle rend le systeme */
void faux_afficher_etat(void)
{
  printf("INF,PC,etat final : FIJ arme %d, TGEN trames restantes %u, DMA en marche %u, "
         "FILT regles 0x%X types 0x%X sources 0x%X, masque EVT 0x%llX\n",
         fij_arme, (unsigned)tgen_restant, (unsigned)dma_marche, (unsigned)filt_regles,
         (unsigned)filt_types, (unsigned)filt_srcs, (unsigned long long)evt_masque);
}
