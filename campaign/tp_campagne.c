/*
 * TP-SecureNode -- application de campagne du FIJ (equipe 10)
 * Fichier : ip/10_fij/campagne/tp_campagne.c
 *
 * Deroulement d'un scenario (specification, section 11.5) :
 *   desarmer, remettre a zero l'anti-rejeu du FILT, relever les compteurs,
 *   configurer et armer le FIJ, envoyer les trames du TGEN, vider le DMA et
 *   la FIFO de l'EVT, relever les compteurs, desarmer, comparer a l'attendu.
 *
 * Journal (CdC I.8) : une ligne INF qui decrit le scenario, des lignes MES
 * (compteurs, taux, latences) et une ligne TST (verdict). A la fin, la
 * matrice fautes -> detection en lignes "INF,MATRICE;..." (CSV, separateur ;).
 */
#include <string.h>
#include "tp_common.h"
#include "tp_platform.h"
#include "tp_log.h"
#include "tp_tpf.h"
#include "tp_campagne.h"

/* Graines de reference (specification, section 11.3) */
#define SEED_1  0x00000001u
#define SEED_2  0x12345678u
#define SEED_3  0xA5A5A5A5u
#define SEED_4  0xDEADBEEFu

#define ECART_TRAMES      200u       /* cycles entre deux trames du TGEN      */
#define ATTENTE_TRAME_US  100u       /* attente d'une trame DMA a chaque tour  */
#define SILENCE_MAX       50u        /* tours sans activite apres la fin TGEN  */
#define DELAI_SCENARIO_US 2000000u   /* garde-fou : 2 s par scenario           */
#define TOLERANCE_NS      200u       /* ecart admis sur le retard mesure       */
#define FILE_MAX          64u

/* Trame vue a la sortie du FIJ, en attente de la decision du FILT */
typedef struct {
  uint64_t ts[FILE_MAX];
  uint8_t  injectee[FILE_MAX];
  uint32_t tete, n;
} file_evt;

static const char *const CAUSE[TP_FILT_NB_CAUSES] = {
  "MAGIC", "LENGTH", "CHECKSUM", "TYPE", "SRC", "REPLAY"
};
static const char *const CAUSE_MIN[TP_FILT_NB_CAUSES] = {
  "magic", "length", "checksum", "type", "src", "replay"
};

/* N = 8 : mots 0 et 1 = en-tete, 2..9 = charge utile, 10 = CHECKSUM */
static const tp_scenario SCENARIOS[] = {
  /* id     nom                                mode             al mot bit/D graine  N   trames attendu */
  { "C00", "reference, FIJ desarme",           TP_FIJ_NONE,     0,  0,  0,   0,      8,   100, ATT_AUCUNE },
  { "C01", "bit inverse, charge utile",        TP_FIJ_BITFLIP,  0,  5,  5,   0,      8,   100, TP_FILT_DROP_CHECKSUM },
  { "C02", "bit inverse, MAGIC",               TP_FIJ_BITFLIP,  0,  0,  28,  0,      8,   100, TP_FILT_DROP_MAGIC },
  { "C03", "bit inverse, LENGTH",              TP_FIJ_BITFLIP,  0,  0,  1,   0,      8,   100, TP_FILT_DROP_LENGTH },
  { "C04", "bit inverse, TYPE",                TP_FIJ_BITFLIP,  0,  0,  17,  0,      8,   100, TP_FILT_DROP_CHECKSUM },
  { "C05", "bit inverse, SRC",                 TP_FIJ_BITFLIP,  0,  1,  24,  0,      8,   100, TP_FILT_DROP_CHECKSUM },
  { "C06", "bit inverse, SEQ",                 TP_FIJ_BITFLIP,  0,  1,  0,   0,      8,   100, TP_FILT_DROP_CHECKSUM },
  { "C07", "bit inverse, CHECKSUM",            TP_FIJ_BITFLIP,  0,  10, 31,  0,      8,   100, TP_FILT_DROP_CHECKSUM },
  { "C08", "bit inverse, charge utile N=1",    TP_FIJ_BITFLIP,  0,  2,  0,   0,      1,   100, TP_FILT_DROP_CHECKSUM },
  { "C09", "bit inverse, charge utile N=256",  TP_FIJ_BITFLIP,  0,  200, 13, 0,      256, 100, TP_FILT_DROP_CHECKSUM },
  { "C10", "suppression d'un mot",             TP_FIJ_DROP,     0,  3,  0,   0,      8,   100, TP_FILT_DROP_LENGTH },
  { "C11", "duplication d'un mot",             TP_FIJ_DUP,      0,  3,  0,   0,      8,   100, TP_FILT_DROP_LENGTH },
  { "C12", "troncature (TLAST anticipe)",      TP_FIJ_TRUNCATE, 0,  3,  0,   0,      8,   100, TP_FILT_DROP_LENGTH },
  { "C13", "corruption du MAGIC",              TP_FIJ_MAGIC,    0,  0,  0,   0,      8,   100, TP_FILT_DROP_MAGIC },
  { "C14", "retard D=0",                       TP_FIJ_DELAY,    0,  3,  0,   0,      8,   100, ATT_AUCUNE },
  { "C15", "retard D=1",                       TP_FIJ_DELAY,    0,  3,  1,   0,      8,   100, ATT_AUCUNE },
  { "C16", "retard D=25",                      TP_FIJ_DELAY,    0,  3,  25,  0,      8,   100, ATT_AUCUNE },
  { "C17", "retard D=100",                     TP_FIJ_DELAY,    0,  3,  100, 0,      8,   100, ATT_AUCUNE },
  { "A01", "bit inverse aleatoire, SEED_1",    TP_FIJ_BITFLIP,  1,  0,  0,   SEED_1, 8,   25,  ATT_UNE },
  { "A02", "bit inverse aleatoire, SEED_2",    TP_FIJ_BITFLIP,  1,  0,  0,   SEED_2, 8,   25,  ATT_UNE },
  { "A03", "bit inverse aleatoire, SEED_3",    TP_FIJ_BITFLIP,  1,  0,  0,   SEED_3, 8,   25,  ATT_UNE },
  { "A04", "bit inverse aleatoire, SEED_4",    TP_FIJ_BITFLIP,  1,  0,  0,   SEED_4, 8,   25,  ATT_UNE },
  { "A05", "suppression aleatoire, SEED_2",    TP_FIJ_DROP,     1,  0,  0,   SEED_2, 8,   25,  ATT_UNE },
  { "A06", "duplication aleatoire, SEED_2",    TP_FIJ_DUP,      1,  0,  0,   SEED_2, 8,   25,  ATT_UNE },
  { "A07", "troncature aleatoire, SEED_2",     TP_FIJ_TRUNCATE, 1,  0,  0,   SEED_2, 8,   25,  ATT_UNE },
};
#define NB_SCENARIOS (sizeof SCENARIOS / sizeof SCENARIOS[0])

