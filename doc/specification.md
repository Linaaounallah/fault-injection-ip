# Spécification fonctionnelle — Équipe 10 — FIJ

**Projet :** TP-SecureNode — Nœud IoT sécurisé sur ZedBoard Zynq-7000

**Module :** 10 — FIJ (Fault Injector, injecteur de fautes contrôlé)

**Équipe :** projet réalisé en équipe de 3 personnes

**Référence :** Cahier des charges v2.4, Partie I, CdC 10 et Annexe C.



---

## 1. Contexte du projet

TP-SecureNode est un nœud IoT sécurisé. Il reçoit des données provenant d'un capteur ou d'un générateur de test, les transmet à travers une chaîne de blocs matériels assurant la vérification d'intégrité, la détection d'anomalies et la compression, puis les dépose en mémoire où le processeur les chiffre avant leur transmission.

La robustesse de cette chaîne de traitement doit être vérifiée en présence de corruptions et de perturbations du flux de données.

## 2. Rôle du module FIJ

Le FIJ modifie volontairement des trames de manière contrôlée et reproductible afin de mesurer la capacité du système à détecter les fautes.

Il modélise une corruption du lien entre la source et le système de traitement.

Ses principaux objectifs sont :

- Injecter six types de fautes dans les trames TPF.
- Permettre un ciblage déterministe ou pseudo-aléatoire.
- Garantir l'absence d'injection involontaire.
- Respecter le protocole AXI4-Stream.
- Permettre la reproduction des scénarios de test.
- Mesurer la capacité de détection du système.

Le livrable central est la matrice de couverture fautes → détection, qui présente les fautes injectées, les réactions attendues et observées ainsi que les taux de détection.

## 3. Place dans le système

La chaîne principale de traitement est organisée comme suit :

Source (TGEN | SPI | DMA) → MUX (07) → FIJ (10) → FILT (08) → ANOM (05) → RLE (06) → Sonde (07) → DMA → DDR.

Le FIJ :

- Reçoit les trames du multiplexeur de sources de l'équipe 07.
- Applique éventuellement une faute selon sa configuration.
- Transmet les trames au module FILT de l'équipe 08.
- Signale chaque injection au module EVT de l'équipe 09.

### 3.1. Interfaces du module

Le contrat des ports est figé et doit rester identique à celui du bouchon fourni dans common/stubs/tp_10_fij.vhd.

| Interface | Caractéristiques | Fonction |
|---|---|---|
| s_axi | AXI4-Lite, adresse 16 bits, données 32 bits | Configuration et lecture des registres |
| s_axis | AXI4-Stream, 32 bits | Réception des trames |
| m_axis | AXI4-Stream, 32 bits | Transmission des trames |
| irq | Interruption active à l'état haut | Notification au processeur |
| evt_o | 4 bits | Signalement des événements matériels |
| aclk | 100 MHz | Horloge commune |
| aresetn | Reset synchrone actif bas | Réinitialisation matérielle |

### 3.2. Identification

| Paramètre | Valeur |
|---|---|
| Slot | 10 |
| Adresse de base | 0x43C90000 |
| Espace d'adressage | 64 Kio |
| Identifiant du module | 0x0A |
| Version initiale du RTL | 0x01 |
| ID attendu | 0x54500A01 |
| Interruption | IRQ_F2P[10] |
| Identifiant GIC | 86 |

## 4. Fonctionnement général

### 4.1. Transparence par défaut

Après un reset, le FIJ est désarmé et transmet les trames sans modification.

Le bit CONTROL.BYPASS permet également de forcer le passage transparent, indépendamment de l'état d'armement.

Aucune injection ne doit être effectuée lorsque le FIJ est désarmé ou lorsque BYPASS est actif.

### 4.2. Armement protégé

L'armement du FIJ nécessite une séquence protégée :

1. Positionner CONTROL.ARM à 0.
2. Configurer les registres de ciblage et le mode de faute.
3. Écrire la clé 0xFA17C0DE dans ARM_KEY.
4. Positionner CONTROL.ARM à 1.
5. Vérifier que STATUS.ARMED est égal à 1.

Une clé incorrecte ou absente ne doit pas permettre l'armement.

Tout reset, matériel ou logiciel, doit désarmer le FIJ.

L'état STATUS.ARMED représente l'état réel de l'injecteur, indépendamment de la valeur mémorisée dans CONTROL.ARM.

