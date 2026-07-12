#!/bin/bash
# =============================================================================
# Scarica lo storico scioperi dal MIT in chunk da 6 mesi.
# Il server MIT va in OOM se la finestra supera ~6 mesi, quindi si scarica
# pezzo per pezzo e si unisce tutto in un unico CSV.
#
# Uso: ./download_dati_mit.sh [anno_inizio]
#   anno_inizio: default 2022. L'archivio MIT parte dal 2014, quindi
#   "./download_dati_mit.sh 2014" scarica l'intero storico disponibile.
#
# Output: dati_scioperi_mit/scioperi_storico.csv
# =============================================================================

set -e

ANNO_INIZIO="${1:-2022}"
if ! [[ "$ANNO_INIZIO" =~ ^[0-9]{4}$ ]] || [ "$ANNO_INIZIO" -lt 2014 ]; then
    echo "ERRORE: anno_inizio deve essere un anno >= 2014 (archivio MIT dal 01/01/2014)"
    echo "Uso: $0 [anno_inizio]"
    exit 1
fi

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Interprete Python: usa $PYTHON se impostato, altrimenti il primo che
# funziona davvero (su Windows lo stub dello Store si chiama python3/python
# ma non esegue nulla, quindi si verifica con un comando di prova).
if [ -z "${PYTHON:-}" ]; then
    for cand in python3 python py; do
        if "$cand" -c 'pass' >/dev/null 2>&1; then
            PYTHON="$cand"
            break
        fi
    done
fi
if [ -z "${PYTHON:-}" ]; then
    echo "ERRORE: nessun interprete Python funzionante trovato (serve Python 3)."
    echo "Installalo oppure indica il percorso: PYTHON=/percorso/python $0"
    exit 1
fi

echo "============================================================================="
echo "DOWNLOAD STORICO SCIOPERI MIT ($ANNO_INIZIO → oggi)"
echo "============================================================================="
echo ""

OUTPUT_DIR="dati_scioperi_mit"
mkdir -p "$OUTPUT_DIR"
CSV_OUT="$OUTPUT_DIR/scioperi_storico.csv"
RICERCA_URL="https://scioperi.mit.gov.it/mit2/public/scioperi/ricerca"

echo -e "${YELLOW}[INFO]${NC} Verifica connessione..."
if ! curl -s --head "$RICERCA_URL" | grep -q "200"; then
    echo -e "${RED}✗${NC} Sito MIT non raggiungibile"
    exit 1
fi
echo -e "${GREEN}✓${NC} Sito MIT raggiungibile"
echo ""

# PYTHONUTF8: su Windows lo stdout Python usa cp1252 e i caratteri non-ASCII
# delle stampe di avanzamento farebbero crashare lo script
PYTHONUTF8=1 "$PYTHON" - "$CSV_OUT" "$RICERCA_URL" "$ANNO_INIZIO" <<'PYEOF'
import sys, csv, time, urllib.request, urllib.parse, http.cookiejar, calendar
from datetime import date
from html.parser import HTMLParser

CSV_OUT, BASE_URL = sys.argv[1], sys.argv[2]
ANNO_INIZIO = int(sys.argv[3])

COLONNE = ['data', 'data_fine', 'stato', 'settore', 'rilevanza', 'sindacati',
           'categoria', 'modalita', 'note', 'regione', 'provincia',
           'data_proclamazione', 'data_ricezione', 'fonte', 'data_download']

FONTE      = 'MIT - scioperi.mit.gov.it'
DATA_DL    = date.today().isoformat()

# Cookie-aware opener: serve una sessione valida per ottenere dati
cj = http.cookiejar.CookieJar()
opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))
opener.open(BASE_URL)  # GET iniziale per acquisire il cookie di sessione

class TableParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.in_tbody = self.in_tr = self.in_td = False
        self.rows, self.row, self.cell = [], [], ''

    def handle_starttag(self, tag, attrs):
        if tag == 'tbody':   self.in_tbody = True
        if self.in_tbody and tag == 'tr':
            self.in_tr = True; self.row = []
        if self.in_tr and tag == 'td':
            self.in_td = True; self.cell = ''

    def handle_endtag(self, tag):
        if tag == 'tbody': self.in_tbody = False
        if tag == 'tr' and self.in_tr:
            self.in_tr = False
            if len(self.row) >= 10:
                self.rows.append(self.row)
        if tag == 'td' and self.in_td:
            self.in_td = False
            self.row.append(self.cell.strip())

    def handle_data(self, data):
        if self.in_td:
            self.cell += data