static tp_resultat resultats[NB_SCENARIOS];
static int verdicts[NB_SCENARIOS];
static const char *raisons[NB_SCENARIOS];
/* Rejeu P01, garde pour la matrice */
static tp_resultat rejeu_res;
static int rejeu_ok;

/* Modules presents : sans eux, la mesure correspondante est sautee */
static int filt_ok, dma_ok, evt_ok, anom_ok;
/* 1 : ne pas effacer l'anti-rejeu du FILT au debut du scenario (rejeu) */
static int garder_rejeu;

/* ------------------------------------------------------------------------ */

static void pause_us(uint32_t us)
{
  tp_time_t t0 = tp_time_now();
  while (tp_time_us(t0, tp_time_now()) < us) {
  }
}

/* Hexadecimal sur 8 chiffres, ex. 00C0FFEE */
static const char *hex8(uint32_t v)
{
  static char buf[9];
  int i;
  for (i = 7; i >= 0; i--) {
    buf[i] = "0123456789ABCDEF"[v & 0xFu];
    v >>= 4;
  }
  buf[8] = '\0';
  return buf;
}

static void mes(const char *id, const char *grandeur, uint32_t v, const char *unite)
{
  tp_printf("MES,FIJ,%s.%s,%u,%s\r\n", id, grandeur, (unsigned)v, unite);
}

static uint32_t somme_drop(const tp_resultat *r)
{
  uint32_t i, s = 0;
  for (i = 0; i < TP_FILT_NB_CAUSES; i++) {
    s += r->drop[i];
  }
  return s;
}

static void file_mettre(file_evt *f, uint64_t ts, uint8_t injectee, tp_resultat *r)
{
  if (f->n == FILE_MAX) {
    r->evt_perdus++;
    return;
  }
  f->ts[(f->tete + f->n) % FILE_MAX] = ts;
  f->injectee[(f->tete + f->n) % FILE_MAX] = injectee;
  f->n++;
}

static int file_prendre(file_evt *f, uint64_t *ts, uint8_t *injectee)
{
  if (f->n == 0u) {
    return 0;
  }
  *ts = f->ts[f->tete];
  *injectee = f->injectee[f->tete];
  f->tete = (f->tete + 1u) % FILE_MAX;
  f->n--;
  return 1;
}

static void vider_evt(void)
{
  tp_evt e;
  uint32_t i;
  for (i = 0; i < 1024u && tp_evt_pop(&e) == TP_OK; i++) {
  }
}