### 4.3. Respect du protocole AXI4-Stream

Le module doit respecter les règles suivantes :

- Un transfert est effectué au front montant lorsque TVALID et TREADY valent simultanément 1.
- Une fois TVALID activé, TDATA et TLAST restent stables jusqu'à l'acceptation du transfert.
- TVALID ne doit pas être conditionné par TREADY.
- Toute contre-pression doit être supportée.
- Aucune perte ou duplication involontaire ne doit être introduite par le protocole.
- Les fautes doivent être limitées au flux de sortie du FIJ.

Les trames malformées reçues en entrée doivent être prises en compte conformément au contrat commun I.6. L'étendue exacte de leur validation par le FIJ, par rapport au rôle du FILT, reste à confirmer avec l'encadrant.

### 4.4. Contraintes matérielles

- Plateforme : ZedBoard, Zynq-7000.
- Horloge unique : 100 MHz.
- Période d'horloge : 10 ns.
- Reset synchrone actif bas.
- RTL compatible VHDL-93/2002.
- Testbench en VHDL-2008.
- Contrainte temporelle : WNS supérieur ou égal à 0 à 100 MHz.
- Budget de ressources : 3 000 LUT au maximum.

## 5. Format des trames TPF

Une trame TPF est constituée de mots de 32 bits.

Sa longueur totale est égale à N + 3 mots, où N représente le nombre de mots de charge utile, compris entre 1 et 256.

| Indice du mot | Champ | Description |
|---|---|---|
| 0 | MAGIC [31:24] | Valeur 0xA5 |
| 0 | TYPE [23:16] | Type de données |
| 0 | LENGTH [15:0] | Nombre N de mots de charge utile |
| 1 | SRC [31:24] | Identifiant de la source |
| 1 | FLAGS [23:16] | Indicateurs associés à la trame |
| 1 | SEQ [15:0] | Numéro de séquence |
| 2 à N+1 | PAYLOAD | Charge utile |
| N+2 | CHECKSUM | XOR des mots 0 à N+1 |

TLAST est activé sur le dernier mot de la trame.

Une trame valide contient au minimum 4 mots et au maximum 259 mots.

Les indices des mots sont compris entre 0 et 258. Un compteur de position de 9 bits est donc nécessaire pour couvrir toutes les trames valides.

Contrairement à un module de transformation normale des données, le FIJ ne recalcule pas volontairement le CHECKSUM ou LENGTH pour masquer une corruption injectée.

## 6. Modes de faute

Le registre FAULT_MODE détermine le type de faute à appliquer.

| Code | Mode | Fonctionnement |
|---|---|---|
| 0 | NONE | Aucune injection |
| 1 | BITFLIP | Inversion du bit ciblé dans le mot sélectionné |
| 2 | DROP | Suppression du mot sélectionné |
| 3 | DUP | Duplication du mot sélectionné |
| 4 | DELAY | Retard de D cycles avant l'émission du mot ciblé |
| 5 | MAGIC | Corruption du champ MAGIC du mot 0 |
| 6 | TRUNCATE | Activation anticipée de TLAST |
| 7 | Réservé | Aucune injection, comportement équivalent au mode 0 |

### 6.1. Mode 1 — Inversion d'un bit

Le FIJ inverse le bit b du mot w de la trame ciblée.

Tous les autres bits et mots restent inchangés.

La longueur de la trame est conservée.

Le CHECKSUM original n'est pas recalculé.

### 6.2. Mode 2 — Suppression d'un mot

Le mot ciblé n'est pas transmis en sortie.

Les autres mots sont transmis dans leur ordre initial.

Pour une trame de N + 3 mots, la sortie contient N + 2 mots.

La suppression du dernier mot et le déplacement éventuel de TLAST constituent un point de conception à confirmer.

### 6.3. Mode 3 — Duplication d'un mot

Le mot ciblé est transmis deux fois consécutivement.

Les autres mots restent inchangés.

Pour une trame de N + 3 mots, la sortie contient N + 4 mots.

Dans le cas d'une duplication du dernier mot, la proposition est de positionner TLAST uniquement sur la seconde occurrence. Ce comportement reste à confirmer.

### 6.4. Mode 4 — Retard

Le FIJ introduit un retard de D cycles avant de présenter le mot ciblé comme valide.

TVALID reste bas pendant le retard demandé.

