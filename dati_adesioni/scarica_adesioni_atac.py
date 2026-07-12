#!/usr/bin/env python3
"""Scarica le adesioni agli scioperi ATAC dai comunicati di Roma Servizi
per la Mobilità (romamobilita.it), via API REST WordPress.

La data dello sciopero è la data del comunicato (pubblicato il giorno
stesso); la percentuale è estratta dal titolo o, in mancanza, dal testo.
Output: atac_adesioni.csv + atac_raw.json (audit trail) + FONTE_atac.txt
"""
import csv
import json
import re
import urllib.request
from datetime import date
from pathlib import Path

API = ("https://romamobilita.it/wp-json/wp/v2/comunicato"
       "?search=adesione&per_page=100&orderby=date&order=asc")
OUT_DIR = Path(__file__).parent
FONTE = "Roma Servizi per la Mobilita - romamobilita.it (comunicati ATAC)"
DATA_DL = date.today().isoformat()

req = urllib.request.Request(API, headers={"User-Agent": "Mozilla/5.0"})
raw = urllib.request.urlopen(req, timeout=60).read().decode("utf-8", "ignore")
posts = json.loads(raw)
(OUT_DIR / "atac_raw.json").write_text(raw, encoding="utf-8")
print(f"Comunicati trovati: {len(posts)} -> atac_raw.json")

PCT = re.compile(r"(?:adesion\w*|aderito)[^%<]{0,80}?(\d{1,2}(?:[.,]\d+)?)\s*%",
                 re.I | re.S)
PCT_TITLE = re.compile(r"(\d{1,2}(?:[.,]\d+)?)\s*%")

record, scartati = [], []
for p in posts:
    titolo = re.sub(r"<[^>]+>", "", p["title"]["rendered"])
    testo = re.sub(r"<[^>]+>", " ", p.get("content", {}).get("rendered", ""))
    if not re.search(r"scioper", titolo, re.I):
        scartati.append(titolo)
        continue
    m = PCT_TITLE.search(titolo) or PCT.search(testo)
    if not m:
        scartati.append(titolo)
        continue
    record.append({
        "data": p["date"][:10],
        "adesione_pct": float(m.group(1).replace(",", ".")),
        "titolo": titolo.strip(),
        "url": p["link"],
        "fonte": FONTE,
        "data_download": DATA_DL,
    })

# Un comunicato per sciopero: in caso di doppioni sulla stessa data tieni
# quello con il titolo piu' informativo (il primo)
visti, unici = set(), []
for r in record:
    if r["data"] not in visti:
        visti.add(r["data"])
        unici.append(r)

out = OUT_DIR / "atac_adesioni.csv"
with open(out, "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["data", "adesione_pct", "titolo", "url",
                                      "fonte", "data_download"])
    w.writeheader()
    w.writerows(unici)

print(f"Scioperi con adesione: {len(unici)} "
      f"({unici[0]['data']} -> {unici[-1]['data']})")
print(f"Comunicati scartati (senza %% o non-sciopero): {len(scartati)}")
for s in scartati[:5]:
    print("  -", s[:80])
print(f"CSV: {out}")

(OUT_DIR / "FONTE_atac.txt").write_text(f"""PROVENIENZA DEI DATI
====================
Ente:          Roma Servizi per la Mobilita (per ATAC S.p.A.)
Dataset:       Comunicati stampa con percentuale di adesione agli scioperi
URL:           https://romamobilita.it (API: /wp-json/wp/v2/comunicato?search=adesione)
Data accesso:  {DATA_DL}
Metodo:        API REST WordPress, percentuale estratta dal titolo del
               comunicato (fallback: testo). JSON grezzo in atac_raw.json.
Record:        {len(unici)}
Note:          Percentuali dichiarate dall'azienda. La data dello sciopero
               e' la data di pubblicazione del comunicato (stesso giorno).
""", encoding="utf-8")
print("Metadati: FONTE_atac.txt")
