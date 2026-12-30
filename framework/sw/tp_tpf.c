/*
 * TP-SecureNode -- libtp
 * Fichier : tp_tpf.c
 */
#include "tp_tpf.h"

uint32_t tpf_checksum(const uint32_t *w, uint32_t n)
{
  uint32_t c = 0;
  for (uint32_t i = 0; i < n; i++) {
    c ^= w[i];
  }
  return c;
}

uint32_t tpf_build(uint32_t *out, uint8_t type, uint8_t src, uint16_t seq, uint8_t flags,
                   const uint32_t *payload, uint32_t len)
{
  if (len < 1u || len > TPF_MAX_PAYLOAD) {
    return 0;
  }
  out[0] = TPF_W0(type, len);
  out[1] = TPF_W1(src, flags, seq);
  for (uint32_t i = 0; i < len; i++) {
    out[2 + i] = payload[i];
  }
  out[len + 2] = tpf_checksum(out, len + 2);
  return len + 3;
}

int tpf_check(const uint32_t *frame, uint32_t nwords)
{
  int err = TPF_OK;
  uint32_t len;

  if (nwords < 4u) {
    return TPF_ERR_SIZE;
  }
  if (TPF_MAGIC_OF(frame[0]) != TPF_MAGIC) {
    err |= TPF_ERR_MAGIC;
  }
  len = TPF_LEN_OF(frame[0]);
  if (len < 1u || len > TPF_MAX_PAYLOAD || len + 3u != nwords) {
    err |= TPF_ERR_LENGTH;
  }
  if (tpf_checksum(frame, nwords - 1u) != frame[nwords - 1u]) {
    err |= TPF_ERR_CHECKSUM;
  }
  return err;
}

const char *tpf_err_str(int err)
{
  switch (err) {
    case TPF_OK:           return "ok";
    case TPF_ERR_MAGIC:    return "magic";
    case TPF_ERR_LENGTH:   return "length";
    case TPF_ERR_CHECKSUM: return "checksum";
    case TPF_ERR_SIZE:     return "taille";
    default:               return "multiple";
  }
}

void tp_ctr_block(uint8_t src, uint16_t seq, uint32_t block_index, uint32_t blk[4])
{
  blk[0] = ((uint32_t)src << 24) | ((uint32_t)seq << 8);
  blk[1] = 0;
  blk[2] = 0;
  blk[3] = block_index;
}

void tp_words_to_bytes(const uint32_t *w, uint32_t nwords, uint8_t *out)
{
  for (uint32_t i = 0; i < nwords; i++) {
    out[4 * i + 0] = (uint8_t)(w[i] >> 24);
    out[4 * i + 1] = (uint8_t)(w[i] >> 16);
    out[4 * i + 2] = (uint8_t)(w[i] >> 8);
    out[4 * i + 3] = (uint8_t)(w[i]);
  }
}