Une fois TVALID activé, la donnée doit rester stable jusqu'au transfert.

Aucune modification, perte ou duplication de données ne doit résulter de cette faute.

À 100 MHz :

Retard nominal = D × 10 ns.

### 6.5. Mode 5 — Corruption du MAGIC

Le FIJ modifie les bits [31:24] du mot 0.

La valeur MAGIC résultante doit être différente de 0xA5.

Les champs TYPE et LENGTH restent inchangés.

La méthode proposée consiste à remplacer 0xA5 par 0xA4. Cette valeur doit être confirmée avec l'encadrant.

### 6.6. Mode 6 — Troncature

Le FIJ termine prématurément la trame en activant TLAST sur un mot situé avant la fin normale.

La proposition de conception consiste à supprimer les mots restants jusqu'au TLAST original afin de reprendre correctement le traitement de la trame suivante.

Ce comportement doit être confirmé avec l'encadrant.

## 7. Ciblage et reproductibilité

### 7.1. Mode déterministe

L'utilisateur configure les paramètres suivants :

| Paramètre | Signification |
|---|---|
| TGT_FRAME | Indice k de la trame ciblée après armement |
| TGT_WORD | Indice w du mot ciblé |
| TGT_BIT_DLY | Indice b du bit ou retard D |
| REPEAT | Intervalle de répétition des injections |

L'indexation commence à zéro.

Par exemple :

- k = 2 : troisième trame après armement.
- w = 4 : cinquième mot de la trame.
- b = 7 : inversion du bit 7.

REPEAT = 0 correspond à une injection unique.

REPEAT = K correspond à des injections sur les trames k, k+K, k+2K, etc.

Lorsque le mot ciblé se trouve hors de la trame, aucune injection n'est effectuée sur cette trame.

### 7.2. Mode pseudo-aléatoire

Lorsque CONTROL.RANDOM est activé, le FIJ utilise un registre à décalage à rétroaction linéaire (LFSR).

Le LFSR possède une largeur de 32 bits et est initialisé à partir du registre SEED lors de l'armement.

Selon le contrat retenu dans tp_regs_10.h, une graine nulle est remplacée par une valeur interne non nulle égale à 1.

Le polynôme du LFSR, la méthode de sélection des cibles et la fréquence de mise à jour seront précisés lors de la conception RTL.

À graine, paramètres et séquence de trames identiques, les injections doivent être reproductibles.

Les paramètres utilisés sont journalisés afin de permettre la reproduction de chaque scénario.

## 8. Carte de registres

La référence logicielle de la carte de registres est le fichier driver/tp_regs_10.h.

Les adresses et champs définis dans le VHDL doivent rester cohérents avec ce fichier.

### 8.1. Registres communs

| Offset | Registre | Accès | Reset matériel | Fonction |
|---|---|---|---|---|
| 0x00 | CONTROL | R/W | 0x00000000 | Commandes du module |
| 0x04 | STATUS | R | 0x00000000 | État du module |
| 0x08 | IRQ_ACK | W1C | Lu à 0 | Acquittement des états |
| 0x0C | ID | R | 0x54500A01 | Identification du RTL version 1 |
| 0x10 | SCRATCH | R/W | 0x00000000 | Test d'accès aux registres |
| 0x14–0x1C | Réservés | — | 0 | Lecture à zéro, écriture ignorée |

### 8.2. Registre CONTROL

| Bit | Champ | Fonction |
|---|---|---|
| 0 | START | Ne déclenche pas d'injection ; efface DONE selon le contrat commun |
| 1 | SOFT_RESET | Réinitialisation logicielle et désarmement |
| 2 | IRQ_EN | Autorisation des interruptions |
| 3 | BYPASS | Passage transparent forcé |
| 4 | ENABLE | Sans effet sur le FIJ selon le choix actuel de conception |
| 5 | ARM | Commande d'armement |
| 6 | RANDOM | Activation du mode pseudo-aléatoire |
| 7–31 | Réservés | Sans effet sur la logique FIJ ; écrire 0 |

START et SOFT_RESET sont des commandes auto-effacées et sont lus à zéro.

Le cœur AXI fourni conserve les bits de configuration de CONTROL lors d'un SOFT_RESET. Le désarmement doit donc être assuré par un état matériel interne indépendant.

