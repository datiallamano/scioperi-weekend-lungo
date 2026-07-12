#!/usr/bin/env Rscript
# ==============================================================================
# scarica_storico.R — Download dello storico scioperi dal portale MIT
#
# L'archivio online del MIT parte dal 1 gennaio 2014:
#   https://scioperi.mit.gov.it/mit2/public/scioperi/ricerca
#
# Strategia:
#   - Il form di ricerca viene letto e compilato AUTOMATICAMENTE con rvest
#     (html_form + html_form_set): non serve conoscere a priori l'endpoint
#     né i nomi esatti dei campi, che vengono rilevati dalla pagina.
#   - Le richieste sono spezzate MESE PER MESE per evitare problemi di
#     paginazione e per non stressare il server (pausa di 3s tra richieste).
#   - Ogni risposta HTML grezza viene salvata in raw_html/ (audit trail:
#     puoi sempre ri-parsare senza ri-scaricare).
#   - Le tabelle vengono estratte e accodate in un unico CSV.
#
# Uso:
#   Rscript scarica_storico.R 2014 2021
#   (default: 2014-2021)
#
# NOTA: script da eseguire sulla TUA macchina (richiede accesso a
# scioperi.mit.gov.it). Testato solo sintatticamente in sandbox.
# ==============================================================================

suppressPackageStartupMessages({
  library(rvest)
  library(purrr)
  library(dplyr)
  library(readr)
})

# --- Parametri ----------------------------------------------------------------
args       <- commandArgs(trailingOnly = TRUE)
anno_da    <- if (length(args) >= 1) as.integer(args[1]) else 2014L
anno_a     <- if (length(args) >= 2) as.integer(args[2]) else 2021L
url_ricerca <- "https://scioperi.mit.gov.it/mit2/public/scioperi/ricerca"
out_csv    <- sprintf("data/scioperi_storico_%d_%d.csv", anno_da, anno_a)
raw_dir    <- "raw_html"
pausa_sec  <- 3   # cortesia verso il server pubblico

dir.create(raw_dir, showWarnings = FALSE)
dir.create("data",  showWarnings = FALSE)

# --- Funzioni -------------------------------------------------------------------

#' Individua nel form i nomi dei campi data (inizio/fine)
#' Il portale usa etichette "Data Inizio"/"Data Fine"; i name degli input
#' possono variare, quindi li cerchiamo per pattern.
trova_campi_data <- function(form) {
  nomi <- names(form$fields)
  inizio <- nomi[grepl("iniz|dal|from|start", nomi, ignore.case = TRUE)][1]
  fine   <- nomi[grepl("fine|al$|to$|end",  nomi, ignore.case = TRUE)][1]
  if (is.na(inizio) || is.na(fine)) {
    stop("Campi data non individuati. Nomi disponibili: ",
         paste(nomi, collapse = ", "),
         "\n-> Ispeziona il form e adatta trova_campi_data().")
  }
  list(inizio = inizio, fine = fine)
}

#' Scarica un singolo mese e restituisce la tabella (o tibble vuoto)
#'
#' @param sessione rvest session sulla pagina di ricerca
#' @param form     html_form già estratto
#' @param campi    list(inizio=, fine=) da trova_campi_data()
#' @param anno,mese interi
scarica_mese <- function(sessione, form, campi, anno, mese) {
  d1 <- sprintf("01/%02d/%d", mese, anno)                     # gg/mm/aaaa
  d2 <- format(seq(as.Date(sprintf("%d-%02d-01", anno, mese)),
                   by = "1 month", length.out = 2)[2] - 1, "%d/%m/%Y")

  valori <- setNames(list(d1, d2), c(campi$inizio, campi$fine))
  form_compilato <- do.call(html_form_set, c(list(form), valori))

  risp <- session_submit(sessione, form_compilato)

  # audit trail: salva l'HTML grezzo
  f_raw <- file.path(raw_dir, sprintf("scioperi_%d_%02d.html", anno, mese))
  writeLines(as.character(read_html(risp)), f_raw)

  tabelle <- risp |> read_html() |> html_table(fill = TRUE)
  if (length(tabelle) == 0) return(tibble())

  # la tabella dei risultati è tipicamente la più grande
  tab <- tabelle[[which.max(sapply(tabelle, nrow))]]
  if (nrow(tab) == 0) return(tibble())

  tab |>
    mutate(across(everything(), as.character),
           .anno_query = anno, .mese_query = mese)
}

# --- Pipeline -------------------------------------------------------------------
message(sprintf("Scarico storico %d-%d da %s", anno_da, anno_a, url_ricerca))

sessione <- session(url_ricerca)
forms    <- html_form(sessione)
if (length(forms) == 0) stop("Nessun form trovato nella pagina di ricerca.")
form  <- forms[[1]]
campi <- trova_campi_data(form)
message(sprintf("Campi data individuati: '%s' / '%s'", campi$inizio, campi$fine))

griglia <- expand.grid(anno = anno_da:anno_a, mese = 1:12) |> arrange(anno, mese)

risultati <- pmap(griglia, function(anno, mese) {
  message(sprintf("  %d-%02d ...", anno, mese), appendLF = FALSE)
  out <- tryCatch(
    scarica_mese(sessione, form, campi, anno, mese),
    error = function(e) { message(" ERRORE: ", conditionMessage(e)); tibble() }
  )
  message(sprintf(" %d righe", nrow(out)))
  Sys.sleep(pausa_sec)
  out
})

storico <- bind_rows(risultati)

if (nrow(storico) == 0) {
  stop("Nessun dato estratto: controlla i file in raw_html/ per capire ",
       "la struttura della risposta (possibile submit via JavaScript).")
}

write_csv(storico, out_csv)
message(sprintf("\n✔ Salvate %d righe in %s", nrow(storico), out_csv))
message("  HTML grezzi in raw_html/ (riutilizzabili senza nuovo download)")