/*
 * Pour chaque trame : TGEN FRAME (emise), FIJ ALERT (faute), FIJ FRAME
 * (sortie du FIJ), puis FILT ALERT (rejetee) ou FILT FRAME (acceptee).
 * L'EVT de l'equipe 09 ecrit d'abord l'evenement en attente de plus petit
 * indice : la decision du FILT (indices 30-31) peut sortir avant la FIJ FRAME
 * (39) de la meme trame, par exemple quand la faute touche le dernier mot.
 * On garde donc deux files, sorties du FIJ et decisions du FILT, et on les
 * apparie dans l'ordre des trames, sans supposer d'ordre entre elles.
 * Latence de detection = FILT ALERT - FIJ ALERT.
 */
typedef struct {
  file_evt tgen;       /* sorties du TGEN pas encore vues au FIJ */
  file_evt fij;        /* sorties du FIJ pas encore appariees    */
  file_evt filt;       /* decisions du FILT pas encore appariees */
  uint64_t ts_alerte;  /* derniere injection du FIJ              */
  uint8_t  alerte;     /* une injection attend sa FIJ FRAME      */
} suivi_evt;

static void apparier(suivi_evt *v, tp_resultat *r)
{
  uint64_t t_faute, t_decision;
  uint8_t injectee, rejetee;

  while (v->fij.n != 0u && v->filt.n != 0u) {
    file_prendre(&v->fij, &t_faute, &injectee);
    file_prendre(&v->filt, &t_decision, &rejetee);
    if (injectee && rejetee) {
      uint64_t l = t_decision - t_faute;
      r->lat_n++;
      r->lat_somme += l;
      if (l < r->lat_min) r->lat_min = l;
      if (l > r->lat_max) r->lat_max = l;
    }
  }
}

static void traiter_evt(const tp_evt *e, suivi_evt *v, tp_resultat *r)
{
  uint64_t t0;
  uint8_t inj;

  if (e->module == TP_MOD_TGEN && e->bit == TP_EVT_FRAME) {
    file_mettre(&v->tgen, e->ts, 0, r);
  } else if (e->module == TP_MOD_FIJ && e->bit == TP_EVT_ALERT) {
    v->ts_alerte = e->ts;
    v->alerte = 1;
  } else if (e->module == TP_MOD_FIJ && e->bit == TP_EVT_FRAME) {
    if (file_prendre(&v->tgen, &t0, &inj)) {
      r->tra_n++;
      r->tra_somme += e->ts - t0;
    }
    file_mettre(&v->fij, v->alerte ? v->ts_alerte : e->ts, v->alerte, r);
    v->alerte = 0;
  } else if (e->module == TP_MOD_FILT &&
             (e->bit == TP_EVT_ALERT || e->bit == TP_EVT_FRAME)) {
    file_mettre(&v->filt, e->ts, e->bit == TP_EVT_ALERT, r);
  }
  apparier(v, r);
}

/* Vide le DMA et l'EVT jusqu'a la fin du TGEN, puis jusqu'au silence.
 * tp_tgen_wait_done(0) attendrait jusqu'a 1 s (pilote 03) : on suit plutot
 * tp_tgen_frames_sent(), qui ne bloque pas. */
static void recevoir(tp_resultat *r, uint32_t trames)
{
  static suivi_evt v;
  tp_time_t t0 = tp_time_now();
  uint32_t silence = 0, k;
  const uint32_t *f;
  uint32_t nw;
  tp_evt e;
  int actif;

  memset(&v, 0, sizeof v);
  for (;;) {
    actif = 0;
    if (dma_ok && tp_dma_rx_get(&f, &nw, ATTENTE_TRAME_US) == TP_OK) {
      r->ddr++;
      if (tpf_check(f, nw) != TPF_OK) {
        r->ddr_bad++;
      } else {
        r->der_seq_ddr = (uint16_t)TPF_SEQ_OF(f[1]);
      }
      tp_dma_rx_release();
      actif = 1;
    } else if (!dma_ok) {
      pause_us(ATTENTE_TRAME_US);
    }
    for (k = 0; evt_ok && k < 64u && tp_evt_pop(&e) == TP_OK; k++) {
      traiter_evt(&e, &v, r);
      actif = 1;
    }

    if (actif) {
      silence = 0;
    } else if (tp_tgen_frames_sent() >= trames && ++silence >= SILENCE_MAX) {
      break;
    }
    if (tp_time_us(t0, tp_time_now()) > DELAI_SCENARIO_US) {
      r->delai_depasse = 1;
      break;
    }
  }
}

