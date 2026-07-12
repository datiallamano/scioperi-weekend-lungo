#!/usr/bin/env Rscript
# ==============================================================================
# Verifica pubblica della previsione del 22 luglio 2026
#
# REGOLA (fissata prima dei fatti): tra i primi 20 scioperi del settore
# "Trasporto pubblico locale" PROCLAMATI dopo il 22/07/2026 (campo
# data_proclamazione), quelli convocati di venerdì o lunedì saranno più
# numerosi di quelli convocati tra martedì e giovedì. Conta la collocazione
# scelta alla proclamazione, non l'esito (effettuato o revocato).
#
# Uso:
#   1) aggiorna il dataset:  ./download_dati_mit.sh
#   2) esegui:               Rscript previsione/verifica_previsione.R
#
# Chiunque può replicare il conteggio a mano su scioperi.mit.gov.it.
# ==============================================================================

suppressPackageStartupMessages({ library(dplyr); library(lubridate) })

CUTOFF <- as.Date("2026-07-22")
N_PREVISIONE <- 20
GIORNI <- c("lunedì","martedì","mercoledì","giovedì","venerdì","sabato","domenica")

d <- read.csv("dati_scioperi_mit/scioperi_storico.csv", stringsAsFactors = FALSE) %>%
  filter(settore == "Trasporto pubblico locale") %>%
  mutate(data_sciopero = as.Date(data, "%d/%m/%Y"),
         data_procl    = as.Date(data_proclamazione, "%d/%m/%Y")) %>%
  filter(!is.na(data_sciopero), !is.na(data_procl), data_procl > CUTOFF) %>%
  arrange(data_procl, data_sciopero) %>%
  head(N_PREVISIONE) %>%
  mutate(gs = wday(data_sciopero, week_start = 1),
         giorno = GIORNI[gs],
         gruppo = case_when(gs %in% c(1, 5) ~ "ven+lun",
                            gs %in% 2:4     ~ "mar-gio",
                            TRUE            ~ "sab+dom"))

cat("==============================================================\n")
cat("VERIFICA DELLA PREVISIONE DEL 22/07/2026\n")
cat("==============================================================\n\n")

if (nrow(d) == 0) {
  cat("Nessuno sciopero TPL proclamato dopo il 22/07/2026 nel dataset.\n")
  cat("Aggiorna i dati con ./download_dati_mit.sh e riprova.\n")
  quit(status = 0)
}

cat(sprintf("Proclamazioni TPL successive al %s trovate: %d su %d\n\n",
            format(CUTOFF, "%d/%m/%Y"), nrow(d), N_PREVISIONE))
print(d %>% select(data_procl, data_sciopero, giorno, gruppo) %>% as.data.frame(),
      row.names = FALSE)

n_venlun <- sum(d$gruppo == "ven+lun")
n_margio <- sum(d$gruppo == "mar-gio")
cat(sprintf("\nCONTEGGIO: ven+lun = %d | mar-gio = %d | sab+dom = %d\n",
            n_venlun, n_margio, sum(d$gruppo == "sab+dom")))

if (nrow(d) < N_PREVISIONE) {
  cat(sprintf("\nSTATO: in corso (%d proclamazioni su %d).\n", nrow(d), N_PREVISIONE))
  cat(sprintf("Parziale: la previsione è %s.\n",
              ifelse(n_venlun > n_margio, "avanti", "indietro")))
} else {
  cat(sprintf("\nVERDETTO: la previsione si è %s (ven+lun %s mar-gio).\n",
              ifelse(n_venlun > n_margio, "AVVERATA", "NON avverata"),
              ifelse(n_venlun > n_margio, ">", "<=")))
}
