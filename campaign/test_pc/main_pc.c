/*
 * TP-SecureNode -- test sur PC de la campagne FIJ (equipe 10)
 * Fichier : ip/10_fij/campagne/test_pc/main_pc.c
 *
 * Usage : campagne_pc [panne] [module absent ...]
 *   campagne_pc          chaine complete
 *   campagne_pc 1        FIJ qui n'injecte rien (la campagne doit echouer)
 *   campagne_pc 2        FILT sans controle CHECKSUM (la campagne doit echouer)
 *   campagne_pc 0 8 9    FILT et EVT absents
 * Code de sortie : 0 si la campagne est PASS.
 */
#include <stdlib.h>
#include "tp_campagne.h"
#include "faux_pilotes.h"

int main(int argc, char **argv)
{
  int i, m;

  if (argc > 1) {
    faux_panne = atoi(argv[1]);
  }
  for (i = 2; i < argc; i++) {
    m = atoi(argv[i]);
    if (m >= 1 && m <= TP_NUM_SLOTS) {
      faux_absent[m] = 1;
    }
  }
  i = tp_campagne_executer();
  faux_afficher_etat();
  return i == 0 ? 0 : 1;
}