/* seq_force >= 0 : SEQ impose a la premiere trame (test de rejeu) */
static int executer(const tp_scenario *s, tp_resultat *r, int32_t seq_force)
{
  tp_filt_stats f0, f1;
  tp_tgen_cfg g;
  tp_fij_cfg c;
  uint32_t inj0, anom0 = 0, perdus0 = 0, i;
  int rc;

  memset(r, 0, sizeof *r);
  r->lat_min = UINT64_MAX;
  memset(&f0, 0, sizeof f0);
  memset(&f1, 0, sizeof f1);

  tp_fij_disarm();
  if (filt_ok) {
    if (!garder_rejeu) {
      tp_filt_reset_replay();
    }
    tp_filt_get_stats(&f0);
  }
  if (anom_ok) {
    anom0 = tp_anom_alert_count();
  }
  if (evt_ok) {
    vider_evt();
    perdus0 = tp_evt_overflows();
  }

  if (s->mode != TP_FIJ_NONE) {
    c.mode = s->mode;
    c.random = s->random;
    c.tgt_frame = 0;
    c.tgt_word = s->mot;
    c.tgt_bit_or_delay = s->bit_ou_d;
    c.repeat = 1;                      /* une faute dans chaque trame */
    c.seed = s->graine;
    rc = tp_fij_configure(&c);
    if (rc == TP_OK) {
      rc = tp_fij_arm();               /* verifie aussi STATUS.ARMED */
    }
    if (rc != TP_OK) {
      return rc;
    }
  }
  inj0 = tp_fij_count();

  memset(&g, 0, sizeof g);
  g.type = TPF_TYPE_GENERIC;
  g.src = TP_MOD_TGEN;
  g.length = s->n;
  g.pattern = TP_TGEN_PAT_COUNTER;
  g.seed = 1;
  g.gap = ECART_TRAMES;
  g.frame_count = s->trames;
  rc = tp_tgen_configure(&g);
  if (rc == TP_OK && seq_force >= 0) {
    rc = tp_tgen_set_seq_next((uint16_t)seq_force);
  }
  if (rc == TP_OK) {
    rc = tp_tgen_start();
  }
  if (rc != TP_OK) {
    tp_fij_disarm();
    return rc;
  }

  recevoir(r, s->trames);

  r->injectees = tp_fij_count() - inj0;
  if (r->injectees != 0u) {
    tp_fij_last(&r->der);
  }
  tp_fij_disarm();
  tp_tgen_stop();

  if (filt_ok && tp_filt_get_stats(&f1) == TP_OK) {
    r->pass = f1.pass - f0.pass;
    for (i = 0; i < TP_FILT_NB_CAUSES; i++) {
      r->drop[i] = f1.drop[i] - f0.drop[i];
    }
  }
  if (anom_ok) {
    r->anom = tp_anom_alert_count() - anom0;
  }
  if (evt_ok) {
    r->evt_perdus += tp_evt_overflows() - perdus0;
  }

  if (s->attendu >= 0) {
    r->detectees = r->drop[s->attendu];
  } else if (s->attendu == ATT_UNE) {
    r->detectees = somme_drop(r);
  }
  return TP_OK;
}

int tp_campagne_scenario(const tp_scenario *s, tp_resultat *r)
{
  if (s == NULL || r == NULL || s->n < 1u || s->n > 256u) {
    return TP_ERR_ARG;
  }
  return executer(s, r, -1);
}

/* ------------------------------------------------------------------------ */

/* Compare au resultat attendu. Ecrit la raison d'un echec dans *raison. */
static int juger(const tp_scenario *s, const tp_resultat *r, const char **raison)
{
  uint32_t drops = somme_drop(r);

  *raison = "conforme";
  if (r->delai_depasse) {
    *raison = "delai depasse";
    return 0;
  }
  if (s->mode == TP_FIJ_NONE && r->injectees != 0u) {
    *raison = "injection alors que le FIJ est desarme";
    return 0;
  }
  /* D = 0 : le compte de l'injection est laisse au RTL (spec. 11.4) */
  if (s->mode != TP_FIJ_NONE && !(s->mode == TP_FIJ_DELAY && s->bit_ou_d == 0u) &&
      r->injectees != s->trames) {
    *raison = "nombre d'injections different du nombre de trames";
    return 0;
  }
  if (!filt_ok) {
    *raison = "FILT absent (bouchon) : detection non mesuree";
    return 0;
  }
  if (s->attendu == ATT_AUCUNE) {
    if (drops != 0u || r->pass != s->trames) {
      *raison = "trames perdues ou rejetees";
      return 0;
    }
  } else {
    if (r->injectees == 0u) {
      *raison = "aucune injection : rien a detecter";
      return 0;
    }
    if (r->detectees != r->injectees) {
      *raison = "faute non detectee par la cause attendue";
      return 0;
    }
    if (drops != r->injectees || r->pass != s->trames - r->injectees) {
      *raison = "rejets en trop ou trames manquantes";
      return 0;
    }
  }
  if (dma_ok && (r->ddr != r->pass || r->ddr_bad != 0u)) {
    *raison = "trame invalide ou manquante en DDR";
    return 0;
  }
  return 1;
}