Le comportement de lecture des bits réservés de CONTROL doit être clarifié avec l'encadrant, car le cœur commun mémorise les valeurs écrites.

### 8.3. Registre STATUS

| Bit | Champ | Fonction |
|---|---|---|
| 0 | BUSY | Traitement d'une trame ciblée en cours |
| 1 | DONE | Injection effectuée, état mémorisé |
| 2 | ERROR | Erreur selon le contrat commun ; comportement FIJ à confirmer |
| 3 | IRQ_PENDING | Interruption en attente |
| 8 | ARMED | État réel d'armement |
| Autres | Réservés | Lecture à zéro |

Le bit ARMED constitue un champ spécifique au FIJ, défini par l'équipe.

### 8.4. Registres spécifiques

| Offset | Registre | Accès | Reset matériel | Description |
|---|---|---|---|---|
| 0x20 | FAULT_MODE | R/W | 0 | Mode de faute sur 3 bits |
| 0x24 | TGT_FRAME | R/W | 0 | Indice de trame sur 32 bits |
| 0x28 | TGT_WORD | R/W | 0 | Indice du mot sur 9 bits |
| 0x2C | TGT_BIT_DLY | R/W | 0 | Indice du bit sur 5 bits ou retard sur 16 bits |
| 0x30 | REPEAT | R/W | 0 | Intervalle de répétition sur 16 bits |
| 0x34 | SEED | R/W | 0 | Graine du LFSR sur 32 bits |
| 0x38 | INJ_CNT | R | 0 | Compteur d'injections effectives |
| 0x3C | LAST_INJ | R | 0 | Informations de la dernière injection |
| 0x40 | ARM_KEY | W | Clé invalidée | Clé d'autorisation d'armement |

Les registres spécifiques non définis sont lus à zéro et les écritures correspondantes sont ignorées.

Les registres de configuration 0x20 à 0x34 ne sont pas modifiables lorsque le FIJ est armé.

### 8.5. Gestion des valeurs invalides

FAULT_MODE utilise uniquement les bits [2:0].

Les valeurs 0 à 6 sont définies. Le code 7 est réservé et ne doit entraîner aucune injection.

Les bits réservés des registres spécifiques sont ignorés en écriture et lus à zéro.

Lorsque TGT_WORD désigne un mot absent de la trame, aucune injection ne doit être effectuée.

Une clé d'armement incorrecte ne doit pas permettre l'activation du FIJ.

### 8.6. Registre LAST_INJ

| Bits | Champ | Description |
|---|---|---|
| 31:16 | SEQ | Numéro de séquence de la trame |
| 15:8 | WORD | Indice du mot ciblé |
| 7:5 | Réservés | Zéro |
| 4:0 | BIT | Indice du bit ciblé |

Pour les modes autres que BITFLIP, le champ BIT vaut zéro, conformément au choix actuel de l'équipe.

Le champ WORD est limité à 8 bits par le cahier des charges, alors que l'indice réel peut atteindre 258.

La carte de registres actuelle prévoit de conserver les huit bits de poids faible. Cette limitation doit être signalée et confirmée avec l'encadrant.

### 8.7. Comportement après reset

| Élément | Reset matériel | SOFT_RESET |
|---|---|---|
| Configuration 0x20–0x34 | Remise à zéro | Conservée |
| CONTROL | Remise à zéro | Bits de configuration conservés |
| ARMED | 0 | 0 |
| Autorisation par clé | Invalidée | Invalidée |
| INJ_CNT | 0 | 0 |
| LAST_INJ | 0 | 0 |
| DONE | 0 | 0 |
| ERROR | 0 | 0 |
| IRQ_PENDING | 0 | 0 |

## 9. Événements et interruptions

### 9.1. Bus d'événements

Les événements sont transmis au module EVT sous forme d'impulsions d'un cycle d'horloge.

| Bit | Événement | Signification |
|---|---|---|
| 0 | DONE | Fin de transmission de la trame ciblée, selon le choix actuel |
| 1 | ERROR | Erreur détectée selon le comportement à confirmer |
| 2 | ALERT | Injection effective d'une faute |
| 3 | FRAME | Transmission du dernier mot d'une trame |

L'événement ALERT doit être généré exactement une fois par injection effective.

Le compteur INJ_CNT doit être incrémenté une seule fois pour cette même injection.

L'événement ALERT du FIJ correspond à l'entrée 38 du module EVT.

