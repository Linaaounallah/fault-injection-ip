
# Plan de tests — équipe 10 — FIJ (injecteur de fautes)

**Module :** Injecteur de fautes contrôlé (FIJ), slot 10, base `0x43C9_0000`, ID attendu `0x54500A01`  
**Équipe :** projet réalisé en équipe de 3 personnes  
**Version du plan :** jalon S1 — aucun test exécuté, tous les statuts sont « à faire »  
**Cohérence :** ce plan suit la carte de registres `ip/10_fij/driver/tp_regs_10.h`.

## 1. Sources des exigences

- CdC commun v2.4 : section I.2 (transparence, BYPASS), I.3 (ressources, timing), I.5 (registres communs), I.6 (AXI4-Stream, format TPF), I.7 (événements).
- CdC 10 : section 2 (interfaces), 3 (modes, ciblage, armement), 4 (registres), 8 (tests obligatoires), 9 (critères d'acceptation).
- Annexe C : matrice fautes → détection attendue.
- `tp_regs_10.h` : choix de conception du module (valeurs de reset, ARMED, écriture ignorée quand armé, etc.).

## 2. Notations

- TPF : trame de N + 3 mots (mot 0 = MAGIC/TYPE/LENGTH, mot 1 = SRC/FLAGS/SEQ, mots 2 à N+1 = charge utile, mot N+2 = CHECKSUM avec TLAST).
- `k`, `w`, `b` : valeurs de `TGT_FRAME`, `TGT_WORD`, `TGT_BIT_DLY`. `D` : retard en cycles (10 ns par cycle à 100 MHz).
- « Armer » = écrire `0xFA17C0DE` dans `ARM_KEY`, puis `CONTROL[5]` de 0 à 1. Le résultat se lit dans `STATUS.ARMED` (bit 8). La configuration (`0x20`–`0x34`) se fait avant l'armement.
- Où : `sim` = testbench du module ; `sim système` = tb_tp_system avec FILT/ANOM/EVT ; `carte` = ZedBoard (à partir de S3).

## 3. Tableau des tests

| ID | Exigence (réf.) | Ce qu'on vérifie | Stimulus (entrée, réglages) | Résultat attendu = critère PASS | Où | Sem. | Statut |
|---|---|---|---|---|---|---|---|
| R-01 | I.5 ID | Identification | Lire ID ; écrire `0xFFFFFFFF` ; relire | `0x54500A01` les deux fois | sim + carte | S2/S3 | à faire |
| R-02 | I.5 SCRATCH | SCRATCH | Écrire `0xCAFE1234` ; puis `0xAB` avec WSTRB = `0001` | Relu `0xCAFE1234` puis `0xCAFE12AB` | sim + carte | S2/S3 | à faire |
| R-03 | I.5 non décodés | Réservés et non décodés | Lire/écrire `0x14`, `0x44`, `0xFFC` | Lecture `0x00000000`, écriture sans effet, réponse OKAY | sim + carte | S2/S3 | à faire |
| R-04 | 4, tp_regs_10.h | Valeurs au reset | Après reset : lire `0x00`, `0x04`, `0x20`–`0x44` | Tout à 0 (`FAULT_MODE`, `TGT_*`, `REPEAT`, `SEED`, `INJ_CNT`, `LAST_INJ`) ; `STATUS.ARMED` = 0 ; `ERROR` = 0 ; `ARM_KEY` lu 0 ; bits non utilisés (`CONTROL[7]`, `STATUS[15:9]`) lus 0 | sim | S2 | à faire |
| R-05 | 4 R/W | Registres R/W et masques | Écrire `0xFFFFFFFF` puis relire `FAULT_MODE`, `TGT_WORD`, `TGT_BIT_DLY`, `REPEAT` ; valeurs variées sur `TGT_FRAME`, `SEED` ; écrire dans `INJ_CNT`, `LAST_INJ` | Seuls les bits définis sont mémorisés (`FAULT_MODE[2:0]`, `TGT_WORD[8:0]`, `TGT_BIT_DLY[15:0]`, `REPEAT[15:0]`) ; registres R inchangés | sim + carte | S2/S3 | à faire |
| R-06 | tp_regs_10.h | Configuration figée quand armé | Armer, puis écrire `0x20`–`0x34` ; désarmer ; réécrire | Écritures ignorées tant qu'armé (relecture inchangée) ; prises en compte après désarmement | sim | S2 | à faire |
| F-01 | I.2, 8 | Transparence désarmé | 1 000 trames TGEN, FIJ désarmé, avec `FAULT_MODE` = 1 à 6 successivement configurés | Sortie = entrée bit à bit, `INJ_CNT` = 0, aucune impulsion ALERT (aucune injection involontaire) | sim + carte | S2/S3 | à faire |
| F-02 | 3, 8 | Armement impossible sans la bonne clé (test négatif) | (a) ARM sans clé ; (b) clé erronée `0x12345678` puis ARM ; (c) clé écrite après ARM | `STATUS.ARMED` = 0 dans les 3 cas, `INJ_CNT` = 0, sortie = entrée | sim + carte | S2/S3 | à faire |
| F-03 | 3 | Armement avec la bonne clé | Clé `0xFA17C0DE`, ARM, `FAULT_MODE` = 1, `k` = 0 | `STATUS.ARMED` = 1 ; injection sur la trame ciblée, `INJ_CNT` = 1 | sim | S2 | à faire |
| F-04 | 3 mode 1 | Inversion d'un bit | `k` = 2, `w` = 3, `b` = 5, trame N = 8 | Seul le bit 5 du mot 3 inversé ; autres mots identiques ; `LAST_INJ` = {SEQ, 3, 5} | sim | S2 | à faire |
| F-05 | 3 mode 2 | Suppression d'un mot | `k` = 1, `w` = 4 | Sortie de N + 2 mots ; mot 4 absent, les autres dans l'ordre ; TLAST une seule fois, sur le dernier mot | sim | S2 | à faire |
| F-06 | 3 mode 3 | Duplication d'un mot | `k` = 1, `w` = 4 | Sortie de N + 4 mots ; mot 4 présent deux fois consécutives ; TLAST une seule fois | sim | S2 | à faire |
| F-07 | 3 mode 4 | Retard | `k` = 1, `w` = 4, `D` = 25 | Mots 0 à 3 sans pause ; TVALID bas pendant 25 cycles avant le mot 4 ; aucun mot perdu, trame identique à l'entrée | sim | S2 | à faire |
| F-08 | 3 mode 5 | Corruption du MAGIC | `k` = 1, mode 5 | Seul l'octet [31:24] du mot 0 change (valeur ≠ `0xA5`) ; reste de la trame inchangé | sim | S2 | à faire |
| F-09 | 3 mode 6 | Troncature | `k` = 1, `w` = 5, N = 10 | TLAST levé sur le mot 5 ; sort des mots restants selon la règle figée (section 6, point 1) | sim | S2 | à faire |
| F-10 | I.2, tp_regs_10.h | BYPASS prioritaire | Armer, `BYPASS` = 1, modes 1 à 6 | Aucune injection, `INJ_CNT` = 0, sortie = entrée | sim | S2 | à faire |
| L-01 | 3 | Ciblage de la trame | `k` = 0 puis `k` = 3, 8 trames consécutives | Seule la trame `k` après armement est modifiée, `INJ_CNT` = 1 | sim | S2 | à faire |
| L-02 | 3, tp_regs_10.h | Mots et bits extrêmes | `w` = 0, 1, N+1, N+2 ; `b` = 0 et 31 ; `w` = 258 avec N = 256 ; `w` ≥ N + 3 (hors trame) | Injection exactement là où demandé ; `LAST_INJ` mot = 2 pour `w` = 258 (8 bits) ; hors trame : aucune injection, `INJ_CNT` inchangé | sim | S2 | à faire |
| L-03 | I.6 | Tailles de trame limites | Trames N = 1 et N = 256 avec les modes 1 à 6 | Résultat conforme à F-04 à F-09, aucune violation de protocole | sim | S2 | à faire |
| L-04 | 3 | Répétition | `REPEAT` = 0 puis `REPEAT` = 4, 20 trames | `REPEAT` = 0 : une injection ; `REPEAT` = 4 : trames `k`, `k`+4, `k`+8, … ; `INJ_CNT` exact | sim | S2 | à faire |
| S-01 | I.6 | Contre-pression, désarmé | TVALID 70 %, TREADY 60 % aléatoire, trames de longueurs variées | Sortie = entrée, 0 violation du moniteur TPF | sim | S2 | à faire |
| S-02 | I.6, 8 | Contre-pression, armé | Modes 1 à 6 avec TREADY aléatoire et TREADY bloqué ≥ 1 000 cycles pendant l'injection | Aucun mot perdu ou dupliqué hors faute ; TDATA et TLAST stables tant que TVALID = 1 et TREADY = 0 | sim | S2 | à faire |
| S-03 | 3 | Conformité du retard | `D` = 0, 1, 100, TREADY aléatoire | TVALID bas pendant `D` cycles, ne dépend jamais de TREADY, jamais retiré avant le transfert ; aucun transfert parasite | sim | S2 | à faire |
| E-01 | I.6, tp_regs_10.h | Entrée malformée | Trame sans TLAST à la bonne place, MAGIC invalide, FIJ désarmé puis armé | Trame transmise sans modification propre au FIJ ; `STATUS.ERROR` = 1 ; impulsion d’un cycle sur `evt_o[1]` (ERROR) ; trame suivante intacte (resynchronisation sur TLAST) | sim | S2 | à faire |
| X-01 | I.2, 8 | Reset désarme | Armer, puis `aresetn` bas | `STATUS.ARMED` = 0, FIJ transparent, tous les registres à leur valeur de reset | sim + carte | S2/S3 | à faire |
| X-02 | tp_regs_10.h | SOFT_RESET | Configurer, armer, effectuer une injection ; cas A : écrire `0x02` dans CONTROL ; cas B : répéter le scénario puis écrire `0x6E` dans CONTROL | Dans les deux cas : `ARMED` = 0, clé annulée, `INJ_CNT`, `LAST_INJ`, `DONE`, `ERROR`, `IRQ_PENDING` à 0 ; registres `0x20`–`0x34` conservés. Cas A : `IRQ_EN`, `BYPASS`, `RANDOM` et `ARM` à 0. Cas B : `IRQ_EN`, `BYPASS`, `RANDOM` et `ARM` à 1 car écrits en même temps que SOFT_RESET ; `ARMED` reste à 0. Réarmement dans l’ordre `ARM = 0`, clé correcte, `ARM = 1` | sim | S2 | à faire |
| X-03 | 8 | Reset en cours d'injection | `aresetn` bas au milieu d'un retard, puis au milieu d'une trame | Trame suivante intacte, FIJ désarmé, compteurs à 0 | sim | S2 | à faire |
| V-01 | I.7, 2 | Événement ALERT | Une injection, puis `REPEAT` = 2 sur 10 trames | Une impulsion d'un cycle sur `evt_o[2]` par injection, aucune sans injection | sim | S2 | à faire |
| V-02 | 2, tp_regs_10.h | DONE, IRQ et acquittement | `IRQ_EN` = 1, une injection, puis `IRQ_ACK` = `0x0A` ; idem avec `IRQ_EN` = 0 | `DONE` collant et `IRQ_PENDING` levés à l'injection ; `irq` = `IRQ_PENDING` ET `IRQ_EN` ; tout retombe après acquittement ; `BUSY` = 1 pendant la trame ciblée | sim + carte | S2/S3 | à faire |
| V-03 | I.7, tp_regs_10.h | Autres événements | Une trame ciblée puis plusieurs trames | `evt_o[0]` : impulsion à la fin de la trame visée ; `evt_o[3]` : impulsion à chaque trame transmise ; `evt_o[1]` : jamais | sim | S2 | à faire |
| M-01 | 4, 8 | `INJ_CNT` et `LAST_INJ` | Campagne de 100 injections | `INJ_CNT` = 100 ; `LAST_INJ` = SEQ, mot et bit de la dernière injection, comparé au journal | sim + carte | S2/S4 | à faire |
| M-02 | 8 | Reproductibilité | `RANDOM` = 1, même `SEED`, 2 campagnes ; puis `SEED` = 0 ; puis une autre graine | Mêmes injections (trame, mot, bit) bit à bit, égales au modèle de référence ; `SEED` = 0 se comporte comme 1 ; autre graine → autre séquence | sim + carte | S2/S5 | à faire |
| M-03 | Annexe C | Matrice de détection (section 4) | Pour chaque ligne du tableau section 4 : ≥ 100 injections, règles FILT activées | Réaction observée = attendue ; taux = détectées / injectées, calculé par ligne | sim système + carte | S3/S5 | à faire |
| M-04 | Annexe C, I.6 | Double inversion non détectée | Deux inversions du même bit dans deux mots d'une même trame (section 6, point 2) | Trame acceptée (`CNT_PASS` + 1), aucun DROP ; écart vu par le PS par comparaison au TGEN | sim système | S5 | à faire |
| M-05 | 8 | Latence du retard | Campagne `D` = 0 puis `D` = 100 | Aucune perte, `CNT_PASS` inchangé, latence accrue de 100 cycles (≈ 1 µs) mesurée par EVT | sim système + carte | S5 | à faire |
| M-06 | Annexe C | Latence de détection | Horodatage EVT entre ALERT FIJ (entrée 38) et ALERT FILT (entrée 30) | Latence en cycles pour chaque faute, rapportée avec N | sim système + carte | S5 | à faire |
| M-07 | I.3 | Ressources et timing | Synthèse Vivado du module | LUT ≤ 3 000, WNS ≥ 0 à 100 MHz, latence du FIJ transparent mesurée en cycles | Vivado | S3 | à faire |

## 4. Détection attendue (Annexe C)

| Faute injectée | Cible | Détection attendue | Preuve |
|---|---|---|---|
| Inversion d'un bit (mode 1) | Charge utile | FILT : CHECKSUM | `DROP_CHECKSUM` + 1, événement FILT ALERT |
| Inversion d'un bit (mode 1) | Mot 0, champ MAGIC | FILT : MAGIC | `DROP_MAGIC` + 1 |
| Inversion d'un bit (mode 1) | Champ LENGTH | FILT : LENGTH | `DROP_LENGTH` + 1 |
| Inversion d'un bit (mode 1) | Champ TYPE, SRC ou SEQ | FILT : CHECKSUM (contrôlé avant TYPE et SRC) | `DROP_CHECKSUM` + 1 |
| Deux inversions, même bit, deux mots | Charge utile | Non détectée (limite du XOR) | Trame acceptée ; écart vu par le PS |
| Suppression d'un mot (mode 2) | Quelconque | FILT : LENGTH | `DROP_LENGTH` + 1 |
| Duplication d'un mot (mode 3) | Quelconque | FILT : LENGTH | `DROP_LENGTH` + 1 |
| Troncature (mode 6) | Quelconque | FILT : LENGTH | `DROP_LENGTH` + 1 |
| Retard de D cycles (mode 4) | Quelconque | Aucune perte attendue | Latence accrue mesurée par EVT, `CNT_PASS` inchangé |
| Corruption du MAGIC (mode 5) | Mot 0 | FILT : MAGIC | `DROP_MAGIC` + 1 |

Remarques :
- FILT contrôle dans l'ordre MAGIC, LENGTH, CHECKSUM, TYPE, SRC, REPLAY et enregistre la première cause ; les règles correspondantes doivent être activées dans `RULE_EN`.
- Le mode 5 est rattaché à `DROP_MAGIC` par déduction (l'Annexe C ne le cite pas explicitement).
- Le rejeu (`DROP_REPLAY`) et la faute interne AES de l'Annexe C ne dépendent pas du FIJ : hors périmètre de ce plan.

## 5. Outils et vecteurs

- Trames TPF valides générées par TGEN (équipe 03) ou par `tools/tpf_tool.py`, avec N = 1, 8 et 256 et CHECKSUM correct ; fichiers de vecteurs dans `vectors/`.
- Modèle de référence Python ou C : applique à la trame d'entrée la faute décrite (mode, `k`, `w`, `b`, `D`, `REPEAT`, `SEED`) et produit la trame de sortie attendue ; le testbench compare mot à mot.
- Pour chaque scénario on journalise : mode, `k`, `w`, `b` ou `D`, `REPEAT`, `SEED`, nombre d'injections, détections FILT et ANOM, événements EVT.
- Les messages d'erreur du testbench citent l'ID du test (ex. `F-05 mot supprime`).

## 6. Couverture et points ouverts

Exigences du CdC 10 section 8 :

| Exigence | Tests |
|---|---|
| Désarmé après reset | X-01, X-02, X-03 |
| Impossible à armer sans la clé (test négatif) | F-02 |
| Scénario reproductible (même graine → mêmes injections) | M-02 |
| Réaction attendue vs observée, taux de détection | M-03, M-06 |
| Mode retard : aucune perte, latence mesurée par EVT | F-07, S-03, M-05 |
| Fautes non détectées, rapport honnête | M-04 |
| Aucune injection involontaire | F-01, F-10 |
| Conformité AXI4-Stream sous faute | S-01 à S-03, L-03 |

Points encore ouverts (à confirmer avec l'encadrant) :

1. **Troncature, suppression et duplication du dernier mot** : sort des mots restants après un TLAST anticipé, et position de TLAST si on supprime ou duplique le dernier mot. À figer pour garder un seul TLAST par trame (F-05, F-06, F-09, L-02).
2. **Double inversion (M-04)** : les registres ne permettent qu'un seul `TGT_WORD` par injection. Seconde cible, ou trame fautive forgée avec TGEN ou `tpf_tool.py` ?
3. **Mode 5** : l'octet MAGIC est « modifié » — par inversion d'un bit, par valeur fixe ? Nécessaire pour F-08.
4. **`SEED` = 0** : relecture du registre (0 ou 1) à préciser (M-02).

Tests impossibles en simulation seule : mesures de latence réelles et reproductibilité sur carte (M-02, M-05, M-06), qui exigent le build intégré (S3 et après).
