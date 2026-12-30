/*
 * TP-SecureNode -- carte de registres du module 10 : FIJ, injecteur de fautes
 * Fichier : ip/10_fij/driver/tp_regs_10.h          (jalon S1, equipe 10)
 * Source  : CdC v2.4, CdC 10 sections 3 et 4. Base TP_BASE_FIJ = 0x43C9_0000.
 *
 * Contrat logiciel du module : utilise par notre pilote tp_10.c et par
 * l'application de campagne. Il doit rester identique au VHDL.
 *
 * Regle de nommage : TP10_REG_<NOM> pour un offset,
 *                    TP10_<REG>_<CHAMP>_SHIFT / _MASK pour un champ.
 */
#ifndef TP_REGS_10_H
#define TP_REGS_10_H

#include "tp_common.h"   /* adresses des slots, registres communs 0x00-0x10, TP_RD/TP_WR */

/* ========================================================================
 * 1. Identification
 *    ID (0x0C, commun) = 0x5450_0AVV : "TP", module 0x0A, version VV.
 *    VV = 0x00 signale un bouchon ; notre RTL livre la version 0x01.
 * ======================================================================== */
#define TP10_MODULE            TP_MOD_FIJ    /* 0x0A */
#define TP10_VERSION_MIN       0x01u
#define TP10_ID_EXPECTED       ((TP_ID_MAGIC << 16) | (TP10_MODULE << 8) | TP10_VERSION_MIN)  /* 0x54500A01 */

/* Cle d'armement (CdC 10 section 3) */
#define TP10_ARM_KEY_VALUE     0xFA17C0DEu

/* ========================================================================
 * 2. Registres communs : ce que CE module en fait
 *    (offsets et bits definis dans tp_common.h, ne pas les redefinir)
 *
 *  CONTROL (0x00, R/W)
 *    START      : efface DONE, lu 0
 *    SOFT_RESET : DESARME le FIJ, annule la cle, remet a 0 INJ_CNT, LAST_INJ,
 *                 DONE, ERROR, IRQ_PENDING ; garde les registres 0x20-0x34.
 *                 Ecrire 0x2 met aussi IRQ_EN, BYPASS et RANDOM a 0.
 *    IRQ_EN     : autorise la sortie irq quand IRQ_PENDING = 1
 *    BYPASS     : passage transparent force, aucune injection meme si arme
 *    ENABLE     : sans effet
 *    bit 5 ARM  : voir ci-dessous
 *    bit 6 RANDOM : voir ci-dessous
 *    bits 7..31 : non utilises, ecrire 0
 *
 *  STATUS (0x04, R)
 *    BUSY        : 1 pendant qu'une trame ciblee traverse le module
 *    DONE        : COLLANT, leve a chaque injection
 *    ERROR       : COLLANT, leve sur une trame malformee (MAGIC, TYPE,
 *                  LEN ou CHECKSUM faux, mauvais nombre de mots).
 *                  Aucune injection sur une trame malformee.
 *    IRQ_PENDING : leve par DONE ou ERROR ; irq = IRQ_PENDING ET IRQ_EN
 *    bit 8 ARMED : voir ci-dessous
 *    bits 9..15  : non utilises (lus 0)
 *
 *  IRQ_ACK (0x08, W1C) : 1 sur le bit 1/2/3 efface DONE/ERROR/IRQ_PENDING
 *    ex. : TP_WR(base, TP_REG_IRQ_ACK, TP_STS_DONE | TP_STS_IRQ_PENDING);
 * ======================================================================== */

/* CONTROL[5] ARM  R/W  reset 0
 *   Front montant (0 -> 1) : arme le FIJ SI la cle vient d'etre ecrite dans
 *   ARM_KEY ; sinon refuse (STATUS.ARMED reste 0). Ecrire 0 desarme.
 *   Apres un SOFT_RESET, ce bit peut rester lu 1 alors que le FIJ est desarme :
 *   l'etat reel est STATUS.ARMED. Pour armer : ARM = 0, puis la cle, puis ARM = 1.
 *   La cle s'ecrit en entier (32 bits), avec ARM = 0. */