static void journaliser(const tp_scenario *s, const tp_resultat *r, int ok, const char *raison)
{
  uint32_t i;

  tp_printf("INF,%s %s : mode %u, aleatoire %u, mot %u, bit/D %u, graine 0x%s, N %u, trames %u\r\n",
            s->id, s->nom, (unsigned)s->mode, (unsigned)s->random, (unsigned)s->mot,
            (unsigned)s->bit_ou_d, hex8(s->graine), (unsigned)s->n, (unsigned)s->trames);
  mes(s->id, "injectees", r->injectees, "inj");
  if (s->attendu != ATT_AUCUNE) {
    mes(s->id, "detectees", r->detectees, "inj");
    if (r->injectees != 0u) {
      uint32_t t = (uint32_t)(((uint64_t)r->detectees * 1000u) / r->injectees);
      tp_printf("MES,FIJ,%s.taux,%u.%u,%s\r\n", s->id, (unsigned)(t / 10u), (unsigned)(t % 10u), "%");
    }
  }
  mes(s->id, "pass", r->pass, "trames");
  for (i = 0; i < TP_FILT_NB_CAUSES; i++) {
    tp_printf("MES,FIJ,%s.drop_%s,%u,trames\r\n", s->id, CAUSE_MIN[i], (unsigned)r->drop[i]);
  }
  if (dma_ok) {
    mes(s->id, "ddr", r->ddr, "trames");
    mes(s->id, "ddr_invalides", r->ddr_bad, "trames");
  }
  if (anom_ok) {
    mes(s->id, "anom", r->anom, "alertes");
  }
  if (r->injectees != 0u) {
    mes(s->id, "der_seq", r->der.seq, "");
    mes(s->id, "der_mot", r->der.word, "");
    mes(s->id, "der_bit", r->der.bit, "");
  }
  if (r->lat_n != 0u) {
    mes(s->id, "lat_det_moy", (uint32_t)TP_EVT_TICKS_TO_NS(r->lat_somme / r->lat_n), "ns");
    mes(s->id, "lat_det_min", (uint32_t)TP_EVT_TICKS_TO_NS(r->lat_min), "ns");
    mes(s->id, "lat_det_max", (uint32_t)TP_EVT_TICKS_TO_NS(r->lat_max), "ns");
  }
  if (r->tra_n != 0u) {
    mes(s->id, "traversee_moy", (uint32_t)TP_EVT_TICKS_TO_NS(r->tra_somme / r->tra_n), "ns");
  }
  if (r->evt_perdus != 0u) {
    tp_printf("INF,%s : %u evenement(s) EVT perdu(s), latences incompletes\r\n",
              s->id, (unsigned)r->evt_perdus);
  }
  if (s->attendu >= 0) {
    tp_printf("TST,FIJ,%s,%s,attendu DROP_%s : %u/%u detectees ; %s\r\n", s->id, ok ? "PASS" : "FAIL",
              CAUSE[s->attendu], (unsigned)r->detectees, (unsigned)r->injectees, raison);
  } else if (s->attendu == ATT_UNE) {
    tp_printf("TST,FIJ,%s,%s,attendu un rejet par faute : %u/%u detectees ; %s\r\n", s->id,
              ok ? "PASS" : "FAIL", (unsigned)r->detectees, (unsigned)r->injectees, raison);
  } else {
    tp_printf("TST,FIJ,%s,%s,attendu aucune perte : %u/%u trames acceptees ; %s\r\n", s->id,
              ok ? "PASS" : "FAIL", (unsigned)r->pass, (unsigned)s->trames, raison);
  }
}

/* Allongement de la traversee TGEN -> FIJ par rapport a C00, en ns.
 * Signe : la mesure peut tomber sous la reference. */
static int32_t retard_mesure(const tp_resultat *r, const tp_resultat *ref)
{
  return (int32_t)TP_EVT_TICKS_TO_NS(r->tra_somme / r->tra_n) -
         (int32_t)TP_EVT_TICKS_TO_NS(ref->tra_somme / ref->tra_n);
}