La distinction entre STATUS.DONE et l'événement DONE doit être finalisée en cohérence avec la carte de registres.

### 9.2. Interruption

L'interruption est transmise au processeur par IRQ_F2P[10].

Le signal irq dépend de IRQ_PENDING et IRQ_EN :

irq = IRQ_PENDING ET IRQ_EN.

L'acquittement est réalisé par le registre IRQ_ACK selon le mécanisme Write One to Clear.

## 10. Réactions attendues — Annexe C

Les fautes injectées doivent permettre d'évaluer les mécanismes de protection du système.

Les réactions suivantes supposent l'activation des règles FILT correspondantes.

| Mode | Faute et cible | Bloc concerné | Réaction attendue | Preuve de détection |
|---|---|---|---|---|
| 1 | Inversion d'un bit du payload | FILT (08) | Rejet pour CHECKSUM incorrect | DROP_CHECKSUM + 1 |
| 2 | Suppression d'un mot du payload | FILT (08) | Rejet pour longueur incorrecte | DROP_LENGTH + 1 |
| 3 | Duplication d'un mot du payload | FILT (08) | Rejet pour longueur incorrecte | DROP_LENGTH + 1 |
| 4 | Retard de transmission | EVT (09) | Augmentation de la latence sans perte de données | Horodatages EVT et acceptation par FILT |
| 5 | Corruption du MAGIC | FILT (08) | Rejet pour MAGIC invalide | DROP_MAGIC + 1 |
| 6 | Troncature effective | FILT (08) | Rejet pour longueur insuffisante | DROP_LENGTH + 1 |

### 10.1. Cas particuliers

| Faute | Réaction attendue |
|---|---|
| Inversion dans le champ MAGIC | DROP_MAGIC |
| Inversion dans le champ LENGTH | DROP_LENGTH lorsque la longueur devient incohérente |
| Inversion dans TYPE, SRC ou SEQ | DROP_CHECKSUM, selon l'ordre de vérification de FILT |
| Corruption du CHECKSUM | DROP_CHECKSUM |
| Suppression ou duplication d'un en-tête | Première erreur détectée selon les règles de FILT |

L'équipe FIJ doit distinguer les fautes injectées des réactions observées par les autres modules.

ANOM peut apporter des informations complémentaires sur les données qui lui parviennent, mais aucune détection systématique par ANOM n'est supposée.

### 10.2. Limites du CHECKSUM XOR

Deux inversions à la même position de bit dans deux mots distincts peuvent se compenser dans le calcul du XOR.

Une telle faute peut donc ne pas être détectée par le mécanisme CHECKSUM.

Pour étudier cette limite, une trame contenant deux corruptions sera construite à l'aide d'un outil de génération de vecteurs.

La comparaison avec les données originales permettra de mettre en évidence cette corruption.

Ce scénario ne nécessite pas nécessairement l'ajout d'un nouveau mode au FIJ.

Les fautes non détectées seront identifiées et expliquées dans le rapport final.

### 10.3. Particularité du mode retard

Le retard ne modifie pas le contenu de la trame.

L'acceptation de la trame par FILT constitue donc le comportement attendu.

La validation repose sur l'intégrité des données, l'absence de perte et l'augmentation mesurable de la latence, et non sur le rejet de la trame.

## 11. Protocole de campagne de fautes

### 11.1. Objectifs

La campagne doit permettre de :

- Vérifier les six modes de faute.
- Vérifier la reproductibilité des injections.
- Comparer les réactions attendues et observées.
- Mesurer les taux de détection.
- Mesurer les latences.
- Identifier les limites du système.

### 11.2. Nombre d'injections

La campagne nominale proposée comporte 100 injections effectives par mode.

| Mode | Nombre d'injections prévues |
|---|---:|
| BITFLIP | 100 |
| DROP | 100 |
| DUP | 100 |
| DELAY | 100 |
| MAGIC | 100 |
| TRUNCATE | 100 |
| Total | 600 |

Les tests de transparence, d'armement incorrect, de reset et de double inversion sont réalisés séparément.

### 11.3. Graines de référence

Quatre graines fixes sont proposées :

| Identifiant | Graine |
|---|---|
| SEED_1 | 0x00000001 |
| SEED_2 | 0x12345678 |
| SEED_3 | 0xA5A5A5A5 |
| SEED_4 | 0xDEADBEEF |

