#!/usr/bin/env python3
"""Extrait la matrice fautes -> detection du journal UART de la campagne FIJ.

Les lignes "INF,MATRICE;..." sont ignorees par tools/log_parser.py : ce script
les ecrit dans un CSV (separateur ;) a coller dans docs/templates/matrice_fautes.xlsx.
Il affiche aussi le total des injections et des detections.

Usage : python extraire_matrice.py uart.log [matrice.csv]
"""
import csv
import sys


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    sortie = sys.argv[2] if len(sys.argv) > 2 else "matrice.csv"
    lignes = []
    with open(sys.argv[1], errors="replace") as f:
        for l in f:
            l = l.strip().lstrip("\x00")
            if l.startswith("INF,MATRICE;"):
                lignes.append(l[len("INF,MATRICE;"):].split(";"))
    if not lignes:
        sys.exit("aucune ligne INF,MATRICE dans " + sys.argv[1])

    with open(sortie, "w", newline="", encoding="utf-8-sig") as f:
        csv.writer(f, delimiter=";").writerows(lignes)

    # colonnes : 8 injections, 9 detectees (en-tete en ligne 0)
    inj = det = 0
    for c in lignes[1:]:
        if len(c) > 9 and c[8].isdigit() and c[9].isdigit():
            inj += int(c[8])
            det += int(c[9])
    echecs = [c[0] for c in lignes[1:] if len(c) > 12 and c[12] == "FAIL"]
    print("%d lignes ecrites dans %s" % (len(lignes) - 1, sortie))
    print("total : %d injections, %d detectees, taux %.1f %%" % (inj, det, 100.0 * det / inj if inj else 0))
    print("en echec :", ", ".join(echecs) if echecs else "aucun")


if __name__ == "__main__":
    main()