/* Retard : la traversee TGEN -> FIJ doit s'allonger de D x 10 ns */
static int verifier_retard(const tp_scenario *s, const tp_resultat *r, const tp_resultat *ref)
{
  int32_t mesure, attendu = (int32_t)(s->bit_ou_d * 10u), ecart;
  int ok;

  if (r->tra_n == 0u || ref->tra_n == 0u) {
    return 1;                                   /* pas d'EVT : rien a juger */
  }
  mesure = retard_mesure(r, ref);
  ecart = mesure > attendu ? mesure - attendu : attendu - mesure;
  ok = ecart <= (int32_t)TOLERANCE_NS;
  tp_printf("MES,FIJ,%s.retard_mesure,%d,ns\r\n", s->id, (int)mesure);
  tp_printf("TST,FIJ,%s.latence,%s,retard mesure %d ns pour %d ns attendus\r\n", s->id,
            ok ? "PASS" : "FAIL", (int)mesure, (int)attendu);
  return ok;
}

/* Meme graine deux fois : memes mots et bits vises, memes rejets (M-02) */
static int verifier_reproductibilite(void)
{
  static tp_resultat a, b;
  const tp_scenario *s = &SCENARIOS[19];        /* A02 : graine SEED_2 */
  int ok, i;

  if (executer(s, &a, -1) != TP_OK || executer(s, &b, -1) != TP_OK) {
    tp_log_tst("FIJ", "reproductibilite", 0, "scenario A02 non execute");
    return 0;
  }
  ok = a.injectees == b.injectees && a.der.word == b.der.word &&
       a.der.bit == b.der.bit && a.pass == b.pass;
  for (i = 0; i < TP_FILT_NB_CAUSES; i++) {
    ok = ok && a.drop[i] == b.drop[i];
  }
  tp_printf("TST,FIJ,reproductibilite,%s,graine 0x%s deux fois : derniere cible mot %u bit %u / mot %u bit %u\r\n",
            ok ? "PASS" : "FAIL", hex8(s->graine), (unsigned)a.der.word, (unsigned)a.der.bit,
            (unsigned)b.der.word, (unsigned)b.der.bit);
  return ok;
}

/* Rejeu (Annexe C) : sans FIJ, le TGEN renvoie le SEQ de la derniere trame */
static int verifier_rejeu(void)
{
  static const tp_scenario avant = { "P01", "rejeu, trames de depart", TP_FIJ_NONE, 0, 0, 0, 0, 8, 10, ATT_AUCUNE };
  static const tp_scenario rejeu = { "P01", "rejeu", TP_FIJ_NONE, 0, 0, 0, 0, 8, 1, TP_FILT_DROP_REPLAY };
  static tp_resultat r;
  int ok;

  if (!dma_ok || !filt_ok) {
    tp_log_tst("FIJ", "P01", 0, "rejeu non mesure : DMA ou FILT absent");
    return 0;
  }
  if (executer(&avant, &r, -1) != TP_OK || r.ddr == 0u) {
    tp_log_tst("FIJ", "P01", 0, "trames de depart non recues");
    return 0;
  }
  /* pas de remise a zero de l'anti-rejeu entre les deux envois */
  garder_rejeu = 1;
  ok = executer(&rejeu, &r, r.der_seq_ddr) == TP_OK && r.drop[TP_FILT_DROP_REPLAY] == 1u;
  garder_rejeu = 0;
  rejeu_res = r;
  rejeu_ok = ok;
  tp_printf("TST,FIJ,P01,%s,attendu DROP_REPLAY : %u/1 ; trame acceptee %u fois\r\n",
            ok ? "PASS" : "FAIL", (unsigned)r.drop[TP_FILT_DROP_REPLAY], (unsigned)r.pass);
  return ok;
}

/* ---------------------------------------------------- matrice fautes -> detection
 * Memes colonnes que docs/templates/matrice_fautes.xlsx, plus l'id, le mot, le
 * bit ou D et la graine (le mode d'emploi demande les parametres de chaque
 * scenario). Latence en cycles de 10 ns, comme dans le modele. */
static const char *const MODE[] = {
  "0 aucune", "1 bit", "2 suppression", "3 duplication", "4 retard", "5 MAGIC", "6 troncature"
};

/* Champ vise par le scenario */
static const char *champ(const tp_scenario *s)
{
  if (s->mode == TP_FIJ_NONE) {
    return "-";
  }
  if (s->random) {
    return "tire par le LFSR";
  }
  if (s->mode == TP_FIJ_MAGIC) {
    return "mot 0, MAGIC";
  }
  if (s->mode != TP_FIJ_BITFLIP) {
    return "mot vise";
  }
  if (s->mot == 0u) {
    return s->bit_ou_d >= 24u ? "MAGIC" : s->bit_ou_d >= 16u ? "TYPE" : "LENGTH";
  }
  if (s->mot == 1u) {
    return s->bit_ou_d >= 24u ? "SRC" : s->bit_ou_d >= 16u ? "FLAGS" : "SEQ";
  }
  return s->mot == (uint32_t)s->n + 2u ? "CHECKSUM" : "charge utile";
}