Pour les modes utilisant le ciblage pseudo-aléatoire, les 100 injections sont réparties en quatre séries de 25 injections.

Les modes à cible fixe sont exécutés avec des paramètres déterministes adaptés.

Des campagnes supplémentaires sont réalisées avec la même graine afin de vérifier la reproductibilité.

Le cas SEED = 0 est testé séparément.

### 11.4. Paramètres de test

| Paramètre | Valeurs prévues |
|---|---|
| Taille du payload | N = 1, 8 et 256 |
| Indices des mots | En-têtes, payload, checksum et limites |
| Indices des bits | 0 à 31 |
| Retards | 0, 1, 25 et 100 cycles |
| REPEAT | 0 et plusieurs intervalles non nuls |
| Contre-pression | Absente, intermittente et prolongée |
| Ciblage | Déterministe et pseudo-aléatoire |

Le retard nul constitue un test limite. Sa comptabilisation comme injection effective doit être précisée dans le contrat de conception.

### 11.5. Déroulement d'un scénario

1. Réinitialiser et désarmer le FIJ.
2. Configurer les règles de détection du FILT.
3. Envoyer une trame valide de référence.
4. Vérifier la transparence du système sans injection.
5. Relever les compteurs initiaux.
6. Configurer les paramètres de faute.
7. Écrire la clé d'armement et activer ARM.
8. Vérifier STATUS.ARMED.
9. Envoyer les trames de test.
10. Collecter INJ_CNT, LAST_INJ, les compteurs FILT et les événements EVT.
11. Comparer les résultats observés aux résultats attendus.
12. Désarmer le FIJ avant toute modification de configuration.
13. Enregistrer les résultats.
14. Répéter le scénario avec les paramètres suivants.

Les scénarios doivent être isolés afin d'associer correctement chaque réaction du système à la faute correspondante.

### 11.6. Calcul du taux de détection

Pour les modes de corruption :

Taux de détection (%) = 100 × nombre de fautes détectées / nombre de fautes effectivement injectées.

Le nombre de fautes effectivement injectées est obtenu à partir de la variation du compteur INJ_CNT.

Le nombre de détections est obtenu à partir des compteurs du FILT et des événements associés, en évitant de compter plusieurs fois la même injection.

Le taux de détection est calculé séparément pour chaque type de faute et chaque scénario.

Lorsque aucune injection effective n'a eu lieu, le taux est non applicable.

### 11.7. Mesure de latence

Le module EVT horodate les événements matériels avec une résolution de 10 ns.

Pour une faute détectée :

Latence de détection = instant de détection FILT − instant d'injection FIJ.

Pour le mode retard, la latence est comparée à celle d'un scénario de référence sans retard, dans des conditions identiques.

À 100 MHz, un retard de 100 cycles correspond à un retard nominal de 1 µs.

Les effets éventuels de la contre-pression doivent être distingués du retard volontairement injecté.

### 11.8. Enregistrement des résultats

Les résultats seront collectés à travers les journaux UART, puis exploités pour produire des fichiers CSV.

Chaque scénario doit enregistrer les informations suivantes :

| Champ | Description |
|---|---|
| scenario_id | Identifiant du scénario |
| mode | Mode de faute |
| seed | Graine utilisée |
| k | Trame ciblée |
| w | Mot ciblé |
| b | Bit ciblé |
| D | Retard en cycles |
| repeat | Intervalle de répétition |
| seq | Numéro de séquence |
| injected | Nombre de fautes effectives |
| detected | Nombre de fautes détectées |
| expected | Réaction attendue |
| observed | Réaction observée |
| detection_rate | Taux de détection ou non applicable |
| latency | Latence mesurée |
| result | PASS ou FAIL |

### 11.9. Matrice de couverture finale

| Mode | Injections | Détections | Taux | Réaction observée | Verdict |
|---|---:|---:|---|---|---|
| BITFLIP | 100 prévues | À mesurer | À calculer | À mesurer | À faire |
| DROP | 100 prévues | À mesurer | À calculer | À mesurer | À faire |
| DUP | 100 prévues | À mesurer | À calculer | À mesurer | À faire |
| DELAY | 100 prévues | Non applicable | Non applicable | À mesurer | À faire |
| MAGIC | 100 prévues | À mesurer | À calculer | À mesurer | À faire |
| TRUNCATE | 100 prévues | À mesurer | À calculer | À mesurer | À faire |

