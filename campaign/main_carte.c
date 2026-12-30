/*
 * TP-SecureNode -- application de campagne du FIJ (equipe 10)
 * Fichier : ip/10_fij/campagne/main_carte.c
 *
 * Programme Vitis autonome pour lancer la campagne sur la ZedBoard, avant
 * son integration dans la console de l'equipe 09. Le journal sort sur
 * l'UART (115200 bauds) : le capturer dans un fichier, puis le passer dans
 * tools/log_parser.py et extraire_matrice.py.
 */
#include "tp_platform.h"
#include "tp_log.h"
#include "tp_campagne.h"

int main(void)
{
  int rc;

  tp_log_inf("TP-SecureNode : campagne FIJ, equipe 10");
  rc = tp_campagne_executer();
  if (rc < 0) {
    tp_printf("INF,campagne arretee : code %d\r\n", rc);
  }
  tp_log_inf("fin de la campagne");
  return 0;
}
