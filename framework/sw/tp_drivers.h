/*
 * TP-SecureNode -- Projet fil rouge SoC IoT securise (ZedBoard Zynq-7000)
 * Fichier : common/sw/tp_drivers.h
 * Role    : CONTRAT LOGICIEL entre les equipes (CdC v2.1, § I.12).
 *
 * Chaque equipe IMPLEMENTE les fonctions de sa section dans
 *   ip/XX_nom/driver/tp_XX.c     (ex. ip/01_aes/driver/tp_01.c)
 * et n'en change NI le nom, NI les parametres, NI la semantique.
 * L'application systeme (equipe 09) et les campagnes (equipe 10) ne
 * programment QUE contre ce fichier : elles peuvent donc avancer des la S2,
 * avant que les pilotes existent.
 *
 * Tant qu'une equipe n'a pas livre son pilote, sw/libtp/tp_drivers_weak.c
 * fournit une version "faible" de chaque fonction qui renvoie TP_ERR_STUB :
 * le programme compile et s'execute toujours, en mode degrade.
 *
 * Regles communes a TOUTES les fonctions :
 *   - retour int : TP_OK (0) en cas de succes, code TP_ERR_* (< 0) sinon ;
 *   - XXX_init() lit le registre ID et renvoie TP_ERR_STUB si le slot
 *     contient encore un bouchon (version 0x00) : ne jamais planter ;
 *   - aucune fonction ne boucle sans fin : tout attente a un delai
 *     (timeout_us = 0 -> valeur par defaut du pilote, documentee) ;
 *   - mots de 32 bits : octet 0 dans les bits [31:24] (gros-boutiste),
 *     convention identique a FIPS-197, FIPS 180-4 et au format TPF ;
 *   - pas d'allocation dynamique (malloc interdit), pas de printf dans les
 *     pilotes (utiliser tp_log_* uniquement dans les tests et l'application).
 *
 * MODIFICATION : uniquement avec l'accord de l'encadrant (contrat commun).
 */
#ifndef TP_DRIVERS_H
#define TP_DRIVERS_H

#include <stdint.h>
#include "tp_common.h"

/* ================================================================== codes communs */
#define TP_OK             0
#define TP_ERR_TIMEOUT   -1   /* delai depasse */
#define TP_ERR_HW        -2   /* bit ERROR du module ou erreur materielle */
#define TP_ERR_ARG       -3   /* parametre invalide */
#define TP_ERR_BUSY      -4   /* module occupe */
#define TP_ERR_STUB      -5   /* slot occupe par un bouchon / pilote non livre */
#define TP_ERR_EMPTY     -6   /* rien a lire (FIFO vide, aucune trame) */
#define TP_ERR_FORMAT    -7   /* trame ou donnee non conforme */

/* Generique (fourni par libtp, deja implemente) : lit l'ID du slot n (1..10).
 * Renvoie TP_OK si l'IP est presente (version >= 1), TP_ERR_STUB si bouchon,
 * TP_ERR_HW si l'ID ne correspond pas. *version peut etre NULL. */
int tp_slot_probe(uint32_t n, uint8_t *version);

/* ================================================================== 01 AES-128 (equipe 01) */
int      tp_aes_init(void);
/* key[0] = octets 0..3 de la cle (octet 0 en [31:24]) */
int      tp_aes_set_key(const uint32_t key[4]);
int      tp_aes_encrypt_block(const uint32_t in[4], uint32_t out[4]);
/* AES-128-CTR sur nwords mots (le dernier bloc peut etre partiel).
 * Bloc compteur = SRC(1 o) || SEQ(2 o, gros-boutiste) || 9 octets nuls
 *                 || index de bloc (4 o, gros-boutiste, depart 0)  -- CdC § I.2
 * in et out peuvent etre le meme tableau (chiffrement sur place). */
int      tp_aes_ctr(uint8_t src, uint16_t seq, const uint32_t *in, uint32_t *out, uint32_t nwords);
uint32_t tp_aes_last_cycles(void);            /* registre CYCLES */

/* ================================================================== 02 SHA-256 (equipe 02) */
typedef struct {
  uint32_t h[8];          /* etat courant (copie logicielle) */
  uint8_t  buf[64];       /* octets en attente d'un bloc complet */
  uint32_t buf_len;
  uint64_t total_len;     /* octets traites depuis init */
  uint8_t  first_block;   /* 1 : prochain bloc avec INIT=1 */
} tp_sha256_ctx;
/* Une seule empreinte a la fois (le moteur materiel n'a qu'un etat). */
int      tp_sha256_init(tp_sha256_ctx *ctx);
int      tp_sha256_update(tp_sha256_ctx *ctx, const uint8_t *data, uint32_t len);
int      tp_sha256_final(tp_sha256_ctx *ctx, uint8_t digest[32]);
int      tp_sha256(const uint8_t *data, uint32_t len, uint8_t digest[32]);   /* raccourci */
uint32_t tp_sha_last_cycles(void);