def scarica_chunk(inizio, fine):
    payload = urllib.parse.urlencode({
        'dataInizio': inizio.strftime('%d/%m/%Y'),
        'dataFine':   fine.strftime('%d/%m/%Y'),
        'categoria': '', 'sindacato': '',
        'settore': '0', 'rilevanza': '0', 'stato': '0',
        'submit': 'Ricerca',
    }).encode()
    req = urllib.request.Request(BASE_URL, data=payload, method='POST')
    req.add_header('Content-Type', 'application/x-www-form-urlencoded')
    with opener.open(req, timeout=90) as resp:
        html = resp.read().decode('utf-8', errors='ignore')
    if 'Fatal error' in html or len(html) < 5000:
        raise RuntimeError('risposta server troppo breve o errore PHP')
    p = TableParser()
    p.feed(html)
    return p.rows

def riga_a_dict(r):
    # Colonne HTML: [0]=toggle [1]=stato [2]=inizio [3]=fine [4]=sindacati
    #               [5]=settore [6]=categoria [7]=modalita [8]=rilevanza
    #               [9]=note [10]=data_proclamazione [11]=regione
    #               [12]=provincia [13]=data_ricezione
    r = r + [''] * max(0, 14 - len(r))
    return {
        'data': r[2], 'data_fine': r[3], 'stato': r[1],
        'settore': r[5], 'rilevanza': r[8], 'sindacati': r[4],
        'categoria': r[6], 'modalita': r[7], 'note': r[9],
        'regione': r[11], 'provincia': r[12],
        'data_proclamazione': r[10], 'data_ricezione': r[13],
        'fonte': FONTE, 'data_download': DATA_DL,
    }

# Genera finestre da 6 mesi da ANNO_INIZIO-01-01 a oggi
oggi = date.today()
chunks = []
inizio = date(ANNO_INIZIO, 1, 1)
while inizio < oggi:
    mese_fine = inizio.month + 5
    anno_fine = inizio.year + (mese_fine - 1) // 12
    mese_fine = ((mese_fine - 1) % 12) + 1
    fine = min(date(anno_fine, mese_fine, calendar.monthrange(anno_fine, mese_fine)[1]), oggi)
    chunks.append((inizio, fine))
    mese_next = mese_fine + 1 if mese_fine < 12 else 1
    anno_next = anno_fine if mese_fine < 12 else anno_fine + 1
    inizio = date(anno_next, mese_next, 1)

print(f'Periodi da scaricare: {len(chunks)}')
print()

tutti = []
visti = set()

for i, (c_inizio, c_fine) in enumerate(chunks):
    label = f'{c_inizio.strftime("%d/%m/%Y")} → {c_fine.strftime("%d/%m/%Y")}'
    print(f'  [{i+1:2d}/{len(chunks)}] {label} ... ', end='', flush=True)
    try:
        righe = scarica_chunk(c_inizio, c_fine)
        nuovi = 0
        for r in righe:
            d = riga_a_dict(r)
            chiave = (d['data'], d['sindacati'], d['categoria'])
            if chiave not in visti:
                visti.add(chiave)
                tutti.append(d)
                nuovi += 1
        print(f'{nuovi} scioperi')
        time.sleep(0.8)
    except Exception as e:
        print(f'ERRORE: {e}')

print()
print(f'Totale scioperi unici: {len(tutti)}')

with open(CSV_OUT, 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=COLONNE)
    w.writeheader()
    w.writerows(tutti)

print(f'Salvato: {CSV_OUT}')

# Scrivi file di provenienza
import os
fonte_path = os.path.join(os.path.dirname(CSV_OUT), 'FONTE.txt')
with open(fonte_path, 'w', encoding='utf-8') as f:
    f.write(f"""PROVENIENZA DEI DATI
====================
Ente:          Ministero delle Infrastrutture e dei Trasporti (MIT)
Dataset:       Archivio Scioperi dei Trasporti
URL:           https://scioperi.mit.gov.it/mit2/public/scioperi/ricerca
Copertura:     01/01/{ANNO_INIZIO} - {DATA_DL}
Data accesso:  {DATA_DL}
Metodo:        Raccolta automatizzata via POST HTTP in finestre da 6 mesi
               (il server MIT va in out-of-memory con range superiori)
Record totali: {len(tutti)}
Note:          Archivio pubblico MIT disponibile dal 01/01/2014.
               I dati includono scioperi proclamati, effettuati e revocati.
""")
print(f'Metadati: {fonte_path}')
PYEOF

echo ""
echo -e "${GREEN}✓${NC} Download completato: $CSV_OUT"
echo ""
echo "Per analizzare con R:"
echo "  Rscript analisi_scioperi.R"
echo "  oppure: df <- read.csv('$CSV_OUT')"
echo ""
echo "Per aggiornare in futuro, riesegui questo script."
echo "============================================================================="