#define TP10_CTRL_ARM_SHIFT    5u
#define TP10_CTRL_ARM_MASK     (1u << TP10_CTRL_ARM_SHIFT)

/* CONTROL[6] RANDOM  R/W  reset 0
 *   1 : mot et bit tires par le LFSR 32 bits charge avec SEED a l'armement.     */
#define TP10_CTRL_RANDOM_SHIFT 6u
#define TP10_CTRL_RANDOM_MASK  (1u << TP10_CTRL_RANDOM_SHIFT)

/* STATUS[8] ARMED  R  reset 0 : 1 quand le FIJ est arme. */
#define TP10_STS_ARMED_SHIFT   8u
#define TP10_STS_ARMED_MASK    (1u << TP10_STS_ARMED_SHIFT)

/* ========================================================================
 * 3. Registres specifiques (a partir de 0x20, alignes sur 32 bits)
 *    Offset  Nom          Acces  Reset  Description / effets de bord
 *    0x20    FAULT_MODE   R/W    0      [2:0] mode de faute (TP10_MODE_*)
 *    0x24    TGT_FRAME    R/W    0      trame visee, 0 = 1re trame apres armement
 *    0x28    TGT_WORD     R/W    0      [8:0] mot vise dans la trame, 0..258
 *    0x2C    TGT_BIT_DLY  R/W    0      [4:0] bit (mode 1) ou [15:0] cycles (mode 4)
 *    0x30    REPEAT       R/W    0      [15:0] 0 = une fois, K = toutes les K trames
 *    0x34    SEED         R/W    0      graine du LFSR (0 est remplace par 1)
 *    0x38    INJ_CNT      R      0      injections effectuees
 *    0x3C    LAST_INJ     R      0      derniere injection : SEQ, mot, bit
 *    0x40    ARM_KEY      W      --     cle d'armement, lu 0
 *    0x44+   --           --     --     non decode : lu 0, ecriture ignoree, OKAY
 *
 *    0x20-0x34 : ecriture IGNOREE tant que le FIJ est arme (pas de
 *                changement de cible pendant une campagne) ; desarmer d'abord.
 *    INJ_CNT   : 32 bits, revient a 0 apres 0xFFFFFFFF ; remis a 0 par reset et
 *                SOFT_RESET. Lecture sans effet de bord.
 *    Cible hors trame (TGT_WORD >= N + 3) : aucune injection sur cette trame.
 * ======================================================================== */
#define TP10_REG_FAULT_MODE    0x20u   /* R/W */
#define TP10_REG_TGT_FRAME     0x24u   /* R/W */
#define TP10_REG_TGT_WORD      0x28u   /* R/W */
#define TP10_REG_TGT_BIT_DLY   0x2Cu   /* R/W */
#define TP10_REG_REPEAT        0x30u   /* R/W */
#define TP10_REG_SEED          0x34u   /* R/W */
#define TP10_REG_INJ_CNT       0x38u   /* R   */
#define TP10_REG_LAST_INJ      0x3Cu   /* R   */
#define TP10_REG_ARM_KEY       0x40u   /* W   */
#define TP10_REG_LAST          TP10_REG_ARM_KEY

/* FAULT_MODE : [2:0] mode, [31:3] reserves. 7 = reserve, traite comme 0.
 * Memes valeurs que TP_FIJ_* de tp_drivers.h.                                 */
#define TP10_FAULT_MODE_SHIFT  0u
#define TP10_FAULT_MODE_MASK   (0x7u << TP10_FAULT_MODE_SHIFT)
#define TP10_MODE_NONE         0u   /* aucune faute                            */
#define TP10_MODE_BITFLIP      1u   /* inversion du bit TGT_BIT du mot vise    */
#define TP10_MODE_DROP         2u   /* suppression du mot vise                 */
#define TP10_MODE_DUP          3u   /* duplication du mot vise                 */
#define TP10_MODE_DELAY        4u   /* TVALID bas pendant D cycles avant le mot */
#define TP10_MODE_MAGIC        5u   /* corruption de l'octet MAGIC du mot 0    */
#define TP10_MODE_TRUNCATE     6u   /* TLAST anticipe sur le mot vise          */

