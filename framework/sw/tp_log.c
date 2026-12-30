/*
 * TP-SecureNode -- libtp
 * Fichier : tp_log.c
 */
#include "tp_log.h"
#include "tp_platform.h"

static const char HEXD[] = "0123456789abcdef";

/* ecrit v en hexadecimal sur 'digits' chiffres dans buf (sans terminateur) */
static void hexn(char *buf, uint32_t v, int digits)
{
  for (int i = digits - 1; i >= 0; i--) {
    buf[i] = HEXD[v & 0xFu];
    v >>= 4;
  }
}

void tp_log_tst(const char *module, const char *test, int pass, const char *detail)
{
  tp_printf("TST,%s,%s,%s,%s\r\n", module, test, pass ? "PASS" : "FAIL", detail ? detail : "");
}

void tp_log_tst_hex(const char *module, const char *test, int pass, const char *label, uint32_t value)
{
  char h[9];
  hexn(h, value, 8);
  h[8] = 0;
  tp_printf("TST,%s,%s,%s,%s=0x%s\r\n", module, test, pass ? "PASS" : "FAIL", label, h);
}

void tp_log_mes(const char *module, const char *name, int32_t value, const char *unit)
{
  tp_printf("MES,%s,%s,%d,%s\r\n", module, name, (int)value, unit);
}

void tp_log_mes_milli(const char *module, const char *name, int32_t value_milli, const char *unit)
{
  char frac[4];
  uint32_t a = (value_milli < 0) ? (uint32_t)(-(int64_t)value_milli) : (uint32_t)value_milli;
  uint32_t f = a % 1000u;
  frac[0] = (char)('0' + f / 100u);
  frac[1] = (char)('0' + (f / 10u) % 10u);
  frac[2] = (char)('0' + f % 10u);
  frac[3] = 0;
  tp_printf("MES,%s,%s,%s%u.%s,%s\r\n", module, name, value_milli < 0 ? "-" : "", (unsigned)(a / 1000u), frac, unit);
}

void tp_log_evt(uint64_t ts, uint32_t module, uint32_t bit)
{
  char h[17];
  hexn(h, (uint32_t)(ts >> 32), 8);
  hexn(h + 8, (uint32_t)ts, 8);
  h[16] = 0;
  tp_printf("EVT,0x%s,%u,%u\r\n", h, (unsigned)module, (unsigned)bit);
}

void tp_log_frm(uint32_t w0, uint32_t w1, const uint8_t *cipher, uint32_t nbytes, const uint8_t digest[32])
{
  char buf[2 * 32 + 1];
  char h0[9], h1[9];
  hexn(h0, w0, 8); h0[8] = 0;
  hexn(h1, w1, 8); h1[8] = 0;
  tp_printf("FRM,%s,%s,", h0, h1);
  /* chiffre par paquets de 32 octets (ligne UART longue mais unique) */
  for (uint32_t i = 0; i < nbytes; i += 32u) {
    uint32_t n = (nbytes - i) < 32u ? (nbytes - i) : 32u;
    for (uint32_t j = 0; j < n; j++) {
      buf[2 * j]     = HEXD[cipher[i + j] >> 4];
      buf[2 * j + 1] = HEXD[cipher[i + j] & 0xFu];
    }
    buf[2 * n] = 0;
    tp_printf("%s", buf);
  }
  for (uint32_t j = 0; j < 32u; j++) {
    buf[2 * j]     = HEXD[digest[j] >> 4];
    buf[2 * j + 1] = HEXD[digest[j] & 0xFu];
  }
  buf[64] = 0;
  tp_printf(",%s\r\n", buf);
}

void tp_log_inf(const char *text)
{
  tp_printf("INF,%s\r\n", text);
}
