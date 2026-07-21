# Il weekend lungo dello sciopero: analisi degli scioperi nei trasporti italiani

Dodici anni di dati del Ministero delle Infrastrutture e dei Trasporti
(8.201 proclamazioni, 04/01/2014 - 21/07/2026): il 34,4% degli scioperi
effettuati nei trasporti cade di venerdì (atteso casuale: 14,3%), in ognuno
dei tredici anni osservati. Questo repository contiene i dati, il codice e
l'articolo completo: ogni numero si rigenera con un comando.

- **Articolo**: [articolo/bozza_articolo.md](articolo/bozza_articolo.md) (anche in [PDF](articolo/bozza_articolo.pdf))
- **Previsione falsificabile e calcolatore**: [previsione/](previsione/) ([calcolatore online](https://datiallamano.github.io/scioperi-weekend-lungo/previsione/calcolatore.html))
- **Report statistico completo**: [output_scioperi/report_statistico.txt](output_scioperi/report_statistico.txt)

## 📋 Requisiti

### R (versione >= 4.0)
```r
# Per analisi_scioperi.R
install.packages(c(
  "dplyr",      # data manipulation
  "lubridate",  # date handling
  "ggplot2",    # visualizzazioni
  "tidyr",      # data tidying
  "patchwork",  # figure multi-pannello
  "xml2"        # parsing feed RSS
))

# Solo per dati_scioperi_mit/scarica_storico.R (storico 2014-2021)
install.packages(c("rvest", "purrr", "readr"))
```

### Bash (per download_dati_mit.sh)
- `curl` e `python3` (già presenti su Linux)
- Connessione internet

## 🚀 Uso Rapido

### Opzione 1: Download storico + analisi (consigliata)
```bash
# 1. Scarica lo storico (default dal 2022; l'archivio MIT parte dal 2014)
./download_dati_mit.sh          # oppure: ./download_dati_mit.sh 2014

# 2. Analizza con R
Rscript analisi_scioperi.R
```

### Opzione 2: Script R senza download preliminare
```bash
Rscript analisi_scioperi.R
```

Lo script carica i dati nel primo di questi modi che riesce:
1. `dati_scioperi_mit/scioperi_storico.csv` (creato da `download_dati_mit.sh`)
2. Feed RSS del MIT (solo scioperi futuri, ~2 mesi)
3. File locale `scioperi_dati.csv`
4. Dati di esempio simulati (solo per test, marcati come tali nella colonna `fonte`)

### Opzione 3: Modalità interattiva R
```r
source("analisi_scioperi.R")

# Carica lo storico scaricato
df <- read.csv("dati_scioperi_mit/scioperi_storico.csv")

# Oppure il feed RSS (scioperi futuri)
df <- scarica_rss()

# Prepara i dati (valida lo schema, parsa le date, filtra gli effettuati)
df <- prepara_dati(df)

# Analizza
risultati <- analizza_effetto_venerdi(df)
analizza_trend_temporali(df)
analizza_settori(df)

# Crea grafici
crea_grafici(df)
```

## 📊 Output Generati

Lo script crea una directory `output_scioperi/` con:

### File CSV
- `scioperi_preparati.csv` - Dataset elaborato con variabili derivate
- `report_statistico.txt` - Statistiche descrittive e test

### Grafici PNG
1. `01_distribuzione_giornaliera.png` - Scioperi per giorno settimana
2. `02_serie_temporale.png` - Andamento nel tempo
3. `03_heatmap_settimanale.png` - Pattern settimanali
4. `04_effetto_ponte.png` - Confronto ponti vs giorni normali
5. `05_trend_annuale.png` - Evoluzione annuale

### Figure di ricerca multi-pannello
- `figura1_weekend_lungo.png` - Effetto "weekend lungo" (distribuzione, heatmap, stabilità per anno, settori)
- `figura2_trend.png` - Trend temporali e caratteristiche (evoluzione, settori, rilevanza, sindacati)

Tutti i valori nelle figure sono calcolati esclusivamente dal dataset MIT:
nessun dato esterno o stimato, ogni numero è verificabile dalla fonte originale.

## 🔍 Analisi Eseguite

### 1. Effetto Venerdì
- Distribuzione per giorno della settimana
- Test chi-quadrato per uniformità
- Percentuale scioperi di venerdì vs atteso casuale
- Correlazione venerdì-ponti festivi

### 2. Trend Temporali
- Scioperi per anno (con variazioni %)
- Distribuzione mensile (stagionalità)
- Serie storica con trend LOESS

### 3. Analisi Settoriale
- Distribuzione per settore
- Effetto venerdì per settore
- Tipologia (nazionale vs locale)

### 4. Pattern Ponte
- Identificazione automatica festività italiane
- Calcolo prossimità a festivi (±2 giorni)
- Confronto "venerdì+ponte" vs altri giorni

### 5. Precettazioni
- Ordinanze ministeriali/prefettizie (riduzione durata, differimento)
  estratte dalla colonna `note` del MIT (stima per difetto)
- Da eseguire sul dataset grezzo (`analizza_precettazioni()`), prima
  del filtro sugli effettuati

Nota: le **motivazioni** dei singoli scioperi non sono esposte da nessuna
fonte pubblica (né MIT né calendario CGSSE); statistiche aggregate sulle
causali esistono solo nelle Relazioni annuali della Commissione di Garanzia.

## 📁 Struttura File CSV Attesa

Se carichi dati manualmente, usa questo formato:

```csv
data,settore,tipo,sindacato,motivazione
2024-01-15,TRASPORTI,Nazionale,USB,Rinnovo CCNL
2024-01-19,TRASPORTI,Locale,CGIL,Condizioni lavoro
```

Colonne minime necessarie:
- `data` (formato: YYYY-MM-DD o DD/MM/YYYY)
- Opzionali ma utili: `settore`, `tipo`, `sindacato`, `motivazione`

## 🌐 Fonti Dati

### Primaria: MIT
- URL: https://scioperi.mit.gov.it/mit2/public/scioperi
- Dati aggiornati in tempo reale
- Copertura: tutti i settori, tutte le proclamazioni

### Secondaria: Open Data MIT
- URL: https://dati.mit.gov.it/catalog/dataset/scioperi-dei-trasporti
- Dataset CSV scaricabile
- Aggiornamento periodico (non real-time)

### Manuale
Se entrambe falliscono:
1. Vai su https://scioperi.mit.gov.it
2. Usa il form di ricerca per selezionare periodo
3. Esporta/copia i risultati
4. Salva come CSV con formato sopra indicato

## 🐛 Troubleshooting

### "Impossibile connettersi al sito MIT"
**Cause possibili:**
- Rete aziendale/universitaria con firewall
- Il sito MIT è temporaneamente down
- Serve proxy/VPN

**Soluzioni:**
1. Usa `download_dati_mit.sh` da rete diversa
2. Scarica manualmente dal browser
3. Usa i dataset Open Data (vedi sopra)

### "Colonna 'settore' non trovata"
Il dataset scaricato potrebbe avere nomi colonne diversi. 
Modifica lo script R alla riga ~100 per mappare i nomi corretti.

### Test con dati simulati
Se vuoi solo testare lo script senza dati reali:
```r
source("analisi_scioperi.R")
# Lo script genererà automaticamente dati di esempio
# se non trova fonti reali
```

## 📈 Estensioni Possibili

Lo script è modulare. Puoi aggiungere:

### Nuove analisi
```r
# Esempio: Analisi per sindacato
analizza_sindacati <- function(df) {
  if (!"sindacato" %in% names(df)) return(NULL)
  
  per_sindacato <- df %>%
    count(sindacato, sort = TRUE) %>%
    mutate(pct = n / sum(n) * 100)
  
  return(per_sindacato)
}
```

### Nuovi grafici
```r
# Aggiungi in crea_grafici()
p6 <- ggplot(df, aes(x = mese, fill = settore)) +
  geom_bar(position = "stack") +
  labs(title = "Distribuzione Mensile per Settore")
```

### Export per altre analisi
```r
# Esporta per Python/Pandas
write.csv(df, "export_per_python.csv", row.names = FALSE)

# Esporta per SPSS
library(haven)
write_sav(df, "export_per_spss.sav")
```

## 📝 Note Tecniche

### Identificazione Festività
Le festività italiane sono **calcolate dinamicamente** per gli anni presenti
nei dati (`festivita_italiane()`): 10 festività nazionali fisse più Pasqua e
Pasquetta (computo di Gauss/Meeus). Nessuna lista da mantenere anno per anno.
Un giorno è "ponte" se a ±2 giorni da un festivo.

Per modificare *quali* giorni contano come festivi (es. patrono locale),
edita il vettore `fisse` in `festivita_italiane()`.

### Test Statistici
- **Chi-quadrato**: verifica se la distribuzione giornaliera è casuale
  - H0: uniforme (14.3% per giorno)
  - p < 0.05 → pattern non casuale
  
### Performance
- Dataset 500 scioperi: ~5 secondi
- Dataset 5000 scioperi: ~15 secondi
- Grafici: ~10 secondi totali

## 📰 Per la stampa

Numeri chiave, tutti riproducibili con `Rscript analisi_scioperi.R`
(dettaglio in [output_scioperi/report_statistico.txt](output_scioperi/report_statistico.txt)):

- Il **34,4%** degli scioperi effettuati nei trasporti cade di venerdì
  (atteso casuale: 14,3%); il lunedì è secondo con il 18,9%. Chi-quadrato:
  p < 2,2e-16. Il venerdì è il giorno più scioperato in ognuno dei 13 anni.
- Non sono i ponti festivi (vietati per legge): solo il 4,3% dei venerdì di
  sciopero è vicino a una festività.
- Bus e metro evitano il weekend (8,3% degli scioperi di sabato-domenica);
  i treni lo colpiscono (27,7%).
- Una proclamazione su tre viene revocata prima della data; il venerdì è il
  giorno che si revoca meno (31,7%), il sabato quello che si revoca di più
  (40,3%).
- Dove le adesioni sono pubbliche (ATM Milano, ATAC Roma) il venerdì non è
  meno partecipato degli altri giorni (p=0,17 e p=0,90).

Le figure in `output_scioperi/` sono liberamente riutilizzabili citando
"Dati alla mano" con link a questo repository (CC BY 4.0). Contatto:
datiallamano@proton.me.

## 📜 Licenza

Codice: [MIT](LICENSE). Testi e figure: CC BY 4.0 (attribuzione
"Dati alla mano" + link al repository). I dati provengono dall'archivio
pubblico del MIT e sono ridistribuiti per sola verificabilità.

## 🤝 Contributi

Per migliorare lo script:
1. Testa su dati reali MIT
2. Adatta parsing HTML se cambia struttura sito
3. Aggiungi nuove analisi rilevanti
4. Condividi grafici/risultati interessanti

## 📧 Supporto

In caso di problemi:
1. Verifica i requisiti installati
2. Controlla connessione al MIT
3. Prova con dati di esempio
4. Condividi messaggio errore completo

---

**Versione:** 1.1 (dataset aggiornato al 21/07/2026)  
**Licenza:** codice MIT, contenuti CC BY 4.0  
**Autore:** Dati alla mano (datiallamano@proton.me)