/* ================================================================== 03 TGEN (equipe 03) */
#define TP_TGEN_PAT_COUNTER   0u
#define TP_TGEN_PAT_CONST     1u
#define TP_TGEN_PAT_LFSR      2u
#define TP_TGEN_PAT_XORSHIFT  3u
#define TP_TGEN_PAT_REPEAT    4u
#define TP_TGEN_PAT_SYNTH     5u
typedef struct {
  uint8_t  type;          /* TPF_TYPE_* */
  uint8_t  src;           /* champ SRC (TP_MOD_TGEN par defaut) */
  uint16_t length;        /* LENGTH 1..256 */
  uint8_t  pattern;       /* TP_TGEN_PAT_* */
  uint32_t seed;
  uint32_t param;         /* constante / longueur de repetition / pic (cf. CdC 03) */
  uint32_t gap;           /* cycles entre trames */
  uint32_t frame_count;   /* 0 = continu */
} tp_tgen_cfg;
int      tp_tgen_init(void);
int      tp_tgen_configure(const tp_tgen_cfg *cfg);
int      tp_tgen_start(void);
int      tp_tgen_stop(void);
int      tp_tgen_wait_done(uint32_t timeout_us);
uint32_t tp_tgen_frames_sent(void);
int      tp_tgen_set_seq_next(uint16_t seq);   /* test anti-rejeu (CdC 08) */

/* ================================================================== 04 SPI / capteur (equipe 04) */
int      tp_spi_init(uint32_t sclk_hz);        /* mode SPI 0 */
int      tp_spi_xfer(const uint8_t *tx, uint32_t ntx, uint8_t *rx, uint32_t nrx);
int      tp_spi_sensor_init(void);             /* identifiant + passage en mesure */
int      tp_spi_read_xyz(int16_t xyz[3]);      /* lecture directe (hors mode AUTO) */
int      tp_spi_auto_start(uint32_t period_us, uint16_t samples_per_frame);
int      tp_spi_auto_stop(void);
uint32_t tp_spi_overflows(void);
/* Capteur SIMULE dans le FPGA (CdC 04, registres MODEL_CTRL / MODEL_SHOCK) */
int      tp_spi_model_enable(int on);          /* 1 = modele interne (defaut), 0 = broches Pmod JA */
/* Injecte un choc : axe 0 X / 1 Y / 2 Z, amplitude en mg, duree en echantillons (1..255) */
int      tp_spi_model_shock(uint8_t axis, int16_t amplitude_mg, uint8_t duration_samples);

/* ================================================================== 05 ANOM (equipe 05) */
#define TP_ANOM_CAUSE_HIGH   0x1u
#define TP_ANOM_CAUSE_LOW    0x2u
#define TP_ANOM_CAUSE_DELTA  0x4u
typedef struct {
  int16_t  th_high;
  int16_t  th_low;
  uint16_t hyst;
  uint16_t delta_max;
  uint8_t  persist;       /* M echantillons consecutifs */
  uint8_t  ch_mask;       /* canaux 0..3 surveilles */
} tp_anom_cfg;
typedef struct {
  uint8_t  channel;
  uint8_t  cause;         /* TP_ANOM_CAUSE_* */
  int16_t  value;
  uint16_t seq;           /* SEQ de la trame en alerte */
} tp_anom_alert;
int      tp_anom_init(void);
int      tp_anom_configure(const tp_anom_cfg *cfg);
uint32_t tp_anom_alert_count(void);
int      tp_anom_last_alert(tp_anom_alert *a);   /* TP_ERR_EMPTY si aucune */
int      tp_anom_ack(void);

/* ================================================================== 06 RLE (equipe 06) */
typedef struct {
  uint32_t in_words, out_words, frames_compressed, frames_raw;
} tp_rle_stats;
int      tp_rle_init(void);
int      tp_rle_set_mode(int adaptive, uint8_t type_mask);
int      tp_rle_bypass(int on);
int      tp_rle_get_stats(tp_rle_stats *s);
/* Decodeur logiciel : trame TPF (compressee ou non) -> trame TPF brute.
 * Renvoie le nombre de mots ecrits dans out (>0) ou un code TP_ERR_*. */
int      tp_rle_decode(const uint32_t *frame, uint32_t nwords, uint32_t *out, uint32_t out_cap);

