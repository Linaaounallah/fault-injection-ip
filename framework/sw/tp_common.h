/*
 * TP-SecureNode -- Projet fil rouge SoC IoT securise (ZedBoard Zynq-7000)
 * Fichier : tp_common.h
 * Role    : contrat commun cote logiciel (CdC v2.1, Partie I) :
 *           carte d'adresses, interruptions, registres communs, format TPF.
 * NE PAS MODIFIER sans accord de l'encadrant.
 */
#ifndef TP_COMMON_H
#define TP_COMMON_H

#include <stdint.h>

/* ------------------------------------------------------------------ adresses (CdC I.4) */
#define TP_SLOT_BASE(n)      (0x43C00000u + 0x00010000u * ((uint32_t)(n) - 1u))  /* n = 1..10 */
#define TP_BASE_AES          TP_SLOT_BASE(1)    /* 0x43C0_0000 */
#define TP_BASE_SHA          TP_SLOT_BASE(2)    /* 0x43C1_0000 */
#define TP_BASE_TGEN         TP_SLOT_BASE(3)    /* 0x43C2_0000 */
#define TP_BASE_SPI          TP_SLOT_BASE(4)    /* 0x43C3_0000 */
#define TP_BASE_ANOM         TP_SLOT_BASE(5)    /* 0x43C4_0000 */
#define TP_BASE_RLE          TP_SLOT_BASE(6)    /* 0x43C5_0000 */
#define TP_BASE_STREAMCTL    TP_SLOT_BASE(7)    /* 0x43C6_0000 */
#define TP_BASE_FILT         TP_SLOT_BASE(8)    /* 0x43C7_0000 */
#define TP_BASE_EVT          TP_SLOT_BASE(9)    /* 0x43C8_0000 */
#define TP_BASE_FIJ          TP_SLOT_BASE(10)   /* 0x43C9_0000 */
#define TP_BASE_DMA          0x40400000u        /* AXI DMA AMD */
#define TP_NUM_SLOTS         10

/* ------------------------------------------------------------------ numeros de module */
#define TP_MOD_AES        0x01u
#define TP_MOD_SHA        0x02u
#define TP_MOD_TGEN       0x03u
#define TP_MOD_SPI        0x04u
#define TP_MOD_ANOM       0x05u
#define TP_MOD_RLE        0x06u
#define TP_MOD_STREAMCTL  0x07u
#define TP_MOD_FILT       0x08u
#define TP_MOD_EVT        0x09u
#define TP_MOD_FIJ        0x0Au

/* ------------------------------------------------------------------ interruptions (ID GIC) */
#define TP_IRQ_DMA_MM2S   61u   /* IRQ_F2P[0]  */
#define TP_IRQ_DMA_S2MM   62u   /* IRQ_F2P[1]  */
#define TP_IRQ_AES        63u   /* IRQ_F2P[2]  */
#define TP_IRQ_SHA        64u   /* IRQ_F2P[3]  */
#define TP_IRQ_SPI        65u   /* IRQ_F2P[4]  */
#define TP_IRQ_ANOM       66u   /* IRQ_F2P[5]  */
#define TP_IRQ_FILT       67u   /* IRQ_F2P[6]  */
#define TP_IRQ_EVT        68u   /* IRQ_F2P[7]  */
#define TP_IRQ_TGEN       84u   /* IRQ_F2P[8]  */
#define TP_IRQ_RLE        85u   /* IRQ_F2P[9]  */
#define TP_IRQ_FIJ        86u   /* IRQ_F2P[10] */
#define TP_IRQ_STREAMCTL  87u   /* IRQ_F2P[11] */

/* ------------------------------------------------------------------ registres communs (CdC I.5) */
#define TP_REG_CONTROL    0x00u
#define TP_REG_STATUS     0x04u
#define TP_REG_IRQ_ACK    0x08u
#define TP_REG_ID         0x0Cu
#define TP_REG_SCRATCH    0x10u
#define TP_REG_USER       0x20u

#define TP_CTRL_START       (1u << 0)
#define TP_CTRL_SOFT_RESET  (1u << 1)
#define TP_CTRL_IRQ_EN      (1u << 2)
#define TP_CTRL_BYPASS      (1u << 3)
#define TP_CTRL_ENABLE      (1u << 4)

#define TP_STS_BUSY         (1u << 0)
#define TP_STS_DONE         (1u << 1)
#define TP_STS_ERROR        (1u << 2)
#define TP_STS_IRQ_PENDING  (1u << 3)

#define TP_ID_MAGIC         0x5450u
#define TP_ID_MAGIC_OF(id)  (((id) >> 16) & 0xFFFFu)
#define TP_ID_MODULE_OF(id) (((id) >> 8) & 0xFFu)
#define TP_ID_VERSION_OF(id) ((id) & 0xFFu)      /* 0x00 = bouchon */

/* Bus d'evenements evt_o[3:0] (CdC I.7) */
#define TP_EVT_DONE   0u
#define TP_EVT_ERROR  1u
#define TP_EVT_ALERT  2u
#define TP_EVT_FRAME  3u
#define TP_EVT_INDEX(module, bit) (4u * ((module) - 1u) + (bit))

/* ------------------------------------------------------------------ acces registres */
#define TP_REG32(base, off)   (*(volatile uint32_t *)((uintptr_t)(base) + (uintptr_t)(off)))
#define TP_RD(base, off)      (TP_REG32((base), (off)))
#define TP_WR(base, off, v)   (TP_REG32((base), (off)) = (uint32_t)(v))

/* ------------------------------------------------------------------ format TPF (CdC I.6) */
#define TPF_MAGIC            0xA5u
#define TPF_TYPE_SAMPLES     0x01u
#define TPF_TYPE_GENERIC     0x02u
#define TPF_TYPE_TEST        0x03u
#define TPF_MAX_PAYLOAD      256u
#define TPF_MAX_FRAME        (TPF_MAX_PAYLOAD + 3u)       /* mots */
#define TPF_FLAG_COMPRESSED  0x01u

#define TPF_W0(type, len)        ((TPF_MAGIC << 24) | (((uint32_t)(type) & 0xFFu) << 16) | ((uint32_t)(len) & 0xFFFFu))
#define TPF_W1(src, flags, seq)  ((((uint32_t)(src) & 0xFFu) << 24) | (((uint32_t)(flags) & 0xFFu) << 16) | ((uint32_t)(seq) & 0xFFFFu))
#define TPF_MAGIC_OF(w0)   (((w0) >> 24) & 0xFFu)
#define TPF_TYPE_OF(w0)    (((w0) >> 16) & 0xFFu)
#define TPF_LEN_OF(w0)     ((w0) & 0xFFFFu)
#define TPF_SRC_OF(w1)     (((w1) >> 24) & 0xFFu)
#define TPF_FLAGS_OF(w1)   (((w1) >> 16) & 0xFFu)
#define TPF_SEQ_OF(w1)     ((w1) & 0xFFFFu)

/* Echantillon capteur (TYPE 0x01) : [31:28] canal, [15:0] valeur signee */
#define TPF_SAMPLE(ch, v)  ((((uint32_t)(ch) & 0xFu) << 28) | ((uint32_t)(uint16_t)(int16_t)(v)))
#define TPF_SAMPLE_CH(w)   (((w) >> 28) & 0xFu)
#define TPF_SAMPLE_VAL(w)  ((int16_t)((w) & 0xFFFFu))

#endif /* TP_COMMON_H */
