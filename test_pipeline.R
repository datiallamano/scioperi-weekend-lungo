#!/usr/bin/env Rscript
# Test dei percorsi di errore e del fallback sintetico di analisi_scioperi.R
suppressPackageStartupMessages(source("analisi_scioperi.R"))

ok <- 0; ko <- 0
check <- function(nome, expr) {
  esito <- tryCatch({ expr; TRUE }, error = function(e) {
    cat(sprintf("  FAIL %s: %s\n", nome, conditionMessage(e))); FALSE
  })
  if (esito) { cat(sprintf("  PASS %s\n", nome)); ok <<- ok + 1 } else ko <<- ko + 1
}
attende_errore <- function(nome, expr, pattern) {
  msg <- tryCatch({ expr; NA_character_ }, error = function(e) conditionMessage(e))
  if (!is.na(msg) && grepl(pattern, msg)) {
    cat(sprintf("  PASS %s (errore atteso: %s...)\n", nome, substr(msg, 1, 60)))
    ok <<- ok + 1
  } else {
    cat(sprintf("  FAIL %s: nessun errore o messaggio inatteso: %s\n", nome, msg))
    ko <<- ko + 1
  }
}

cat("== 1. Fallback sintetico: pipeline completa ==\n")
scratch_out <- file.path(tempdir(), "output_test")
dir.create(scratch_out, showWarnings = FALSE)
df_sint <- genera_dati_esempio()
check("genera_dati_esempio ha colonne schema MIT",
      stopifnot(all(c("data","stato","settore","rilevanza","sindacati") %in% names(df_sint))))
df_prep <- prepara_dati(df_sint)
check("prepara_dati su dati sintetici", stopifnot(nrow(df_prep) > 0))
check("filtro Effettuato applicato", stopifnot(all(grepl("^Effettuato", df_prep$stato))))
check("bias venerdì presente", stopifnot(mean(df_prep$is_venerdi) > 1/7))
check("analizza_effetto_venerdi", invisible(capture.output(analizza_effetto_venerdi(df_prep))))
check("analizza_trend_temporali", invisible(capture.output(analizza_trend_temporali(df_prep))))
check("analizza_settori", invisible(capture.output(analizza_settori(df_prep))))
check("crea_grafici", invisible(capture.output(crea_grafici(df_prep, output_dir = scratch_out))))
check("crea_figure_ricerca", invisible(capture.output(crea_figure_ricerca(df_prep, output_dir = scratch_out))))
n_png <- length(list.files(scratch_out, pattern = "\\.png$"))
check(sprintf("PNG generati (%d)", n_png), stopifnot(n_png >= 7))

cat("\n== 1b. Analisi precettazioni ==\n")
res_prec <- NULL
check("analizza_precettazioni su dati sintetici",
      invisible(capture.output(res_prec <- analizza_precettazioni(df_sint))))
check("precettazioni trovate nei sintetici",
      stopifnot(!is.null(res_prec), nrow(res_prec$dettaglio) > 0))
check("precettazioni: NULL senza colonna note",
      stopifnot(is.null(suppressMessages(
        analizza_precettazioni(data.frame(data = "01/01/2024", stato = "Effettuato"))))))
check("precettazioni: NULL con note tutte vuote",
      stopifnot(is.null(analizza_precettazioni(
        data.frame(data = "01/01/2024", stato = "Effettuato", note = "")))))

cat("\n== 1d. Analisi comparti ==\n")
res_comp <- NULL
check("analizza_comparti su dati sintetici",
      invisible(capture.output(res_comp <- analizza_comparti(df_sint))))
check("comparti: tabella per comparto presente",
      stopifnot(!is.null(res_comp), nrow(res_comp$per_comparto) >= 1,
                all(c("pct_venlun", "gg_sciopero_anno") %in% names(res_comp$per_comparto))))
check("comparti: per_bacino NULL senza provincia",
      stopifnot(is.null(res_comp$per_bacino)))
check("comparti: NULL senza settore",
      stopifnot(is.null(suppressMessages(analizza_comparti(
        data.frame(data = "01/01/2024", stato = "Effettuato"))))))

cat("\n== 1e. Analisi durata ==\n")
check("durata: NULL senza colonna modalita",
      stopifnot(is.null(suppressMessages(analizza_durata(df_sint)))))
