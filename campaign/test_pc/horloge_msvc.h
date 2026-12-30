/*
 * TP-SecureNode -- test sur PC de la campagne FIJ (equipe 10)
 * Fichier : ip/10_fij/campagne/test_pc/horloge_msvc.h
 *
 * tp_platform.h (mode TP_HOST) appelle clock_gettime, absent de MSVC.
 * Inclus avant tout le reste (/FI) pour la compilation avec cl, et seulement la.
 */
#ifndef HORLOGE_MSVC_H
#define HORLOGE_MSVC_H
#ifdef _MSC_VER
#include <time.h>
#ifndef CLOCK_MONOTONIC
#define CLOCK_MONOTONIC 1
static __inline int clock_gettime(int horloge, struct timespec *ts)
{
  (void)horloge;
  return timespec_get(ts, TIME_UTC) == TIME_UTC ? 0 : -1;
}
#endif
#endif
#endif
