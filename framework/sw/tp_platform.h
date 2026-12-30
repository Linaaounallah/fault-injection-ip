/*
 * TP-SecureNode -- libtp
 * Fichier : tp_platform.h
 * Role    : abstraction minimale cible (Zynq standalone) / hote (tests sur PC).
 *           Compiler avec -DTP_HOST pour les tests unitaires sur PC.
 */
#ifndef TP_PLATFORM_H
#define TP_PLATFORM_H

#include <stdint.h>

#ifdef TP_HOST
  #include <stdio.h>
  #include <time.h>
  #define tp_printf printf
  typedef uint64_t tp_time_t;
  #define TP_TIME_HZ 1000000000ull
  static inline tp_time_t tp_time_now(void)
  {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (tp_time_t)ts.tv_sec * 1000000000ull + (tp_time_t)ts.tv_nsec;
  }
  static inline void tp_cache_flush(const void *p, uint32_t n)      { (void)p; (void)n; }
  static inline void tp_cache_invalidate(const void *p, uint32_t n) { (void)p; (void)n; }
#else
  #include "xil_printf.h"
  #include "xil_cache.h"
  #include "xtime_l.h"
  #define tp_printf xil_printf
  typedef XTime tp_time_t;                       /* compteur global 64 bits du Cortex-A9 */
  #define TP_TIME_HZ ((uint64_t)COUNTS_PER_SECOND) /* = frequence CPU / 2 */
  static inline tp_time_t tp_time_now(void)
  {
    XTime t;
    XTime_GetTime(&t);
    return t;
  }
  /* Maintenance de cache : obligatoire autour des transferts DMA (CdC 07) */
  static inline void tp_cache_flush(const void *p, uint32_t n)      { Xil_DCacheFlushRange((INTPTR)p, n); }
  static inline void tp_cache_invalidate(const void *p, uint32_t n) { Xil_DCacheInvalidateRange((INTPTR)p, n); }
#endif

/* Duree en microsecondes entre deux instants */
static inline uint32_t tp_time_us(tp_time_t t0, tp_time_t t1)
{
  return (uint32_t)(((uint64_t)(t1 - t0) * 1000000ull) / TP_TIME_HZ);
}

#endif /* TP_PLATFORM_H */