df_mod <- data.frame(
  data = c("03/01/2025", "10/01/2025", "17/01/2025", "24/01/2025"),
  stato = "Effettuato",
  settore = "Trasporto pubblico locale",
  modalita = c("4 ORE: DALLE 13.00 ALLE 17.00", "24 ORE",
               "8 ORE: DALLE 9.01 ALLE 17.00", "INTERA GIORNATA"))
res_dur <- NULL
check("analizza_durata classifica le modalita",
      invisible(capture.output(res_dur <- analizza_durata(df_mod))))
check("durata: classi attese",
      stopifnot(setequal(res_dur$per_tipo$tipo_durata,
                         c("Fino a 4 ore", "Giornata intera", "5-23 ore")),
                res_dur$per_tipo$n[res_dur$per_tipo$tipo_durata == "Giornata intera"] == 2))

cat("\n== 1c. Analisi revoche ==\n")
res_rev <- NULL
check("analizza_revoche su dati sintetici",
      invisible(capture.output(res_rev <- analizza_revoche(df_sint))))
check("revoche: quota e tabelle presenti",
      stopifnot(!is.null(res_rev), res_rev$quota_revocati > 0,
                nrow(res_rev$per_giorno) == 7,
                all(c("giorno", "Effettuato", "Revocato") %in% names(res_rev$distribuzione))))
check("revoche: NULL senza colonna stato",
      stopifnot(is.null(suppressMessages(
        analizza_revoche(data.frame(data = "01/01/2024"))))))

cat("\n== 1f. Analisi adesioni ==\n")
check("adesioni: NULL se il file manca",
      stopifnot(is.null(suppressMessages(analizza_adesioni("file_inesistente.csv")))))
tmp_ad <- file.path(tempdir(), "adesioni_test.csv")
write.csv(data.frame(
  data = as.character(seq(as.Date("2024-01-05"), by = "7 days", length.out = 12)),
  proclamante = "SIGLA",
  adesione_pct = c(10, 12, 15, 9, 20, 11, 14, 8, 16, 13, 10, 18),
  fonte = "test", data_download = "2026-01-01"), tmp_ad, row.names = FALSE)
res_ad <- NULL
check("analizza_adesioni su CSV di test",
      invisible(capture.output(res_ad <- analizza_adesioni(tmp_ad))))
check("adesioni: tabella per giorno presente",
      stopifnot(!is.null(res_ad), nrow(res_ad$per_giorno) >= 1,
                all(c("giorno", "mediana") %in% names(res_ad$per_giorno))))

cat("\n== 2. Intrappolamento errori: schema ==\n")
attende_errore("manca colonna 'data'",
               prepara_dati(data.frame(giorno = "01/01/2024", stato = "Effettuato")),
               "Colonna obbligatoria 'data' assente")
attende_errore("date non riconosciute",
               prepara_dati(data.frame(data = c("boh", "???"), stato = "Effettuato")),
               "Nessuna data riconosciuta")
attende_errore("nessun Effettuato",
               prepara_dati(data.frame(data = "01/01/2024", stato = "Revocato")),
               "Nessuno sciopero con stato")

cat("\n== 3. Colonne opzionali mancanti: warning + default ==\n")
w <- character(0)
df_min <- withCallingHandlers(
  prepara_dati(data.frame(data = c("05/01/2024", "2024-01-12"))),
  warning = function(x) { w <<- c(w, conditionMessage(x)); invokeRestart("muffleWarning") }
)
check("solo 'data': pipeline non si rompe", stopifnot(nrow(df_min) == 2))
check("warning emessi per colonne assenti",
      stopifnot(any(grepl("'stato' assente", w)), any(grepl("'settore' assente", w))))
check("formati misti DD/MM/YYYY + ISO parsati",
      stopifnot(identical(df_min$data, as.Date(c("2024-01-05", "2024-01-12")))))

cat("\n== 4. Righe con date invalide scartate con warning ==\n")
w2 <- character(0)
df_mix <- withCallingHandlers(
  prepara_dati(data.frame(data = c("05/01/2024", "data-rotta", "12/01/2024"),
                          stato = "Effettuato")),
  warning = function(x) { w2 <<- c(w2, conditionMessage(x)); invokeRestart("muffleWarning") }
)
check("riga invalida scartata", stopifnot(nrow(df_mix) == 2))
check("warning di scarto emesso", stopifnot(any(grepl("data non riconosciuta", w2))))

cat(sprintf("\n== RISULTATO: %d PASS, %d FAIL ==\n", ok, ko))
if (ko > 0) quit(status = 1)
