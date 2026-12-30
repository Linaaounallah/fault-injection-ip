/*
 * TP-SecureNode -- libtp
 * Fichier : tp_log.h
 * Role    : journal UART au format commun (CdC I.8), lu par tools/log_parser.py
 *           et tools/tpf_tool.py verify-log. Une ligne par evenement :
 *   EVT,<ts>,<module>,<bit>
 *   FRM,<mot0>,<mot1>,<charge utile chiffree hex>,<sha256 hex>
 *   TST,<module>,<test>,<PASS|FAIL>,<detail>
 *   MES,<module>,<grandeur>,<valeur>,<unite>
 *   INF,<texte libre>          (ignore par les outils)
 * N'utilise que des entiers (xil_printf n'affiche pas les flottants).
 */
#ifndef TP_LOG_H
#define TP_LOG_H

#include <stdint.h>

void tp_log_tst(const char *module, const char *test, int pass, const char *detail);
void tp_log_tst_hex(const char *module, const char *test, int pass, const char *label, uint32_t value);
/* valeur entiere */
void tp_log_mes(const char *module, const char *name, int32_t value, const char *unit);
/* valeur en milliemes : 12345 -> "12.345" */
void tp_log_mes_milli(const char *module, const char *name, int32_t value_milli, const char *unit);
/* horodatage EVT 64 bits (cycles de 10 ns), module 1..10, bit 0..3 */
void tp_log_evt(uint64_t ts, uint32_t module, uint32_t bit);
/* trame protegee : nbytes = 4 * LENGTH, digest = 32 octets */
void tp_log_frm(uint32_t w0, uint32_t w1, const uint8_t *cipher, uint32_t nbytes, const uint8_t digest[32]);
void tp_log_inf(const char *text);

#endif /* TP_LOG_H */