/* Colonne "observe" : ce que le FILT a fait, ou la raison de l'echec */
static void observe(const tp_scenario *s, const tp_resultat *r, int ok, const char *raison)
{
  uint32_t i;

  if (!ok) {
    tp_printf("%s", raison);
    return;
  }
  if (s->mode == TP_FIJ_DELAY && s->bit_ou_d == 0u) {
    tp_printf("aucune perte ; D = 0 non compte par le RTL");
  } else if (s->attendu == ATT_AUCUNE) {
    tp_printf("aucune perte, CNT_PASS = %u", (unsigned)r->pass);
    if (s->mode == TP_FIJ_DELAY && r->tra_n != 0u && resultats[0].tra_n != 0u) {
      tp_printf(", retard mesure %d ns", (int)retard_mesure(r, &resultats[0]));
    }
  } else {
    for (i = 0; i < TP_FILT_NB_CAUSES; i++) {
      if (r->drop[i] != 0u) {
        tp_printf("DROP_%s +%u ", CAUSE[i], (unsigned)r->drop[i]);
      }
    }
    tp_printf("; aucune trame fausse en DDR");
  }
}

static void ligne_matrice(const tp_scenario *s, const tp_resultat *r, int ok, const char *raison)
{
  uint32_t taux;
  const char *att = s->attendu >= 0 ? CAUSE[s->attendu] :
                    s->attendu == ATT_UNE ? "un rejet (cause libre)" : "aucune perte";

  tp_printf("INF,MATRICE;%s;%s;%s;%s;%u;%u;0x%s;%s;%u;", s->id, s->nom, MODE[s->mode], champ(s),
            (unsigned)s->mot, (unsigned)s->bit_ou_d, hex8(s->graine), att, (unsigned)r->injectees);
  if (s->attendu == ATT_AUCUNE || r->injectees == 0u) {
    tp_printf("-;-;");
  } else {
    taux = (uint32_t)(((uint64_t)r->detectees * 1000u) / r->injectees);
    tp_printf("%u;%u.%u;", (unsigned)r->detectees, (unsigned)(taux / 10u), (unsigned)(taux % 10u));
  }
  if (r->lat_n != 0u) {
    tp_printf("%u;", (unsigned)(r->lat_somme / r->lat_n));
  } else {
    tp_printf("-;");
  }
  tp_printf("%s;", ok ? "PASS" : "FAIL");
  observe(s, r, ok, raison);
  tp_printf("\r\n");
}

/* Lignes de l'Annexe C qui ne sont pas des scenarios du FIJ */
static void lignes_annexe_c(void)
{
  tp_printf("INF,MATRICE;P01;rejeu (SEQ deja vu);TGEN SEQ_NEXT;trame entiere;-;-;-;REPLAY;1;%u;%s;-;%s;",
            (unsigned)rejeu_res.drop[TP_FILT_DROP_REPLAY],
            rejeu_res.drop[TP_FILT_DROP_REPLAY] == 1u ? "100.0" : "0.0", rejeu_ok ? "PASS" : "FAIL");
  tp_printf("DROP_REPLAY +%u, trame acceptee %u fois\r\n",
            (unsigned)rejeu_res.drop[TP_FILT_DROP_REPLAY], (unsigned)rejeu_res.pass);
  tp_log_inf("MATRICE;D01;deux inversions, meme bit, deux mots;1 bit x2;charge utile;-;-;-;"
             "non detectee (limite du XOR);-;-;-;-;non realise;"
             "le FIJ vise un seul mot par trame : faute impossible a injecter, limite du XOR expliquee au rapport");
  tp_log_inf("MATRICE;X01;faute interne AES (extension);port AES;etat de ronde;-;-;-;"
             "PS : chiffre different de la reference;-;-;-;-;non realise;extension non traitee");
}

/* Valeurs au reset du FILT (tp_08_filt.vhd, equipe 08) */
#define FILT_REGLES_RESET  0u          /* toutes les regles coupees   */
#define FILT_TYPES_RESET   0x0000000Eu /* TYPE 1, 2, 3                */
#define FILT_SRCS_RESET    0x0000FFFFu /* SRC 0 a 15                  */
/* MASK_ALL de l'equipe 09 (tp_node_app.c) */
#define EVT_TOUTES_ENTREES 0x000000FFFFFFFFFFull

/* Fin de campagne : on laisse la chaine comme la trouve tp_node_app
 * (equipe 09). Les regles du FILT ne reviennent a 0 qu'au reset materiel. */
