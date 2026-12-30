/*
 * TP-SecureNode -- test sur PC de la campagne FIJ (equipe 10)
 * Fichier : ip/10_fij/campagne/test_pc/faux_pilotes.h
 */
#ifndef FAUX_PILOTES_H
#define FAUX_PILOTES_H

#include "tp_common.h"

/* 1 = le module est absent : ses fonctions renvoient TP_ERR_STUB */
extern int faux_absent[TP_NUM_SLOTS + 1];

/* Panne volontaire, pour verifier que la campagne la voit :
 *   0 = aucune, 1 = le FIJ n'injecte rien, 2 = le FILT ne controle plus le CHECKSUM */
extern int faux_panne;

/* Ecrit l'etat laisse par la campagne (FIJ, TGEN, DMA, FILT, EVT) */
void faux_afficher_etat(void);

#endif