/* ================================================================== 07 Flux + DMA (equipe 07) */
#define TP_SRC_TGEN  0u
#define TP_SRC_SPI   1u
#define TP_SRC_DMA   2u
typedef struct {
  uint32_t beats, frames, stall_cycles, window_cycles;
} tp_stream_probe;
int      tp_stream_init(void);
/* Bascule a la frontiere de trame ; revient quand SRC_ACTIVE == src. */
int      tp_stream_select(uint8_t src, uint32_t timeout_us);
int      tp_stream_probe_get(tp_stream_probe *p);
int      tp_stream_probe_clear(void);

int      tp_dma_init(void);
/* Reception continue (S2MM) dans un anneau de tampons interne au pilote. */
int      tp_dma_rx_start(void);
int      tp_dma_rx_stop(void);
/* Trame suivante recue : *frame pointe dans l'anneau (cache deja invalide),
 * *nwords = taille en mots. Valable jusqu'a tp_dma_rx_release().
 * TP_ERR_TIMEOUT si aucune trame dans le delai. */
int      tp_dma_rx_get(const uint32_t **frame, uint32_t *nwords, uint32_t timeout_us);
int      tp_dma_rx_release(void);
/* Rejeu d'UNE trame par MM2S (TLAST sur le dernier mot). Bloquant. */
int      tp_dma_tx_frame(const uint32_t *frame, uint32_t nwords, uint32_t timeout_us);

/* ================================================================== 08 FILT (equipe 08) */
#define TP_FILT_RULE_MAGIC     (1u << 0)
#define TP_FILT_RULE_LENGTH    (1u << 1)
#define TP_FILT_RULE_CHECKSUM  (1u << 2)
#define TP_FILT_RULE_TYPE      (1u << 3)
#define TP_FILT_RULE_SRC       (1u << 4)
#define TP_FILT_RULE_REPLAY    (1u << 5)
#define TP_FILT_RULE_ALL       0x3Fu
enum { TP_FILT_DROP_MAGIC = 0, TP_FILT_DROP_LENGTH, TP_FILT_DROP_CHECKSUM,
       TP_FILT_DROP_TYPE, TP_FILT_DROP_SRC, TP_FILT_DROP_REPLAY, TP_FILT_NB_CAUSES };
typedef struct {
  uint32_t pass;
  uint32_t drop[TP_FILT_NB_CAUSES];
} tp_filt_stats;
typedef struct {
  uint8_t  cause;         /* TP_FILT_DROP_* */
  uint8_t  src;
  uint16_t seq;
} tp_filt_drop_info;
int      tp_filt_init(void);
int      tp_filt_set_rules(uint32_t rule_en, uint32_t type_allow, uint32_t src_allow);
int      tp_filt_get_stats(tp_filt_stats *s);
int      tp_filt_last_drop(tp_filt_drop_info *d);   /* TP_ERR_EMPTY si aucun rejet */
int      tp_filt_reset_replay(void);

/* ================================================================== 09 EVT (equipe 09) */
typedef struct {
  uint64_t ts;            /* horodatage en cycles de 10 ns */
  uint8_t  module;        /* 1..10 */
  uint8_t  bit;           /* TP_EVT_DONE / ERROR / ALERT / FRAME */
} tp_evt;
int      tp_evt_init(uint64_t mask);              /* bit i = entree evt_i[i] active */
uint64_t tp_evt_now(void);                        /* lecture atomique TS_HI:TS_LO */
int      tp_evt_pop(tp_evt *e);                   /* TP_ERR_EMPTY si FIFO vide */
uint32_t tp_evt_overflows(void);
#define  TP_EVT_TICKS_TO_NS(t)  ((uint64_t)(t) * 10u)

/* ================================================================== 10 FIJ (equipe 10) */
#define TP_FIJ_NONE      0u
#define TP_FIJ_BITFLIP   1u
#define TP_FIJ_DROP      2u
#define TP_FIJ_DUP       3u
#define TP_FIJ_DELAY     4u
#define TP_FIJ_MAGIC     5u
#define TP_FIJ_TRUNCATE  6u
typedef struct {
  uint8_t  mode;          /* TP_FIJ_* */
  uint8_t  random;        /* 1 : ciblage pseudo-aleatoire a partir de seed */
  uint32_t tgt_frame;
  uint32_t tgt_word;
  uint32_t tgt_bit_or_delay;
  uint32_t repeat;        /* 0 = une fois, K = toutes les K trames */
  uint32_t seed;
} tp_fij_cfg;
typedef struct {
  uint16_t seq;
  uint8_t  word;
  uint8_t  bit;
} tp_fij_injection;
int      tp_fij_init(void);
int      tp_fij_configure(const tp_fij_cfg *cfg);
int      tp_fij_arm(void);                        /* ecrit ARM_KEY puis ARM */
int      tp_fij_disarm(void);
uint32_t tp_fij_count(void);
int      tp_fij_last(tp_fij_injection *inj);      /* TP_ERR_EMPTY si aucune */

#endif /* TP_DRIVERS_H */