static void rendre_systeme(void)
{
  tp_fij_disarm();
  tp_tgen_stop();
  if (dma_ok) {
    tp_dma_rx_stop();
  }
  if (filt_ok) {
    tp_filt_set_rules(FILT_REGLES_RESET, FILT_TYPES_RESET, FILT_SRCS_RESET);
  }
  if (evt_ok) {
    tp_evt_init(EVT_TOUTES_ENTREES);
  }
  tp_log_inf("systeme rendu : FIJ desarme, TGEN et DMA arretes, regles FILT du reset, EVT sur 40 entrees");
}

int tp_campagne_executer(void)
{
  uint32_t i, echecs = 0;
  int rc;

  tp_log_inf("campagne FIJ : initialisation");
  rc = tp_fij_init();
  if (rc != TP_OK) {
    tp_log_tst("FIJ", "init", 0, "FIJ absent ou bouchon");
    return rc;
  }
  rc = tp_tgen_init();
  if (rc == TP_OK) {
    rc = tp_stream_init();
  }
  if (rc == TP_OK) {
    rc = tp_stream_select(TP_SRC_TGEN, 10000u);
  }
  if (rc != TP_OK) {
    tp_log_tst("FIJ", "init", 0, "TGEN ou STREAMCTL absent");
    return rc;
  }

  filt_ok = tp_filt_init() == TP_OK &&
            tp_filt_set_rules(TP_FILT_RULE_ALL,
                              (1u << TPF_TYPE_SAMPLES) | (1u << TPF_TYPE_GENERIC) | (1u << TPF_TYPE_TEST),
                              (1u << TP_MOD_TGEN) | (1u << TP_MOD_SPI) | (1u << TP_MOD_STREAMCTL)) == TP_OK;
  dma_ok = tp_dma_init() == TP_OK && tp_dma_rx_start() == TP_OK;
  evt_ok = tp_evt_init((1ull << TP_EVT_INDEX(TP_MOD_TGEN, TP_EVT_FRAME)) |
                       (1ull << TP_EVT_INDEX(TP_MOD_FIJ, TP_EVT_ALERT)) |
                       (1ull << TP_EVT_INDEX(TP_MOD_FIJ, TP_EVT_FRAME)) |
                       (1ull << TP_EVT_INDEX(TP_MOD_FILT, TP_EVT_ALERT)) |
                       (1ull << TP_EVT_INDEX(TP_MOD_FILT, TP_EVT_FRAME))) == TP_OK;
  anom_ok = tp_anom_init() == TP_OK;
  tp_printf("INF,modules : FILT %s, DMA %s, EVT %s, ANOM %s\r\n", filt_ok ? "oui" : "non",
            dma_ok ? "oui" : "non", evt_ok ? "oui" : "non", anom_ok ? "oui" : "non");

  for (i = 0; i < NB_SCENARIOS; i++) {
    const tp_scenario *s = &SCENARIOS[i];
    rc = executer(s, &resultats[i], -1);
    if (rc != TP_OK) {
      tp_printf("TST,FIJ,%s,FAIL,scenario non execute (code %d)\r\n", s->id, rc);
      verdicts[i] = 0;
      raisons[i] = "scenario non execute";
      echecs++;
      continue;
    }
    verdicts[i] = juger(s, &resultats[i], &raisons[i]);
    journaliser(s, &resultats[i], verdicts[i], raisons[i]);
    if (s->mode == TP_FIJ_DELAY && s->bit_ou_d != 0u &&
        !verifier_retard(s, &resultats[i], &resultats[0])) {
      verdicts[i] = 0;
      raisons[i] = "retard mesure hors tolerance";
    }
    if (!verdicts[i]) {
      echecs++;
    }
  }

  if (!verifier_reproductibilite()) {
    echecs++;
  }
  if (!verifier_rejeu()) {
    echecs++;
  }
  rendre_systeme();
  tp_log_inf("double inversion (meme bit, deux mots) : non realisable, le FIJ vise un seul mot par trame");

  tp_log_inf("MATRICE;id;faute;mode FIJ;cible;mot;bit ou D;graine;detection attendue;"
             "injections;detectees;taux (%);latence detection (cycles);verdict;observe / commentaire");
  for (i = 0; i < NB_SCENARIOS; i++) {
    ligne_matrice(&SCENARIOS[i], &resultats[i], verdicts[i], raisons[i]);
  }
  lignes_annexe_c();
  tp_printf("TST,FIJ,campagne,%s,%u echec(s)\r\n", echecs ? "FAIL" : "PASS", (unsigned)echecs);
  return (int)echecs;
}