Cette matrice sera complétée après les simulations et la campagne sur carte.

Aucun résultat expérimental n'est revendiqué au stade de la spécification.

## 12. Architecture matérielle prévisionnelle

L'implémentation RTL réutilisera les composants fournis dans le kit du professeur.

| Bloc | Fonction | Origine |
|---|---|---|
| tp_pkg | Constantes communes | Kit fourni |
| tp_axil_core | Communication AXI4-Lite et registres communs | Kit fourni |
| Registres spécifiques | Configuration et résultats FIJ | Équipe 10 |
| Logique d'armement | Validation de la clé et désarmement | Équipe 10 |
| Compteurs de ciblage | Identification des trames et des mots | Équipe 10 |
| LFSR | Génération pseudo-aléatoire | Équipe 10 |
| Moteur d'injection | Réalisation des six modes | Équipe 10 |
| tp_axis_reg | Découplage du flux et contre-pression | Kit fourni |
| Logique d'événements | Compteurs, ALERT, DONE et interruption | Équipe 10 |

Le fichier de référence common/stubs/tp_10_fij.vhd sera copié dans ip/10_fij/rtl/.

L'entité et les attributs Vivado seront conservés. Seule l'architecture sera remplacée par l'implémentation du FIJ.

## 13. Validation et plan de tests

Le plan de tests détaillé est disponible dans le fichier plan_de_tests.md.

Il couvre les familles suivantes :

| Famille | Objectif |
|---|---|
| R | Vérification des registres |
| F | Fonctionnement des modes de faute |
| L | Valeurs et tailles limites |
| S | Conformité AXI4-Stream |
| E | Gestion des erreurs |
| X | Comportement après reset |
| V | Événements et interruptions |
| M | Mesures et reproductibilité |

Le testbench sera autovérifiant et utilisera les composants BFM fournis par le professeur.

Les critères principaux d'acceptation sont :

- FIJ désarmé après reset.
- Armement impossible sans la bonne clé.
- Transparence en l'absence d'injection.
- Fonctionnement correct des six modes.
- Respect du protocole AXI4-Stream sous contre-pression.
- Reproductibilité des scénarios.
- Exactitude des compteurs d'injection.
- Simulation système PASS lorsque le FIJ est désarmé.
- Respect des contraintes de ressources et de timing.
- Matrice de couverture complète et argumentée.

## 14. Points ouverts et décisions à confirmer

Les points suivants nécessitent une clarification avant la finalisation complète du RTL :

| Point | Proposition ou question |
|---|---|
| Troncature | Supprimer les mots restants jusqu'au TLAST original |
| Suppression du dernier mot | Déterminer la gestion de TLAST |
| Duplication du dernier mot | TLAST uniquement sur la seconde occurrence |
| Corruption MAGIC | Remplacement de 0xA5 par 0xA4 |
| Graine nulle | Valeur interne égale à 1 ; valeur de relecture à confirmer |
| Double inversion | Génération d'une trame fautive externe |
| LAST_INJ | Limitation du champ WORD à 8 bits |
| ERROR | Étendue de la validation des trames reçues par le FIJ |
| CONTROL réservé | Cohérence avec le comportement du cœur AXI fourni |
| Armement | Durée de validité et consommation de l'autorisation par clé |
| DONE | Cohérence entre STATUS.DONE et evt_o.DONE |
| LFSR | Polynôme, sélection des cibles et fréquence de mise à jour |
| Retard nul | Comptabilisation ou non comme injection effective |

Les décisions retenues devront être reportées de manière cohérente dans la spécification, la carte de registres, le pilote et le plan de tests.

## 15. Références

1. TP-SecureNode — Cahier des charges v2.4, Partie I.
2. CdC 10 — Injecteur de fautes contrôlé et campagne de robustesse, pages 28–29.
3. Annexe C — Protocole de campagne de fautes.
4. Support Séance S1 — Registres et plan de tests, pages 15–28.
5. README racine du dépôt TP-SecureNode.
6. common/stubs/tp_10_fij.vhd.
7. common/rtl/tp_pkg.vhd.
8. common/rtl/tp_axil_core.vhd.
9. common/rtl/tp_axis_reg.vhd.
10. driver/tp_regs_10.h.

---

**Équipe 10 — TP-SecureNode — ENSIT**