/* TGT_FRAME : [31:0] */
#define TP10_TGT_FRAME_SHIFT   0u
#define TP10_TGT_FRAME_MASK    0xFFFFFFFFu

/* TGT_WORD : [8:0], [31:9] reserves */
#define TP10_TGT_WORD_SHIFT    0u
#define TP10_TGT_WORD_MASK     (0x1FFu << TP10_TGT_WORD_SHIFT)

/* TGT_BIT_DLY : le meme registre est lu selon le mode.
 *   mode 1 (bit)    : [4:0]  bit a inverser, 0..31
 *   mode 4 (retard) : [15:0] nombre de cycles D, 0..65535
 *   [31:16] reserves                                                          */
#define TP10_TGT_BIT_SHIFT     0u
#define TP10_TGT_BIT_MASK      (0x1Fu << TP10_TGT_BIT_SHIFT)
#define TP10_TGT_DLY_SHIFT     0u
#define TP10_TGT_DLY_MASK      (0xFFFFu << TP10_TGT_DLY_SHIFT)

/* REPEAT : [15:0], [31:16] reserves */
#define TP10_REPEAT_SHIFT      0u
#define TP10_REPEAT_MASK       (0xFFFFu << TP10_REPEAT_SHIFT)

/* SEED : [31:0] */
#define TP10_SEED_SHIFT        0u
#define TP10_SEED_MASK         0xFFFFFFFFu

/* LAST_INJ : [31:16] SEQ de la trame, [15:8] mot, [7:5] reserves, [4:0] bit.
 *   bit = 0 pour les modes autres que 1. Le champ mot garde les 8 bits de
 *   poids faible de l'indice (largeur fixee par le CdC) : mot 258 lu 2.       */
#define TP10_LAST_SEQ_SHIFT    16u
#define TP10_LAST_SEQ_MASK     (0xFFFFu << TP10_LAST_SEQ_SHIFT)
#define TP10_LAST_WORD_SHIFT   8u
#define TP10_LAST_WORD_MASK    (0xFFu << TP10_LAST_WORD_SHIFT)
#define TP10_LAST_BIT_SHIFT    0u
#define TP10_LAST_BIT_MASK     (0x1Fu << TP10_LAST_BIT_SHIFT)

/* Extraire un champ de LAST_INJ sans se tromper de decalage */
#define TP10_LAST_SEQ_OF(v)    (((v) & TP10_LAST_SEQ_MASK)  >> TP10_LAST_SEQ_SHIFT)
#define TP10_LAST_WORD_OF(v)   (((v) & TP10_LAST_WORD_MASK) >> TP10_LAST_WORD_SHIFT)
#define TP10_LAST_BIT_OF(v)    (((v) & TP10_LAST_BIT_MASK)  >> TP10_LAST_BIT_SHIFT)

/* ========================================================================
 * 4. Interruption et bus d'evenements evt_o[3:0]
 *    irq   : IRQ_F2P[10], ID GIC 86 (TP_IRQ_FIJ) ; niveau haut,
 *            IRQ_PENDING ET IRQ_EN ; acquitter par IRQ_ACK
 *    DONE  (bit 0) : impulsion quand la trame visee est entierement transmise
 *    ERROR (bit 1) : impulsion a la fin de chaque trame malformee
 *    ALERT (bit 2) : impulsion a chaque injection (horodatee par EVT, equipe 09)
 *    FRAME (bit 3) : impulsion a chaque trame transmise (TLAST en sortie)
 * ======================================================================== */

/* ========================================================================
 * 5. Flux AXI4-Stream
 *    Desarme ou BYPASS : passage transparent, trames non modifiees.
 *    Arme : seule la trame visee est modifiee, en respectant le protocole :
 *    contre-pression arbitraire supportee, TVALID jamais retire avant le
 *    transfert (le retard est applique AVANT de lever TVALID).
 * ======================================================================== */

#endif /* TP_REGS_10_H */
