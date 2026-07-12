#!/usr/bin/env python3
"""Scarica la tabella pubblica delle adesioni agli scioperi ATM Milano.

Fonte: https://www.atm.it/it/IlGruppo/personale/Pagine/Adesionescioperi.aspx
Output: atm_adesioni.csv (data, proclamante, adesione_pct, fonte, data_download)
        atm_raw.html (audit trail: HTML grezzo ri-parsabile senza ri-scaricare)
"""
import csv
import re
import sys
import urllib.request
from datetime import date
from html.parser import HTMLParser
from pathlib import Path

URL = "https://www.atm.it/it/IlGruppo/personale/Pagine/Adesionescioperi.aspx"
OUT_DIR = Path(__file__).parent
FONTE = "ATM Milano - atm.it (Adesione scioperi)"
DATA_DL = date.today().isoformat()

req = urllib.request.Request(URL, headers={"User-Agent": "Mozilla/5.0"})
html = urllib.request.urlopen(req, timeout=60).read().decode("utf-8", "ignore")
(OUT_DIR / "atm_raw.html").write_text(html, encoding="utf-8")
print(f"HTML: {len(html)} byte -> atm_raw.html")


class TableParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.in_tr = self.in_cell = False
        self.rows, self.row, self.cell = [], [], ""

    def handle_starttag(self, tag, attrs):
        if tag == "tr":
            self.in_tr, self.row = True, []
        elif self.in_tr and tag in ("td", "th"):
            self.in_cell, self.cell = True, ""

    def handle_endtag(self, tag):
        if tag == "tr" and self.in_tr:
            self.in_tr = False
            if self.row:
                self.rows.append(self.row)
        elif tag in ("td", "th") and self.in_cell:
            self.in_cell = False
            self.row.append(re.sub(r"\s+", " ", self.cell).strip())

    def handle_data(self, data):
        if self.in_cell:
            self.cell += data


p = TableParser()
p.feed(html)

record, scartate = [], []
for r in p.rows:
    if len(r) < 3:
        continue
    m_data = re.match(r"^(\d{1,2})[/.-](\d{1,2})[/.-](\d{2,4})$", r[0].strip())
    m_pct = re.search(r"(\d+(?:[.,]\d+)?)\s*%?", r[-1])
    if not (m_data and m_pct and "%" in r[-1] or (m_data and m_pct)):
        scartate.append(r)
        continue
    if not m_data:
        scartate.append(r)
        continue
    g, m, a = (int(x) for x in m_data.groups())
    if a < 100:
        a += 2000
    pct = float(m_pct.group(1).replace(",", "."))
    record.append({
        "data": f"{a:04d}-{m:02d}-{g:02d}",
        "proclamante": " ".join(r[1:-1]).strip(),
        "adesione_pct": pct,
        "fonte": FONTE,
        "data_download": DATA_DL,
    })

record.sort(key=lambda x: x["data"])
out = OUT_DIR / "atm_adesioni.csv"
with open(out, "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["data", "proclamante", "adesione_pct",
                                      "fonte", "data_download"])
    w.writeheader()
    w.writerows(record)

print(f"Scioperi con adesione: {len(record)} ({record[0]['data']} -> {record[-1]['data']})")
print(f"Righe scartate (intestazioni/note): {len(scartate)}")
print(f"CSV: {out}")

(OUT_DIR / "FONTE_atm.txt").write_text(f"""PROVENIENZA DEI DATI
====================
Ente:          ATM - Azienda Trasporti Milanesi S.p.A.
Dataset:       Adesione scioperi (pagina pubblica)
URL:           {URL}
Data accesso:  {DATA_DL}
Metodo:        Download HTTP singolo, parsing della tabella HTML.
               HTML grezzo conservato in atm_raw.html.
Record:        {len(record)}
Note:          Percentuali di adesione dichiarate dall'azienda.
""", encoding="utf-8")
print("Metadati: FONTE_atm.txt")
