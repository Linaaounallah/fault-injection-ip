/*
 * TP-SecureNode -- libtp
 * Fichier : tp_tpf.h
 * Role    : construction / verification des trames TPF (CdC I.6) et bloc
 *           compteur AES-CTR du projet (CdC I.2, CdC 01).
 */
#ifndef TP_TPF_H
#define TP_TPF_H

#include <stdint.h>
#include "tp_common.h"

/* Codes d'erreur de tpf_check (masque) */
#define TPF_OK            0x00
#define TPF_ERR_MAGIC     0x01
#define TPF_ERR_LENGTH    0x02   /* LENGTH hors [1,256] ou incoherent avec la taille */
#define TPF_ERR_CHECKSUM  0x04
#define TPF_ERR_SIZE      0x08   /* moins de 4 mots */

/* XOR des n mots */
uint32_t tpf_checksum(const uint32_t *w, uint32_t n);

/* Construit une trame dans out[] (taille >= len + 3). Renvoie le nombre total
 * de mots (len + 3), ou 0 si len hors [1, 256]. */
uint32_t tpf_build(uint32_t *out, uint8_t type, uint8_t src, uint16_t seq, uint8_t flags,
                   const uint32_t *payload, uint32_t len);

/* Verifie une trame de nwords mots (TLAST sur le dernier). Renvoie TPF_OK ou un masque. */
int tpf_check(const uint32_t *frame, uint32_t nwords);

/* Texte court decrivant un masque d'erreurs */
const char *tpf_err_str(int err);

/* Bloc compteur AES-CTR du projet (16 octets, en 4 mots, octet 0 = bits [31:24] du mot 0) :
 *   SRC (1 o) || SEQ (2 o, gros-boutiste) || 9 octets nuls || index de bloc (4 o, gros-boutiste)
 * ATTENTION : (SRC, SEQ) ne doit jamais se repeter sous la meme cle (rebouclage de SEQ !). */
void tp_ctr_block(uint8_t src, uint16_t seq, uint32_t block_index, uint32_t blk[4]);

/* Conversion mots -> octets gros-boutiste (convention de serialisation du projet) */
void tp_words_to_bytes(const uint32_t *w, uint32_t nwords, uint8_t *out);

#endif /* TP_TPF_H */
