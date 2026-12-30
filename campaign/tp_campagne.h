/*
 * TP-SecureNode -- application de campagne du FIJ (equipe 10)
 * Fichier : ip/10_fij/campagne/tp_campagne.h
 *
 * Injecte les fautes de l'Annexe C avec le FIJ, mesure la reaction du FILT,
 * de l'ANOM et de l'EVT, et ecrit le resultat dans le journal UART (CdC I.8).
 * N'appelle que les fonctions de tp_drivers.h et de libtp (CdC I.12).
 */
#ifndef TP_CAMPAGNE_H
#define TP_CAMPAGNE_H

#include <stdint.h>
#include "tp_drivers.h"

/* Reaction attendue du FILT pour un scenario */
#define ATT_AUCUNE   (-1)   /* aucune trame rejetee (reference, retard)       */
#define ATT_UNE      (-2)   /* rejet obligatoire, cause libre (mode aleatoire) */
/* sinon : une cause TP_FILT_DROP_* precise */

typedef struct {
  const char *id;       /* "C01" : sert de prefixe dans le journal       */
  const char *nom;      /* texte court pour le rapport                   */
  uint8_t  mode;        /* TP_FIJ_* ; TP_FIJ_NONE = FIJ desarme          */
  uint8_t  random;      /* 1 : mot et bit tires par le LFSR              */
  uint32_t mot;         /* TGT_WORD                                      */
  uint32_t bit_ou_d;    /* bit (mode 1) ou retard D en cycles (mode 4)   */
  uint32_t graine;      /* SEED                                          */
  uint16_t n;           /* LENGTH des trames du TGEN, 1..256             */
  uint16_t trames;      /* trames envoyees = injections visees           */
  int8_t   attendu;     /* TP_FILT_DROP_*, ATT_AUCUNE ou ATT_UNE         */
} tp_scenario;

typedef struct {
  uint32_t injectees;              /* variation de INJ_CNT              */
  uint32_t detectees;              /* rejets qui comptent comme detection */
  uint32_t pass;                   /* variation de CNT_PASS             */
  uint32_t drop[TP_FILT_NB_CAUSES];
  uint32_t ddr;                    /* trames recues en DDR              */
  uint32_t ddr_bad;                /* dont trames invalides (tpf_check) */
  uint32_t anom;                   /* alertes ANOM pendant le scenario  */
  tp_fij_injection der;            /* derniere injection (LAST_INJ)     */
  uint16_t der_seq_ddr;            /* SEQ de la derniere trame en DDR   */
  uint32_t lat_n;                  /* injection -> rejet FILT (EVT)     */
  uint64_t lat_min, lat_max, lat_somme;
  uint32_t tra_n;                  /* sortie TGEN -> sortie FIJ (EVT)   */
  uint64_t tra_somme;
  uint32_t evt_perdus;
  int      delai_depasse;
} tp_resultat;

/* Lance toute la campagne. Renvoie le nombre de scenarios en echec,
 * ou un code TP_ERR_* (< 0) si le FIJ ou le TGEN sont absents. */
int tp_campagne_executer(void);

/* Un seul scenario, pour la console ou le scenario de l'Annexe B. */
int tp_campagne_scenario(const tp_scenario *s, tp_resultat *r);

#endif /* TP_CAMPAGNE_H */
