#!/usr/bin/env Rscript
# =============================================================================
# Script per analisi scioperi nei trasporti italiani
# Fonte: MIT (scioperi.mit.gov.it) + elaborazioni statistiche
# 
# Requisiti: install.packages(c("dplyr", "lubridate", "ggplot2",
#                                "tidyr", "patchwork", "xml2"))
# =============================================================================

library(dplyr)
library(lubridate)
library(ggplot2)
library(tidyr)
library(patchwork)

# =============================================================================
# CONFIGURAZIONE
# =============================================================================

# Directory output
OUTPUT_DIR <- "output_scioperi"
dir.create(OUTPUT_DIR, showWarnings = FALSE, recursive = TRUE)

# =============================================================================
# FUNZIONI DI SCRAPING
# =============================================================================

#' Scarica scioperi dal feed RSS MIT
#' Nota: il feed copre solo gli scioperi futuri (~2 mesi). Eseguire
#' periodicamente per accumulare uno storico in scioperi_dati.csv.
scarica_rss <- function() {

  cat("Tentativo di scaricamento dal feed RSS MIT...\n")

  RSS_URL <- "https://scioperi.mit.gov.it/mit2/public/scioperi/rss"

  tryCatch({
    feed  <- xml2::read_xml(RSS_URL)
    items <- xml2::xml_find_all(feed, "//item")

    if (length(items) == 0) {
      warning("Nessun elemento nel feed RSS")
      return(NULL)
    }

    parse_item <- function(item) {
      title <- xml2::xml_text(xml2::xml_find_first(item, "title"))
      desc  <- xml2::xml_text(xml2::xml_find_first(item, "description"))
      guid  <- xml2::xml_text(xml2::xml_find_first(item, "guid"))

      # Estrae campo da descrizione (valori terminati da <br/>)
      campo <- function(nome) {
        m <- regmatches(desc, regexpr(paste0(nome, ": ([^<]+)"), desc, perl = TRUE))
        if (length(m) == 0) return(NA_character_)
        trimws(sub(paste0(nome, ": "), "", m))
      }

      data.frame(
        id                 = sub(".*/", "", guid),
        data               = trimws(sub(".*Data inizio: (\\d{2}/\\d{2}/\\d{4}).*", "\\1", title)),
        data_fine          = campo("Data fine"),
        settore            = trimws(sub(".*Settore: (.*?) - Rilevanza.*", "\\1", title)),
        rilevanza          = trimws(sub(".*Rilevanza: (.*?) - Regione.*", "\\1", title)),
        regione            = trimws(sub(".*Regione: (.*?) - Provincia.*", "\\1", title)),
        provincia          = trimws(sub(".*Provincia: (.*)$", "\\1", title)),
        sindacati          = campo("Sindacati"),
        categoria          = campo("Categoria interessata"),
        modalita           = campo("modalità"),
        data_proclamazione = campo("Data proclamazione"),
        fonte              = "MIT - feed RSS scioperi.mit.gov.it",
        data_download      = as.character(Sys.Date()),
        stringsAsFactors   = FALSE
      )
    }

    df <- do.call(rbind, lapply(items, parse_item))
    cat(sprintf("✓ Scaricati %d scioperi dal feed RSS\n", nrow(df)))
    cat(sprintf("  Copertura: %s → %s\n", min(df$data, na.rm = TRUE), max(df$data, na.rm = TRUE)))
    cat("  NOTA: il feed copre solo scioperi futuri (~2 mesi)\n\n")
    return(df)

  }, error = function(e) {
    warning(sprintf("Errore RSS: %s", e$message))
    return(NULL)
  })
}

#' Genera un dataset di esempio con bias verso il venerdì, con lo stesso
#' schema del CSV storico MIT, per testare la pipeline senza dati reali.
genera_dati_esempio <- function(n_scioperi = 500, seed = 42) {
  set.seed(seed)
  df <- data.frame(
    data = seq.Date(as.Date("2022-01-01"), as.Date("2025-12-31"),
                    length.out = n_scioperi),
    stato = sample(c("Effettuato", "Revocato", "Differito"), n_scioperi,
                   replace = TRUE, prob = c(0.8, 0.15, 0.05)),
    settore = sample(c("Trasporto pubblico locale", "Ferroviario", "Aereo"),
                     n_scioperi, replace = TRUE, prob = c(0.5, 0.3, 0.2)),
    rilevanza = sample(c("Nazionale", "Regionale", "Provinciale"), n_scioperi,
                       replace = TRUE, prob = c(0.3, 0.3, 0.4)),
    sindacati = sample(c("USB", "CGIL", "CISL, UIL", "COBAS", "ORSA"),
                       n_scioperi, replace = TRUE),
    note = sample(c("", "ORDINANZA MINISTERIALE DI RIDUZIONE DURATA",
                    "ORDINANZA PREFETTO DI DIFFERIMENTO"),
                  n_scioperi, replace = TRUE, prob = c(0.95, 0.03, 0.02)),
    fonte = "DATI SIMULATI (solo test, nessuna fonte reale)",
    data_download = as.character(Sys.Date())
  )

  # Bias verso venerdì: sposta ~30% delle date al venerdì della stessa settimana
  idx <- sample.int(n_scioperi, round(n_scioperi * 0.3))
  df$data[idx] <- df$data[idx] + (5 - wday(df$data[idx], week_start = 1))

  df
}

# =============================================================================
# FUNZIONI DI ANALISI
# =============================================================================

#' Prepara i dati per l'analisi
#'
#' @param df Data frame grezzo
#' @return Data frame pulito e arricchito
SETTORI_TRASPORTI <- c(
  "Trasporto pubblico locale",
  "Aereo",
  "Ferroviario",
  "Trasporto merci",
  "Marittimo",
  "Appalti ferroviari",
  "Circolazione e sicurezza stradale"
)

# Colonne opzionali e valore usato quando mancano nel CSV di input
COLONNE_OPZIONALI <- c(stato     = "Effettuato",
                       settore   = "Sconosciuto",
                       rilevanza = "Non specificata",
                       sindacati = "",
                       note      = "")

#' Verifica lo schema del data frame in ingresso.
#' Errore esplicito se manca la colonna obbligatoria 'data'; le colonne
#' opzionali assenti vengono create con un default (con warning), così un
#' cambio di schema sul portale MIT non produce errori criptici a valle.
valida_dati <- function(df) {
  if (!"data" %in% names(df)) {
    stop(sprintf(paste0(
      "Colonna obbligatoria 'data' assente.\n",
      "  Colonne trovate: %s\n",
      "  Se il portale MIT ha cambiato lo schema, aggiorna la mappatura in\n",
      "  riga_a_dict() (download_dati_mit.sh) o rinomina le colonne del CSV."),
      paste(names(df), collapse = ", ")), call. = FALSE)
  }
  for (col in names(COLONNE_OPZIONALI)) {
    if (!col %in% names(df)) {
      warning(sprintf("Colonna '%s' assente: uso il default \"%s\"",
                      col, COLONNE_OPZIONALI[[col]]), call. = FALSE)
      df[[col]] <- COLONNE_OPZIONALI[[col]]
    }
  }
  df
}

#' Converte date sia nel formato MIT (DD/MM/YYYY) sia ISO (YYYY-MM-DD)
parse_data <- function(x) {
  if (inherits(x, "Date")) return(x)
  x <- trimws(as.character(x))
  d <- as.Date(x, format = "%d/%m/%Y")
  iso <- is.na(d) & grepl("^\\d{4}-\\d{2}-\\d{2}$", x)
  d[iso] <- as.Date(x[iso], format = "%Y-%m-%d")
  d
}

prepara_dati <- function(df) {

  df <- valida_dati(df)

  raw_date <- df$data
  df$data <- parse_data(raw_date)
  if (all(is.na(df$data))) {
    stop(sprintf(paste0(
      "Nessuna data riconosciuta (attesi DD/MM/YYYY o YYYY-MM-DD).\n",
      "  Primi valori trovati: %s"),
      paste(head(unique(as.character(raw_date)), 3), collapse = ", ")),
      call. = FALSE)
  }
  n_scartate <- sum(is.na(df$data) & !is.na(raw_date) & raw_date != "")
  if (n_scartate > 0) {
    warning(sprintf("%d righe con data non riconosciuta: scartate", n_scartate),
            call. = FALSE)
  }

  df_clean <- df %>%
    filter(!is.na(data)) %>%
    # Solo scioperi effettivamente svolti (esclusi revocati/sospesi/differiti)
    filter(grepl("^Effettuato", stato, ignore.case = TRUE))

  if (nrow(df_clean) == 0) {
    stop(sprintf(paste0(
      "Nessuno sciopero con stato 'Effettuato*' dopo il filtro.\n",
      "  Valori di 'stato' presenti: %s\n",
      "  Se il portale MIT ha cambiato le etichette, adatta il filtro in prepara_dati()."),
      paste(head(unique(df$stato), 10), collapse = ", ")), call. = FALSE)
  }

  df_clean <- df_clean %>%
    mutate(
      # Aggrega settori di trasporto in un'unica categoria
      settore = ifelse(settore %in% SETTORI_TRASPORTI, "Trasporti", settore),

      # Estrai componenti temporali
      anno = year(data),
      mese = month(data),
      giorno_settimana_num = wday(data, week_start = 1), # 1=Lun, 7=Dom
      settimana_anno = week(data),

      # Etichette italiane per grafici
      giorno_settimana_ita = factor(wday(data, week_start = 1), levels = 1:7,
        labels = c("Lunedì","Martedì","Mercoledì","Giovedì","Venerdì","Sabato","Domenica")),
      mese_nome_ita = factor(month(data), levels = 1:12,
        labels = c("Gen","Feb","Mar","Apr","Mag","Giu","Lug","Ago","Set","Ott","Nov","Dic")),

      # Identifica weekend
      is_weekend = giorno_settimana_num %in% c(6, 7),

      # Identifica venerdì
      is_venerdi = giorno_settimana_num == 5,
      is_lunedi = giorno_settimana_num == 1,

      # Identifica ponti (giorno vicino a festivo)
      is_ponte = identifica_ponte(data)
    )
  
  return(df_clean)
}

#' Identifica se una data è vicina a un festivo (potenziale ponte)
#' 
#' @param date_vec Vettore di date
#' @return Vettore logico
identifica_ponte <- function(date_vec) {

  # Festività calcolate dinamicamente per gli anni presenti nei dati,
  # così la pipeline copre 2014-2021 (storico MIT) e qualsiasi anno futuro
  # senza dover aggiornare a mano elenchi hardcoded.
  anni <- sort(unique(lubridate::year(date_vec)))
  anni <- anni[!is.na(anni)]
  festivi <- festivita_italiane(anni)

  # Una data è "ponte" se è a ±2 giorni da un festivo
  is_ponte <- sapply(date_vec, function(d) {
    any(abs(d - festivi) <= 2)
  })

  return(is_ponte)
}

#' Domenica di Pasqua (calendario gregoriano) — algoritmo di Gauss/Meeus
#' @param anno Vettore di anni (interi)
#' @return Vettore di Date (domenica di Pasqua)
pasqua <- function(anno) {
  a <- anno %% 19
  b <- anno %/% 100
  c <- anno %% 100
  d <- b %/% 4
  e <- b %% 4
  f <- (b + 8) %/% 25
  g <- (b - f + 1) %/% 3
  h <- (19 * a + b - d - g + 15) %% 30
  i <- c %/% 4
  k <- c %% 4
  l <- (32 + 2 * e + 2 * i - h - k) %% 7
  m <- (a + 11 * h + 22 * l) %/% 451
  mese   <- (h + l - 7 * m + 114) %/% 31
  giorno <- ((h + l - 7 * m + 114) %% 31) + 1
  as.Date(sprintf("%d-%02d-%02d", anno, mese, giorno))
}

#' Festività nazionali italiane per uno o più anni (Pasqua mobile inclusa)
#' @param anni Vettore di anni (interi)
#' @return Vettore di Date, ordinato
festivita_italiane <- function(anni) {
  fisse <- c("01-01",  # Capodanno
             "01-06",  # Epifania
             "04-25",  # Liberazione
             "05-01",  # Festa del Lavoro
             "06-02",  # Festa della Repubblica
             "08-15",  # Ferragosto
             "11-01",  # Ognissanti
             "12-08",  # Immacolata
             "12-25",  # Natale
             "12-26")  # Santo Stefano

  festivi <- unlist(lapply(anni, function(y) {
    domenica_pasqua <- pasqua(y)
    c(as.Date(sprintf("%d-%s", y, fisse)),
      domenica_pasqua,        # Pasqua
      domenica_pasqua + 1)    # Lunedì dell'Angelo (Pasquetta)
  }))

  sort(as.Date(festivi, origin = "1970-01-01"))
}

#' Analizza l'effetto venerdì
analizza_effetto_venerdi <- function(df) {
  
  cat("\n=== ANALISI EFFETTO VENERDÌ ===\n\n")
  
  # Distribuzione per giorno settimana (.drop = FALSE: mantiene i giorni
  # senza scioperi, il chi-quadrato richiede tutte e 7 le classi)
  dist_giorni <- df %>%
    count(giorno_settimana_ita, .drop = FALSE) %>%
    mutate(percentuale = n / sum(n) * 100)

  print(dist_giorni)

  # Test chi-quadrato per verificare se la distribuzione è uniforme
  # H0: gli scioperi sono distribuiti uniformemente
  chi_test <- chisq.test(dist_giorni$n, p = rep(1/7, 7))
  
  cat("\n--- Test Chi-quadrato (uniformità distribuzione) ---\n")
  print(chi_test)
  
  if (chi_test$p.value < 0.05) {
    cat("\n✓ La distribuzione NON è uniforme (p < 0.05)\n")
    cat("  → Esiste un pattern statisticamente significativo\n")
  }
  
  # Percentuale venerdì
  pct_venerdi <- sum(df$is_venerdi) / nrow(df) * 100
  cat(sprintf("\nPercentuale scioperi di venerdì: %.1f%%\n", pct_venerdi))
  cat(sprintf("Atteso se casuale: %.1f%%\n", 100/7))
  
  if (pct_venerdi > 100/7 * 1.5) {
    cat("→ FORTE sovrarappresentazione del venerdì\n")
  }
  
  # Effetto ponte
  ponte_venerdi <- df %>%
    filter(is_venerdi) %>%
    summarise(
      totale = n(),
      con_ponte = sum(is_ponte),
      pct_ponte = con_ponte / totale * 100
    )
  
  cat(sprintf("\nDei venerdì, %.1f%% sono vicini a festivi (ponti)\n", 
              ponte_venerdi$pct_ponte))
  
  return(list(
    distribuzione = dist_giorni,
    chi_test = chi_test,
    pct_venerdi = pct_venerdi,
    effetto_ponte = ponte_venerdi
  ))
}

#' Analizza trend temporali
analizza_trend_temporali <- function(df) {
  
  cat("\n=== ANALISI TREND TEMPORALI ===\n\n")
  
  # Scioperi per anno
  per_anno <- df %>%
    count(anno) %>%
    arrange(anno)
  
  cat("Scioperi per anno:\n")
  print(per_anno)
  
  # Calcola variazione percentuale anno su anno
  if (nrow(per_anno) > 1) {
    per_anno <- per_anno %>%
      mutate(
        variazione = (n - lag(n)) / lag(n) * 100
      )
    cat("\nVariazioni percentuali:\n")
    print(per_anno %>% select(anno, n, variazione))
  }
  
  # Scioperi per mese (stagionalità)
  per_mese <- df %>%
    count(mese) %>%
    arrange(mese) %>%
    mutate(
      mese_nome = c("Gennaio","Febbraio","Marzo","Aprile","Maggio","Giugno",
                    "Luglio","Agosto","Settembre","Ottobre","Novembre","Dicembre")[mese],
      percentuale = n / sum(n) * 100
    )
  
  cat("\nDistribuzione mensile:\n")
  print(per_mese %>% select(mese_nome, n, percentuale))
  
  return(list(
    per_anno = per_anno,
    per_mese = per_mese
  ))
}

#' Trend della collocazione settimanale nel tempo: regressione logistica
#' della probabilità che uno sciopero cada di venerdì / lunedì / nel blocco
#' ven-sab-dom-lun, sull'anno. Esclude l'anno più recente (potenzialmente
#' parziale). Confronta anche il primo e l'ultimo quadriennio completo.
#' Richiede il data frame PREPARATO (colonne is_venerdi, is_lunedi, ...).
analizza_trend_collocazione <- function(df) {

  cat("\n=== TREND DELLA COLLOCAZIONE SETTIMANALE ===\n\n")

  anni <- sort(unique(df$anno))
  if (length(anni) < 4) {
    cat("[INFO] Servono almeno 4 anni di dati: analisi saltata\n")
    return(invisible(NULL))
  }
  d <- df %>% filter(anno < max(anni))   # esclude l'anno parziale
  cat(sprintf("Anni considerati (completi): %d-%d\n\n", min(d$anno), max(d$anno)))

  d$we4 <- d$giorno_settimana_num %in% c(5, 6, 7, 1)  # ven-sab-dom-lun

  trend <- lapply(list(venerdi = d$is_venerdi, lunedi = d$is_lunedi,
                       ven_lun_we = d$we4), function(y) {
    m <- glm(y ~ d$anno, family = binomial)
    co <- summary(m)$coefficients[2, ]
    list(coeff = co[1], p = co[4])
  })
  for (nome in names(trend)) {
    cat(sprintf("%-10s: coeff/anno = %+.4f  p = %.4f\n",
                nome, trend[[nome]]$coeff, trend[[nome]]$p))
  }

  # Primo vs ultimo quadriennio completo
  a <- sort(unique(d$anno))
  q1 <- a[1:4]; q2 <- a[(length(a) - 3):length(a)]
  quadrenni <- d %>%
    mutate(periodo = case_when(anno %in% q1 ~ sprintf("%d-%d", min(q1), max(q1)),
                               anno %in% q2 ~ sprintf("%d-%d", min(q2), max(q2)),
                               TRUE ~ NA_character_)) %>%
    filter(!is.na(periodo)) %>%
    group_by(periodo) %>%
    summarise(n = n(),
              pct_venlun = round(mean(is_venerdi | is_lunedi) * 100, 1),
              pct_we4 = round(mean(giorno_settimana_num %in% c(5, 6, 7, 1)) * 100, 1),
              .groups = "drop")
  cat("\nPrimo vs ultimo quadriennio completo:\n")
  print(as.data.frame(quadrenni), row.names = FALSE)

  return(list(trend = trend, quadrenni = quadrenni))
}

#' Analizza per settore (se disponibile)
analizza_settori <- function(df) {
  
  if (!"settore" %in% names(df)) {
    cat("\n[INFO] Colonna 'settore' non disponibile\n")
    return(NULL)
  }
  
  cat("\n=== ANALISI PER SETTORE ===\n\n")
  
  per_settore <- df %>%
    count(settore, sort = TRUE) %>%
    mutate(percentuale = n / sum(n) * 100)
  
  print(per_settore)
  
  # Effetto venerdì per settore
  venerdi_settore <- df %>%
    group_by(settore) %>%
    summarise(
      totale = n(),
      venerdi = sum(is_venerdi),
      pct_venerdi = venerdi / totale * 100
    ) %>%
    arrange(desc(pct_venerdi))
  
  cat("\nPercentuale venerdì per settore:\n")
  print(venerdi_settore)
  
  return(list(
    per_settore = per_settore,
    venerdi_settore = venerdi_settore
  ))
}

#' Confronto tra comparti (settori MIT originali, senza l'aggregazione in
#' "Trasporti" fatta da prepara_dati) e tra bacini (province) sul pattern
#' venerdì/lunedì. Va chiamata sul dataset GREZZO.
analizza_comparti <- function(df,
                              settori_focus = c("Trasporto pubblico locale",
                                                "Ferroviario"),
                              min_n_bacino = 50) {

  if (!all(c("stato", "settore") %in% names(df))) {
    cat("\n[INFO] Colonne 'stato'/'settore' non disponibili: analisi comparti saltata\n")
    return(invisible(NULL))
  }

  cat("\n=== ANALISI COMPARTI E BACINI (settori originali, effettuati) ===\n\n")

  d <- df %>%
    filter(grepl("^Effettuato", stato, ignore.case = TRUE)) %>%
    mutate(data_p = parse_data(data),
           gs   = wday(data_p, week_start = 1),
           anno = year(data_p)) %>%
    filter(!is.na(gs))

  per_comparto <- d %>%
    filter(settore %in% settori_focus) %>%
    group_by(settore) %>%
    summarise(
      n = n(),
      gg_sciopero_anno = round(n_distinct(data_p) / n_distinct(anno), 1),
      pct_ven    = round(mean(gs == 5) * 100, 1),
      pct_lun    = round(mean(gs == 1) * 100, 1),
      pct_venlun = round(mean(gs %in% c(1, 5)) * 100, 1),
      pct_sabdom = round(mean(gs %in% c(6, 7)) * 100, 1),
      .groups = "drop"
    )
  cat("Pattern settimanale per comparto:\n")
  print(as.data.frame(per_comparto), row.names = FALSE)

  per_bacino <- NULL
  if ("provincia" %in% names(df)) {
    per_bacino <- d %>%
      filter(settore == "Trasporto pubblico locale",
             !is.na(provincia), !provincia %in% c("", "Tutte")) %>%
      group_by(provincia) %>%
      summarise(
        n = n(),
        gg_anno    = round(n_distinct(data_p) / n_distinct(anno), 1),
        pct_ven    = round(mean(gs == 5) * 100, 1),
        pct_lun    = round(mean(gs == 1) * 100, 1),
        pct_venlun = round(mean(gs %in% c(1, 5)) * 100, 1),
        .groups = "drop"
      ) %>%
      filter(n >= min_n_bacino) %>%
      arrange(desc(n))
    cat(sprintf("\nPattern Ven+Lun per bacino TPL (province con n >= %d):\n",
                min_n_bacino))
    print(as.data.frame(per_bacino), row.names = FALSE)
  }

  return(list(per_comparto = per_comparto, per_bacino = per_bacino))
}

#' Classifica la durata degli scioperi dal testo della colonna 'modalita'
#' (es. "4 ORE: DALLE 13.00 ALLE 17.00", "24 ORE", "INTERA GIORNATA").
#' Effettuati soltanto; va chiamata sul dataset GREZZO (serve 'modalita').
analizza_durata <- function(df) {

  if (!"modalita" %in% names(df)) {
    cat("\n[INFO] Colonna 'modalita' non disponibile: analisi durata saltata\n")
    return(invisible(NULL))
  }
  if (!"stato" %in% names(df)) df$stato <- "Effettuato"

  cat("\n=== ANALISI DURATA (dalla colonna 'modalita') ===\n\n")

  d <- df %>%
    filter(grepl("^Effettuato", stato, ignore.case = TRUE)) %>%
    mutate(
      mod = toupper(trimws(ifelse(is.na(modalita), "", modalita))),
      gs  = wday(parse_data(data), week_start = 1),
      ore_num = suppressWarnings(as.numeric(
        sub("^.*?(\\d{1,2})\\s*(ORE|H).*$", "\\1", mod, perl = TRUE))),
      ore_num = ifelse(grepl("\\d{1,2}\\s*(ORE|H)", mod, perl = TRUE), ore_num, NA),
      tipo_durata = case_when(
        grepl("INTERA GIORNATA|INTERO TURNO|INTERA PRESTAZIONE|24 ORE|24H", mod) ~ "Giornata intera",
        !is.na(ore_num) & ore_num <= 4  ~ "Fino a 4 ore",
        !is.na(ore_num) & ore_num < 24  ~ "5-23 ore",
        TRUE ~ "Non classificata"
      )
    )

  per_tipo <- d %>%
    count(tipo_durata, sort = TRUE) %>%
    mutate(pct = round(n / sum(n) * 100, 1))
  cat("Durata degli scioperi effettuati:\n")
  print(as.data.frame(per_tipo), row.names = FALSE)

  # Quota 'giornata intera' per giorno della settimana nel TPL: se il giorno
  # allunga il weekend, lo sciopero è più spesso di giornata intera?
  per_giorno_tpl <- NULL
  if ("settore" %in% names(d)) {
    giorni <- c("Lunedì","Martedì","Mercoledì","Giovedì","Venerdì","Sabato","Domenica")
    per_giorno_tpl <- d %>%
      filter(settore == "Trasporto pubblico locale",
             tipo_durata != "Non classificata", !is.na(gs)) %>%
      group_by(gs) %>%
      summarise(n = n(),
                pct_max4h    = round(mean(tipo_durata == "Fino a 4 ore") * 100, 1),
                pct_giornata = round(mean(tipo_durata == "Giornata intera") * 100, 1),
                .groups = "drop") %>%
      mutate(giorno = giorni[gs]) %>%
      select(giorno, n, pct_max4h, pct_giornata)
    if (nrow(per_giorno_tpl) > 0) {
      cat("\nDurata per giorno della settimana (TPL, scioperi classificati):\n")
      print(as.data.frame(per_giorno_tpl), row.names = FALSE)
    }
  }

  return(list(per_tipo = per_tipo, per_giorno_tpl = per_giorno_tpl))
}

#' Confronta scioperi effettuati e revocati: distribuzione settimanale per
#' esito e quota di revoca per giorno proclamato.
#' Va chiamata sul dataset GREZZO (prima del filtro 'Effettuato'): i
#' revocati/sospesi/differiti sono metà dell'analisi.
analizza_revoche <- function(df) {

  if (!"stato" %in% names(df)) {
    cat("\n[INFO] Colonna 'stato' non disponibile: analisi revoche saltata\n")
    return(invisible(NULL))
  }

  cat("\n=== ANALISI REVOCHE ===\n\n")

  giorni <- c("Lunedì","Martedì","Mercoledì","Giovedì","Venerdì","Sabato","Domenica")

  d <- df %>%
    mutate(
      gs = wday(parse_data(data), week_start = 1),
      esito = ifelse(grepl("^Effettuato", stato, ignore.case = TRUE),
                     "Effettuato", "Revocato")
    ) %>%
    filter(!is.na(gs))

  n_rev <- sum(d$esito == "Revocato")
  quota <- n_rev / nrow(d) * 100
  cat(sprintf("Proclamazioni revocate/sospese/differite: %d su %d (%.1f%%)\n\n",
              n_rev, nrow(d), quota))

  # Distribuzione settimanale per esito
  dist <- d %>%
    count(esito, gs) %>%
    group_by(esito) %>%
    mutate(pct = round(n / sum(n) * 100, 1)) %>%
    ungroup() %>%
    mutate(giorno = factor(giorni[gs], levels = giorni)) %>%
    select(giorno, esito, pct) %>%
    pivot_wider(names_from = esito, values_from = pct) %>%
    arrange(giorno)
  cat("Distribuzione settimanale per esito (%):\n")
  print(as.data.frame(dist), row.names = FALSE)

  # Quota di revoca per giorno proclamato
  per_giorno <- d %>%
    group_by(gs) %>%
    summarise(proclamazioni = n(),
              pct_revocate = round(mean(esito == "Revocato") * 100, 1),
              .groups = "drop") %>%
    mutate(giorno = giorni[gs]) %>%
    select(giorno, proclamazioni, pct_revocate)
  cat("\nQuota di revoca per giorno proclamato:\n")
  print(as.data.frame(per_giorno), row.names = FALSE)

  # Le due distribuzioni differiscono?
  chi <- NULL
  conting <- d %>% count(esito, gs) %>%
    pivot_wider(names_from = gs, values_from = n, values_fill = 0)
  if (nrow(conting) == 2) {
    chi <- suppressWarnings(chisq.test(as.matrix(conting[, -1])))
    cat(sprintf("\nChi-quadrato effettuati vs revocati: X2=%.1f, p=%.3g\n",
                chi$statistic, chi$p.value))
  }

  # Quota revocati e collocazione dei revocati nei comparti principali
  per_settore <- NULL
  if ("settore" %in% names(df)) {
    per_settore <- df %>%
      mutate(gs = wday(parse_data(data), week_start = 1),
             esito = ifelse(grepl("^Effettuato", stato, ignore.case = TRUE),
                            "Effettuato", "Revocato")) %>%
      filter(!is.na(gs),
             settore %in% c("Trasporto pubblico locale", "Ferroviario")) %>%
      group_by(settore) %>%
      summarise(
        proclamazioni = n(),
        pct_revocati = round(mean(esito == "Revocato") * 100, 1),
        pct_venlun_revocati = round(
          mean(gs[esito == "Revocato"] %in% c(1, 5)) * 100, 1),
        .groups = "drop")
    cat("\nRevoche nei comparti principali:\n")
    print(as.data.frame(per_settore), row.names = FALSE)
  }

  return(list(quota_revocati = quota, distribuzione = dist,
              per_giorno = per_giorno, chi_test = chi,
              per_settore = per_settore))
}

#' Quantifica le precettazioni: ordinanze ministeriali/prefettizie di
#' riduzione durata o differimento, annotate dal MIT nella colonna 'note'.
#'
#' Va chiamata sul dataset GREZZO (prima del filtro 'Effettuato'), perché
#' un differimento per ordinanza finisce tra i revocati.
#' LIMITE: conta le ordinanze che il MIT annota in tabella — è una stima
#' per difetto; il riscontro puntuale sono le ordinanze pubblicate dal MIT.
analizza_precettazioni <- function(df) {

  if (!"note" %in% names(df)) {
    cat("\n[INFO] Colonna 'note' non disponibile: analisi precettazioni saltata\n")
    return(invisible(NULL))
  }
  if (!"stato" %in% names(df)) df$stato <- NA_character_
  if (!"settore" %in% names(df)) df$settore <- "Sconosciuto"

  cat("\n=== ANALISI PRECETTAZIONI (ordinanze annotate dal MIT) ===\n\n")

  prec <- df %>%
    mutate(
      nota = toupper(trimws(ifelse(is.na(note), "", note))),
      anno = year(parse_data(data)),
      is_ordinanza = grepl("ORDINANZA|ORD\\.?\\s*MIN", nota),
      tipo_ordinanza = case_when(
        !is_ordinanza ~ NA_character_,
        grepl("DIFFERIMENTO", nota) ~ "Differimento",
        grepl("RIDUZIONE|CONCENTRAZIONE|DURATA", nota) ~ "Riduzione durata",
        grepl("PREFETTO|PREFETTIZIA", nota) ~ "Prefettizia (non specificata)",
        TRUE ~ "Altro"
      ),
      autorita = ifelse(grepl("PREFETTO|PREFETTIZIA", nota), "Prefetto", "Ministro"),
      effettuato = grepl("^Effettuato", stato, ignore.case = TRUE)
    ) %>%
    filter(is_ordinanza)

  if (nrow(prec) == 0) {
    cat("Nessuna ordinanza trovata nelle note.\n")
    return(invisible(NULL))
  }

  cat(sprintf("Proclamazioni con ordinanza: %d su %d (%.2f%%)\n\n",
              nrow(prec), nrow(df), nrow(prec) / nrow(df) * 100))

  per_tipo <- prec %>% count(autorita, tipo_ordinanza, sort = TRUE)
  cat("Per autorità e tipo di intervento:\n")
  print(as.data.frame(per_tipo), row.names = FALSE)

  per_settore <- prec %>% count(settore, sort = TRUE)
  cat("\nPer settore:\n")
  print(as.data.frame(per_settore), row.names = FALSE)

  per_anno <- prec %>% count(anno)
  cat("\nPer anno:\n")
  print(as.data.frame(per_anno), row.names = FALSE)

  esiti <- prec %>%
    summarise(n = n(), effettuati = sum(effettuato),
              pct_non_effettuati = round(mean(!effettuato) * 100, 1))
  cat(sprintf("\nEsito: %d su %d scioperi precettati NON effettuati (%.1f%%)\n",
              esiti$n - esiti$effettuati, esiti$n, esiti$pct_non_effettuati))

  return(list(dettaglio = prec, per_tipo = per_tipo,
              per_settore = per_settore, per_anno = per_anno, esiti = esiti))
}

#' Analisi delle adesioni dichiarate dalle aziende (ATM Milano: tabella
#' pubblica dal 2016; ATAC Roma: comunicati su romamobilita.it dal 2014).
#' I CSV sono generati dagli script dati_adesioni/scarica_adesioni_*.py.
#' Test: l'adesione degli scioperi di venerdì differisce dagli altri giorni?
analizza_adesioni <- function(path = "dati_adesioni/atm_adesioni.csv",
                              azienda = "ATM Milano") {

  if (!file.exists(path)) {
    cat(sprintf("\n[INFO] %s non trovato: analisi adesioni %s saltata\n",
                path, azienda))
    cat("       (genera il file con lo script in dati_adesioni/)\n")
    return(invisible(NULL))
  }

  cat(sprintf("\n=== ANALISI ADESIONI %s (dichiarate dall'azienda) ===\n\n",
              toupper(azienda)))

  giorni <- c("Lunedì","Martedì","Mercoledì","Giovedì","Venerdì","Sabato","Domenica")
  a <- read.csv(path, stringsAsFactors = FALSE) %>%
    mutate(data = as.Date(data),
           gs = wday(data, week_start = 1)) %>%
    filter(!is.na(gs), !is.na(adesione_pct))

  cat(sprintf("Scioperi con adesione pubblicata: %d (%s -> %s)\n\n",
              nrow(a), min(a$data), max(a$data)))

  per_giorno <- a %>%
    group_by(gs) %>%
    summarise(n = n(),
              media = round(mean(adesione_pct), 1),
              mediana = round(median(adesione_pct), 1),
              .groups = "drop") %>%
    mutate(giorno = giorni[gs], pct_scioperi = round(n / sum(n) * 100)) %>%
    select(giorno, n, pct_scioperi, media, mediana)
  cat("Adesione per giorno della settimana:\n")
  print(as.data.frame(per_giorno), row.names = FALSE)

  ven <- a$adesione_pct[a$gs == 5]
  altri <- a$adesione_pct[a$gs != 5]
  test <- NULL
  if (length(ven) >= 5 && length(altri) >= 5) {
    test <- suppressWarnings(wilcox.test(ven, altri))
    cat(sprintf(paste0("\nVenerdì: n=%d, mediana=%.1f%% | Altri giorni: n=%d, ",
                       "mediana=%.1f%%\nWilcoxon: W=%.0f, p=%.3f\n"),
                length(ven), median(ven), length(altri), median(altri),
                test$statistic, test$p.value))
  }

  return(list(azienda = azienda, dati = a, per_giorno = per_giorno,
              test_venerdi = test))
}

#' Probabilità della "previsione falsificabile" pubblicata nell'articolo:
#' tra i prossimi n scioperi TPL proclamati, quelli collocati di venerdì o
#' lunedì saranno più numerosi di quelli collocati tra martedì e giovedì?
#' Calcolo esatto (multinomiale) sotto due ipotesi: frequenze storiche delle
#' proclamazioni TPL (tutti gli stati: la collocazione si sceglie alla
#' proclamazione) e collocazione casuale uniforme (2 giorni su 7 vs 3 su 7).
analizza_previsione <- function(df, n_scommessa = 20) {

  if (!"settore" %in% names(df)) {
    cat("\n[INFO] Colonna 'settore' non disponibile: analisi previsione saltata\n")
    return(invisible(NULL))
  }

  cat("\n=== PREVISIONE FALSIFICABILE (probabilità) ===\n\n")

  gs <- df %>%
    filter(settore == "Trasporto pubblico locale") %>%
    mutate(gs = wday(parse_data(data), week_start = 1)) %>%
    filter(!is.na(gs)) %>%
    pull(gs)

  p_storico <- c(venlun    = mean(gs %in% c(1, 5)),
                 margiogio = mean(gs %in% 2:4),
                 sabdom    = mean(gs %in% 6:7))
  p_caso <- c(venlun = 2/7, margiogio = 3/7, sabdom = 2/7)

  cat(sprintf("Proclamazioni TPL usate: %d\n", length(gs)))
  cat(sprintf("Frequenze storiche: ven+lun %.1f%% | mar-gio %.1f%% | sab+dom %.1f%%\n\n",
              p_storico[1] * 100, p_storico[2] * 100, p_storico[3] * 100))

  # P(X_venlun > X_margiogio) su n estrazioni, multinomiale esatta
  prob_vittoria <- function(p, n) {
    tot <- 0
    for (k1 in 0:n) {
      for (k2 in 0:(n - k1)) {
        if (k1 > k2) tot <- tot + dmultinom(c(k1, k2, n - k1 - k2), prob = p)
      }
    }
    tot
  }

  p_win_storico <- prob_vittoria(p_storico, n_scommessa)
  p_win_caso    <- prob_vittoria(p_caso, n_scommessa)

  cat(sprintf("Regola: su %d proclamazioni, scioperi ven+lun > scioperi mar-gio\n",
              n_scommessa))
  cat(sprintf("  P(previsione corretta) se la collocazione è CASUALE:  %.1f%%\n",
              p_win_caso * 100))
  cat(sprintf("  P(previsione corretta) con le frequenze STORICHE:     %.1f%%\n",
              p_win_storico * 100))

  return(list(n = n_scommessa, p_storico = p_storico,
              p_win_storico = p_win_storico, p_win_caso = p_win_caso))
}

# =============================================================================
# FUNZIONI DI VISUALIZZAZIONE
# =============================================================================

#' Crea grafici di analisi
crea_grafici <- function(df, output_dir = OUTPUT_DIR) {
  
  cat("\n=== GENERAZIONE GRAFICI ===\n")
  
  # Tema personalizzato
  theme_scioperi <- theme_minimal() +
    theme(
      plot.title = element_text(face = "bold", size = 14),
      axis.title = element_text(face = "bold"),
      legend.position = "bottom"
    )
  
  # 1. Distribuzione giornaliera
  p1 <- ggplot(df, aes(x = giorno_settimana_ita)) +
    geom_bar(aes(fill = is_venerdi), color = "black") +
    scale_fill_manual(values = c("grey70", "red3"),
                      labels = c("Altri giorni", "Venerdì")) +
    labs(
      title = "Distribuzione Scioperi per Giorno della Settimana",
      subtitle = "Evidenziato: Venerdì",
      x = "Giorno",
      y = "Numero Scioperi",
      fill = ""
    ) +
    theme_scioperi +
    geom_hline(yintercept = nrow(df) / 7, linetype = "dashed",
               color = "blue", alpha = 0.5)
  
  ggsave(file.path(output_dir, "01_distribuzione_giornaliera.png"), 
         p1, width = 10, height = 6, dpi = 300)
  cat("✓ Salvato: 01_distribuzione_giornaliera.png\n")
  
  # 2. Serie temporale
  scioperi_giorno <- df %>%
    count(data)
  
  p2 <- ggplot(scioperi_giorno, aes(x = data, y = n)) +
    geom_line(color = "steelblue", linewidth = 0.8) +
    geom_smooth(method = "loess", color = "red", se = TRUE, alpha = 0.2) +
    labs(
      title = "Andamento Temporale degli Scioperi",
      subtitle = "Linea rossa: trend (LOESS)",
      x = "Data",
      y = "Numero Scioperi"
    ) +
    theme_scioperi
  
  ggsave(file.path(output_dir, "02_serie_temporale.png"), 
         p2, width = 12, height = 6, dpi = 300)
  cat("✓ Salvato: 02_serie_temporale.png\n")
  
  # 3. Heatmap settimanale
  heatmap_data <- df %>%
    count(settimana_anno, giorno_settimana_num) %>%
    complete(settimana_anno, giorno_settimana_num, fill = list(n = 0))
  
  p3 <- ggplot(heatmap_data, aes(x = giorno_settimana_num, 
                                  y = settimana_anno, 
                                  fill = n)) +
    geom_tile(color = "white") +
    scale_fill_gradient(low = "white", high = "red3", name = "Scioperi") +
    scale_x_continuous(breaks = 1:7, 
                       labels = c("Lun", "Mar", "Mer", "Gio", "Ven", "Sab", "Dom")) +
    labs(
      title = "Heatmap Settimanale degli Scioperi",
      subtitle = "Pattern di concentrazione per giorno e settimana dell'anno",
      x = "Giorno della Settimana",
      y = "Settimana dell'Anno"
    ) +
    theme_scioperi +
    theme(panel.grid = element_blank())
  
  ggsave(file.path(output_dir, "03_heatmap_settimanale.png"), 
         p3, width = 10, height = 12, dpi = 300)
  cat("✓ Salvato: 03_heatmap_settimanale.png\n")
  
  # 4. Confronto ponte vs non-ponte
  if (sum(df$is_ponte) > 0) {
    ponte_summary <- df %>%
      group_by(is_venerdi, is_ponte) %>%
      summarise(n = n(), .groups = "drop") %>%
      mutate(
        categoria = case_when(
          is_venerdi & is_ponte ~ "Venerdì + Ponte",
          is_venerdi & !is_ponte ~ "Venerdì normale",
          !is_venerdi & is_ponte ~ "Altri gg + Ponte",
          TRUE ~ "Altri giorni"
        )
      )
    
    p4 <- ggplot(ponte_summary, aes(x = reorder(categoria, -n), y = n, fill = categoria)) +
      geom_bar(stat = "identity", color = "black") +
      scale_fill_manual(values = c("Venerdì + Ponte" = "red3",
                                    "Venerdì normale" = "orange",
                                    "Altri gg + Ponte" = "steelblue",
                                    "Altri giorni" = "grey70")) +
      labs(
        title = "Effetto 'Weekend Lungo'",
        subtitle = "Confronto tra scioperi vicini a festivi e giorni normali",
        x = "",
        y = "Numero Scioperi"
      ) +
      theme_scioperi +
      theme(legend.position = "none") +
      geom_text(aes(label = n), vjust = -0.5, fontface = "bold")
    
    ggsave(file.path(output_dir, "04_effetto_ponte.png"), 
           p4, width = 10, height = 6, dpi = 300)
    cat("✓ Salvato: 04_effetto_ponte.png\n")
  }
  
  # 5. Trend annuale (se multipli anni)
  if (length(unique(df$anno)) > 1) {
    per_anno <- df %>%
      count(anno)
    
    p5 <- ggplot(per_anno, aes(x = anno, y = n)) +
      geom_line(color = "steelblue", linewidth = 1.5) +
      geom_point(color = "red3", size = 4) +
      geom_text(aes(label = n), vjust = -1, fontface = "bold") +
      labs(
        title = "Evoluzione Annuale degli Scioperi",
        x = "Anno",
        y = "Numero Scioperi"
      ) +
      theme_scioperi +
      scale_x_continuous(breaks = unique(df$anno))
    
    ggsave(file.path(output_dir, "05_trend_annuale.png"), 
           p5, width = 10, height = 6, dpi = 300)
    cat("✓ Salvato: 05_trend_annuale.png\n")
  }
  
  cat("\n")
}

# =============================================================================
# FIGURE DI RICERCA (2 figure multi-pannello)
#
# Ogni pannello è calcolato ESCLUSIVAMENTE dal dataset MIT passato in input:
# nessun valore esterno, stimato o hardcoded. Ogni numero mostrato è
# riproducibile e verificabile dalla fonte originale (scioperi.mit.gov.it).
# =============================================================================

crea_figure_ricerca <- function(df, output_dir = OUTPUT_DIR) {

  cat("\n=== FIGURE DI RICERCA ===\n")

  MESI_BREVI <- c("Gen","Feb","Mar","Apr","Mag","Giu","Lug","Ago","Set","Ott","Nov","Dic")
  GIORNI_FER <- c("Lunedì","Martedì","Mercoledì","Giovedì","Venerdì")

  th <- theme_minimal(base_size = 10) +
    theme(
      plot.background  = element_rect(fill = "#f5f7fa", color = NA),
      panel.background = element_rect(fill = "#ffffff", color = NA),
      plot.title    = element_text(face = "bold", size = 11),
      plot.subtitle = element_text(size = 8.5, color = "grey40"),
      axis.title    = element_text(size = 9),
      axis.text     = element_text(size = 8),
      legend.position = "bottom",
      legend.text   = element_text(size = 8),
      plot.margin   = margin(8, 8, 8, 8)
    )

  th_pie <- th +
    theme(axis.text.x  = element_blank(), axis.text.y  = element_blank(),
          axis.title.x = element_blank(), axis.title.y = element_blank(),
          panel.grid   = element_blank(), axis.ticks   = element_blank())

  fonte_sub <- sprintf("Fonte: MIT – scioperi.mit.gov.it  |  %d scioperi effettuati  |  %s – %s",
                       nrow(df),
                       format(min(df$data, na.rm = TRUE), "%d/%m/%Y"),
                       format(max(df$data, na.rm = TRUE), "%d/%m/%Y"))

  # ----------------------------------------------------------------
  # FIGURA 1 — Effetto "Weekend Lungo" (2x2)
  # ----------------------------------------------------------------

  # P1: Distribuzione giornaliera con Venerdì e Lunedì evidenziati
  per_g <- df %>%
    count(giorno_settimana_ita, .drop = FALSE) %>%
    mutate(
      pct  = n / sum(n) * 100,
      tipo = case_when(
        giorno_settimana_ita == "Venerdì" ~ "Venerdì",
        giorno_settimana_ita == "Lunedì"  ~ "Lunedì",
        TRUE                              ~ "Altri giorni"
      )
    )
  pct_ven <- per_g$pct[per_g$giorno_settimana_ita == "Venerdì"]
  pct_lun <- per_g$pct[per_g$giorno_settimana_ita == "Lunedì"]
  n_tot   <- sum(per_g$n)

  f1p1 <- ggplot(per_g, aes(x = giorno_settimana_ita, y = n, fill = tipo)) +
    geom_col(color = "white", width = 0.75) +
    geom_hline(yintercept = n_tot / 7, linetype = "dashed", color = "navy", linewidth = 0.6) +
    geom_text(aes(label = sprintf("%.0f%%", pct)), vjust = -0.6, size = 3, fontface = "bold") +
    annotate("text", x = 0.65, y = n_tot / 7 + max(per_g$n) * 0.04,
             label = "Atteso (14.3%)", color = "navy", size = 2.4, hjust = 0) +
    scale_fill_manual(
      values = c("Venerdì" = "#e74c3c", "Lunedì" = "#e67e22", "Altri giorni" = "#95a5a6"),
      name = NULL) +
    scale_y_continuous(expand = expansion(mult = c(0, .22))) +
    labs(title = 'Distribuzione Settimanale — Effetto "Weekend Lungo"',
         subtitle = sprintf("Venerdì: %.1f%%  |  Lunedì: %.1f%%  |  Casuale atteso: 14.3%%",
                            pct_ven, pct_lun),
         x = NULL, y = "N. Scioperi") +
    th + theme(legend.position = "top")

  # P2: Heatmap scioperi per Giorno × Mese (solo giorni feriali)
  hm <- df %>%
    mutate(g5 = factor(as.character(giorno_settimana_ita), levels = GIORNI_FER)) %>%
    filter(!is.na(g5)) %>%
    count(mese_nome_ita, g5) %>%
    complete(mese_nome_ita, g5, fill = list(n = 0))

  f1p2 <- ggplot(hm, aes(x = g5, y = mese_nome_ita, fill = n)) +
    geom_tile(color = "white", linewidth = 0.4) +
    scale_fill_gradient(low = "#f8f9fa", high = "#c0392b", name = "N.") +
    scale_y_discrete(limits = rev(MESI_BREVI)) +
    scale_x_discrete(expand = c(0, 0)) +
    labs(title = "Heatmap: Scioperi per Giorno × Mese",
         subtitle = "Concentrazione degli scioperi per giorno feriale e mese",
         x = NULL, y = NULL) +
    th + theme(panel.grid = element_blank(), legend.position = "right")

  # P3: Stabilità del pattern Ven e Lun per anno (tutti gli anni nei dati)
  stab <- df %>%
    group_by(anno) %>%
    summarise(
      pct_ven = mean(is_venerdi) * 100,
      pct_lun = mean(is_lunedi)  * 100,
      .groups = "drop"
    ) %>%
    pivot_longer(cols = c(pct_ven, pct_lun), names_to = "tipo", values_to = "pct") %>%
    mutate(tipo = ifelse(tipo == "pct_ven", "Venerdì", "Lunedì"))

  f1p3 <- ggplot(stab, aes(x = anno, y = pct, color = tipo, group = tipo)) +
    geom_line(linewidth = 1.2) +
    geom_point(size = 3) +
    geom_text(aes(label = sprintf("%.1f%%", pct)), vjust = -1.2, size = 2.8,
              show.legend = FALSE) +
    geom_hline(yintercept = 100 / 7, linetype = "dashed", color = "grey60", linewidth = 0.6) +
    annotate("text", x = min(stab$anno) + 0.05, y = 100 / 7 + 0.8,
             label = "Casuale (14.3%)", color = "grey50", size = 2.4, hjust = 0) +
    scale_color_manual(values = c("Venerdì" = "#e74c3c", "Lunedì" = "#e67e22"), name = NULL) +
    scale_x_continuous(breaks = unique(stab$anno)) +
    ylim(0, max(stab$pct, na.rm = TRUE) + 9) +
    labs(title = "Stabilità del Pattern Ven+Lun per Anno",
         subtitle = "% di scioperi caduti di venerdì e di lunedì in ciascun anno",
         x = "Anno", y = "% Scioperi") +
    th + theme(legend.position = "top")

  # P4: % Venerdì + Lunedì per settore (stacked)
  settore_vl <- df %>%
    group_by(settore) %>%
    summarise(
      n       = n(),
      pct_ven = mean(is_venerdi) * 100,
      pct_lun = mean(is_lunedi)  * 100,
      .groups = "drop"
    ) %>%
    filter(n >= 20) %>%
    pivot_longer(cols = c(pct_ven, pct_lun), names_to = "tipo", values_to = "pct") %>%
    mutate(tipo    = ifelse(tipo == "pct_ven", "Venerdì", "Lunedì"),
           settore = reorder(settore, pct, sum))

  f1p4 <- ggplot(settore_vl, aes(x = settore, y = pct, fill = tipo)) +
    geom_col(position = "stack", color = "white") +
    geom_hline(yintercept = 100 / 7 * 2, linetype = "dashed",
               color = "navy", linewidth = 0.6) +
    annotate("text", x = 0.55, y = 100 / 7 * 2 + 1.2,
             label = "Atteso Ven+Lun (28.6%)", color = "navy", size = 2.4, hjust = 0) +
    coord_flip() +
    scale_fill_manual(values = c("Venerdì" = "#e74c3c", "Lunedì" = "#e67e22"), name = NULL) +
    scale_y_continuous(limits = c(0, NA), labels = function(x) paste0(x, "%"),
                       expand = expansion(mult = c(0, .12))) +
    labs(title = "% Venerdì + Lunedì per Settore",
         subtitle = "Tratteggio = atteso casuale combinato (28.6%) — solo settori con n >= 20",
         x = NULL, y = "% Scioperi (Ven + Lun)") +
    th + theme(legend.position = "top")

  fig1 <- (f1p1 + f1p2) / (f1p3 + f1p4) +
    plot_annotation(
      title    = 'Figura 1 — L\'Effetto "Weekend Lungo": Venerdì e Lunedì negli Scioperi dei Trasporti Italiani',
      subtitle = fonte_sub,
      theme    = theme(
        plot.background = element_rect(fill = "#dde8f8", color = NA),
        plot.title    = element_text(size = 13, face = "bold"),
        plot.subtitle = element_text(size = 9, color = "grey40")
      )
    )
  ggsave(file.path(output_dir, "figura1_weekend_lungo.png"),
         fig1, width = 14, height = 10, dpi = 300)
  cat("✓ figura1_weekend_lungo.png\n")

  # ----------------------------------------------------------------
  # FIGURA 2 — Trend Temporali e Caratteristiche (2x3)
  # ----------------------------------------------------------------

  # P1: Evoluzione annuale
  ann <- df %>% count(anno)
  f2p1 <- ggplot(ann, aes(x = anno, y = n, fill = (anno == max(anno)))) +
    geom_col(color = "white") +
    geom_text(aes(label = n), vjust = -0.4, size = 3.5, fontface = "bold") +
    scale_fill_manual(values = c("FALSE" = "steelblue", "TRUE" = "orange"), guide = "none") +
    scale_x_continuous(breaks = unique(ann$anno)) +
    scale_y_continuous(expand = expansion(mult = c(0, .15))) +
    labs(title = "Evoluzione Annuale Scioperi",
         subtitle = "Arancione = anno più recente nei dati (potenzialmente parziale)",
         x = "Anno", y = "N. Scioperi") +
    th

  # P2: Settori prevalenti
  sett <- df %>%
    count(settore, sort = TRUE) %>%
    mutate(pct = n / sum(n) * 100, settore = reorder(settore, pct))
  f2p2 <- ggplot(sett, aes(x = settore, y = pct)) +
    geom_col(fill = "steelblue") +
    geom_text(aes(label = sprintf("%.1f%%", pct)), hjust = -0.1, size = 2.8) +
    coord_flip() +
    scale_y_continuous(limits = c(0, max(sett$pct) * 1.25)) +
    labs(title = "Settori Prevalenti", x = NULL, y = "% sul totale") +
    th

  # P3: Tipologia conflittualità per rilevanza — pie chart
  micro <- df %>%
    mutate(tipo = case_when(
      rilevanza %in% c("Nazionale", "Interregionale") ~ "Nazionale /\nInterregionale",
      rilevanza %in% c("Regionale", "Provinciale")    ~ "Regionale /\nProvinciale",
      TRUE                                              ~ "Locale /\nAziendale"
    )) %>%
    count(tipo) %>%
    mutate(pct = n / sum(n) * 100)

  f2p3 <- ggplot(micro, aes(x = "", y = pct, fill = tipo)) +
    geom_col(width = 1, color = "white") +
    coord_polar("y", start = 0) +
    geom_text(aes(label = sprintf("%.1f%%", pct)),
              position = position_stack(vjust = 0.5),
              size = 3.5, fontface = "bold", color = "white") +
    scale_fill_manual(values = c("steelblue", "orange", "#e74c3c"), name = NULL) +
    labs(title = "Tipologia Conflittualità",
         subtitle = "Distribuzione per livello di rilevanza") +
    th_pie + theme(legend.position = "right")

  # P4: Andamento mensile con trend
  mm <- df %>%
    mutate(data_mese = as.Date(format(data, "%Y-%m-01"))) %>%
    count(data_mese) %>%
    arrange(data_mese)
  f2p4 <- ggplot(mm, aes(x = data_mese, y = n)) +
    geom_line(color = "steelblue", linewidth = 0.8) +
    geom_smooth(method = "loess", se = FALSE, color = "#e74c3c",
                linetype = "dashed", linewidth = 0.6) +
    scale_x_date(date_labels = "%b %Y", date_breaks = "6 months") +
    labs(title = "Andamento Mensile Scioperi",
         subtitle = "Tratteggio rosso = trend (LOESS)",
         x = NULL, y = "N. Scioperi/mese") +
    th + theme(axis.text.x = element_text(angle = 40, hjust = 1))

  # P5: Sindacati protagonisti (conteggio testuale sul campo 'sindacati')
  sind <- data.frame(
    sindacato = c("USB","CGIL","UIL/CISL","Sindacati di base","Altri"),
    n = c(
      sum(grepl("\\bUSB\\b",  df$sindacati, ignore.case = TRUE)),
      sum(grepl("CGIL",       df$sindacati, ignore.case = TRUE)),
      sum(grepl("CISL|\\bUIL", df$sindacati, ignore.case = TRUE)),
      sum(grepl("COBAS|\\bCUB\\b|ORSA|AL-COBAS|ADL",
                df$sindacati, ignore.case = TRUE)),
      0L
    )
  )
  sind$n[5] <- max(0L, nrow(df) - sum(sind$n[1:4]))
  sind <- sind[sind$n > 0, ]
  sind$pct      <- sind$n / sum(sind$n) * 100
  sind$sindacato <- reorder(sind$sindacato, sind$pct)
  f2p5 <- ggplot(sind, aes(x = sindacato, y = pct, fill = sindacato)) +
    geom_col(color = "white") +
    geom_text(aes(label = sprintf("%.1f%%\n(n=%d)", pct, n)), hjust = -0.1, size = 2.8) +
    coord_flip() +
    scale_y_continuous(limits = c(0, max(sind$pct) * 1.35)) +
    scale_fill_brewer(palette = "Set2", guide = "none") +
    labs(title = "Sindacati Protagonisti",
         subtitle = "% scioperi per federazione (include co-proclamazioni)",
         x = NULL, y = "% Scioperi") +
    th

  # P6: Ultimo anno vs media mensile degli anni precedenti
  anno_max <- max(df$anno, na.rm = TRUE)
  d_ult <- df %>%
    filter(anno == anno_max) %>%
    count(mese) %>%
    mutate(mese_nome = factor(mese, levels = 1:12, labels = MESI_BREVI))
  media_m <- df %>%
    filter(anno < anno_max) %>%
    count(anno, mese) %>%
    group_by(mese) %>%
    summarise(media = mean(n), .groups = "drop") %>%
    filter(mese %in% d_ult$mese) %>%
    mutate(mese_nome = factor(mese, levels = 1:12, labels = MESI_BREVI))
  f2p6 <- ggplot() +
    geom_col(data = d_ult,   aes(x = mese_nome, y = n),
             fill = "steelblue", alpha = 0.85) +
    geom_point(data = media_m, aes(x = mese_nome, y = media),
               color = "#e74c3c", size = 4, shape = 18) +
    geom_text(data = d_ult,  aes(x = mese_nome, y = n, label = n),
              vjust = -0.5, size = 3) +
    scale_y_continuous(expand = expansion(mult = c(0, .2))) +
    labs(title = sprintf("Scioperi %d vs Media Storica", anno_max),
         subtitle = sprintf("Rombo rosso = media mensile %d–%d",
                            min(df$anno, na.rm = TRUE), anno_max - 1),
         x = NULL, y = "N. Scioperi") +
    th

  fig2 <- (f2p1 + f2p2 + f2p3) / (f2p4 + f2p5 + f2p6) +
    plot_annotation(
      title    = "Figura 2 — Trend Temporali e Caratteristiche degli Scioperi",
      subtitle = fonte_sub,
      theme    = theme(
        plot.background = element_rect(fill = "#dde8f8", color = NA),
        plot.title    = element_text(size = 13, face = "bold"),
        plot.subtitle = element_text(size = 9, color = "grey40")
      )
    )
  ggsave(file.path(output_dir, "figura2_trend.png"),
         fig2, width = 18, height = 12, dpi = 300)
  cat("✓ figura2_trend.png\n")
}

# =============================================================================
# FUNZIONE PRINCIPALE
# =============================================================================

main <- function() {
  
  cat("=============================================================================\n")
  cat("ANALISI SCIOPERI NEI TRASPORTI ITALIANI\n")
  cat("=============================================================================\n\n")
  
  # Priorità 1: CSV storico generato da download_dati_mit.sh (2022 → oggi)
  storico_path <- "dati_scioperi_mit/scioperi_storico.csv"
  if (file.exists(storico_path)) {
    cat(sprintf("Caricamento storico: %s\n", storico_path))
    df <- read.csv(storico_path, stringsAsFactors = FALSE)
  } else {
    df <- NULL
  }

  # Priorità 2: Feed RSS MIT (scioperi futuri ~2 mesi)
  if (is.null(df)) {
    cat("File storico non trovato. Esegui ./download_dati_mit.sh per dati storici.\n\n")
    df <- scarica_rss()
  }

  # Priorità 3: file CSV locale manuale
  if (is.null(df)) {
    cat("\n[ATTENZIONE] Impossibile scaricare dati automaticamente.\n")
    cat("Lo script può comunque essere eseguito con dati locali.\n\n")

    if (file.exists("scioperi_dati.csv")) {
      cat("Caricamento da file locale: scioperi_dati.csv\n")
      df <- read.csv("scioperi_dati.csv", stringsAsFactors = FALSE)
      df$data <- as.Date(df$data)
    } else {
      cat("\nPer procedere:\n")
      cat("1. Scarica manualmente i dati da https://scioperi.mit.gov.it\n")
      cat("2. Salva come 'scioperi_dati.csv' nella directory corrente\n")
      cat("3. Riavvia lo script\n\n")
      cat("Oppure usa i dati di esempio simulati per testare lo script...\n")

      df <- genera_dati_esempio()
      cat("\n[MODALITÀ TEST] Usando dati simulati\n\n")
    }
  }
  
  # Verifica che abbiamo i dati
  if (is.null(df) || nrow(df) == 0) {
    stop("Nessun dato disponibile per l'analisi")
  }
  
  cat(sprintf("\n✓ Dataset caricato: %d scioperi\n", nrow(df)))
  # parse_data(): a questo punto 'data' è ancora stringa DD/MM/YYYY e il
  # min/max testuale sarebbe alfabetico, non cronologico
  periodo <- range(parse_data(df$data), na.rm = TRUE)
  cat(sprintf("  Periodo: %s → %s\n",
              format(periodo[1], "%d/%m/%Y"), format(periodo[2], "%d/%m/%Y")))
  
  # Analisi sul dataset grezzo: comparti/bacini (settori non ancora
  # aggregati), revoche e precettazioni (servono anche i non effettuati)
  risultati_comparti <- analizza_comparti(df)
  risultati_durata <- analizza_durata(df)
  risultati_revoche <- analizza_revoche(df)
  risultati_precettazioni <- analizza_precettazioni(df)

  risultati_previsione <- analizza_previsione(df)

  # Adesioni aziendali (fonti esterne, se scaricate)
  risultati_adesioni <- list(
    analizza_adesioni("dati_adesioni/atm_adesioni.csv", "ATM Milano"),
    analizza_adesioni("dati_adesioni/atac_adesioni.csv", "ATAC Roma")
  )
  risultati_adesioni <- Filter(Negate(is.null), risultati_adesioni)

  # Prepara i dati
  cat("\nPreparazione dati...\n")
  df <- prepara_dati(df)
  
  # Salva dataset preparato
  write.csv(df, file.path(OUTPUT_DIR, "scioperi_preparati.csv"), row.names = FALSE)
  cat(sprintf("✓ Dataset preparato salvato in: %s/scioperi_preparati.csv\n", OUTPUT_DIR))
  
  # Analisi
  risultati_venerdi <- analizza_effetto_venerdi(df)
  risultati_temporali <- analizza_trend_temporali(df)
  risultati_trend_coll <- analizza_trend_collocazione(df)
  risultati_settori <- analizza_settori(df)
  
  # Visualizzazioni
  crea_grafici(df)
  crea_figure_ricerca(df)
  
  # Salva report statistico
  report_file <- file.path(OUTPUT_DIR, "report_statistico.txt")
  sink(report_file)
  cat("=============================================================================\n")
  cat("REPORT STATISTICO - ANALISI SCIOPERI DEI TRASPORTI ITALIANI\n")
  cat(sprintf("Data generazione: %s\n", Sys.time()))
  cat("=============================================================================\n\n")

  cat("--- FONTE DEI DATI ---\n")
  cat("Ente:      Ministero delle Infrastrutture e dei Trasporti (MIT)\n")
  cat("Dataset:   Archivio Scioperi dei Trasporti\n")
  cat("URL:       https://scioperi.mit.gov.it/mit2/public/scioperi/ricerca\n")
  cat("Note:      Archivio pubblico MIT, disponibile dal 01/01/2014.\n")
  cat("           Raccolta automatizzata via POST HTTP (finestre da 6 mesi).\n")
  fonte_file <- "dati_scioperi_mit/FONTE.txt"
  if (file.exists(fonte_file)) {
    meta <- readLines(fonte_file)
    data_dl <- grep("Data accesso", meta, value = TRUE)
    if (length(data_dl) > 0) cat(sprintf("           %s\n", trimws(data_dl[1])))
  }
  cat("\n")

  cat(sprintf("Dataset: %d scioperi\n", nrow(df)))
  cat(sprintf("Periodo: %s → %s\n\n", min(df$data), max(df$data)))
  cat("--- DISTRIBUZIONE GIORNALIERA ---\n")
  print(risultati_venerdi$distribuzione)
  cat("\n--- TEST CHI-QUADRATO ---\n")
  print(risultati_venerdi$chi_test)
  cat("\n--- TREND ANNUALE ---\n")
  print(risultati_temporali$per_anno)
  if (!is.null(risultati_trend_coll)) {
    cat("\n--- TREND DELLA COLLOCAZIONE (regressione logistica, anni completi) ---\n")
    for (nome in names(risultati_trend_coll$trend)) {
      cat(sprintf("%-10s: coeff/anno = %+.4f  p = %.4f\n", nome,
                  risultati_trend_coll$trend[[nome]]$coeff,
                  risultati_trend_coll$trend[[nome]]$p))
    }
    cat("\nPrimo vs ultimo quadriennio completo:\n")
    print(as.data.frame(risultati_trend_coll$quadrenni), row.names = FALSE)
  }
  if (!is.null(risultati_comparti)) {
    cat("\n--- COMPARTI E BACINI (settori originali, effettuati) ---\n")
    print(as.data.frame(risultati_comparti$per_comparto), row.names = FALSE)
    if (!is.null(risultati_comparti$per_bacino)) {
      cat("\nBacini TPL (province):\n")
      print(as.data.frame(risultati_comparti$per_bacino), row.names = FALSE)
    }
  }
  if (!is.null(risultati_durata)) {
    cat("\n--- DURATA DEGLI SCIOPERI (dalla colonna 'modalita') ---\n")
    print(as.data.frame(risultati_durata$per_tipo), row.names = FALSE)
    if (!is.null(risultati_durata$per_giorno_tpl)) {
      cat("\nDurata per giorno della settimana (TPL):\n")
      print(as.data.frame(risultati_durata$per_giorno_tpl), row.names = FALSE)
    }
  }
  if (!is.null(risultati_revoche)) {
    cat("\n--- REVOCHE ---\n")
    cat(sprintf("Quota proclamazioni revocate/sospese/differite: %.1f%%\n\n",
                risultati_revoche$quota_revocati))
    cat("Distribuzione settimanale per esito (%):\n")
    print(as.data.frame(risultati_revoche$distribuzione), row.names = FALSE)
    cat("\nQuota di revoca per giorno proclamato:\n")
    print(as.data.frame(risultati_revoche$per_giorno), row.names = FALSE)
    if (!is.null(risultati_revoche$chi_test)) {
      cat(sprintf("\nChi-quadrato effettuati vs revocati: X2=%.1f, p=%.3g\n",
                  risultati_revoche$chi_test$statistic,
                  risultati_revoche$chi_test$p.value))
    }
    if (!is.null(risultati_revoche$per_settore)) {
      cat("\nRevoche nei comparti principali:\n")
      print(as.data.frame(risultati_revoche$per_settore), row.names = FALSE)
    }
  }
  if (!is.null(risultati_precettazioni)) {
    cat("\n--- PRECETTAZIONI (ordinanze annotate dal MIT, stima per difetto) ---\n")
    print(as.data.frame(risultati_precettazioni$per_tipo), row.names = FALSE)
    cat("\nPer settore:\n")
    print(as.data.frame(risultati_precettazioni$per_settore), row.names = FALSE)
    cat("\nPer anno:\n")
    print(as.data.frame(risultati_precettazioni$per_anno), row.names = FALSE)
    cat(sprintf("\nScioperi precettati non effettuati: %.1f%%\n",
                risultati_precettazioni$esiti$pct_non_effettuati))
  }
  if (!is.null(risultati_previsione)) {
    cat("\n--- PREVISIONE FALSIFICABILE ---\n")
    cat(sprintf(paste0("Su %d proclamazioni TPL future: P(ven+lun > mar-gio)\n",
                       "  collocazione casuale: %.1f%% | frequenze storiche: %.1f%%\n"),
                risultati_previsione$n,
                risultati_previsione$p_win_caso * 100,
                risultati_previsione$p_win_storico * 100))
  }
  for (ra in risultati_adesioni) {
    cat(sprintf("\n--- ADESIONI %s (dichiarate dall'azienda) ---\n",
                toupper(ra$azienda)))
    print(as.data.frame(ra$per_giorno), row.names = FALSE)
    if (!is.null(ra$test_venerdi)) {
      cat(sprintf("\nWilcoxon adesione venerdì vs altri giorni: W=%.0f, p=%.3f\n",
                  ra$test_venerdi$statistic, ra$test_venerdi$p.value))
    }
  }
  sink()
  
  cat(sprintf("\n✓ Report statistico salvato in: %s\n", report_file))
  
  cat("\n=============================================================================\n")
  cat("ANALISI COMPLETATA\n")
  cat("=============================================================================\n")
  cat(sprintf("\nFile generati in: %s/\n", OUTPUT_DIR))
  cat("- scioperi_preparati.csv (dataset elaborato)\n")
  cat("- report_statistico.txt (statistiche)\n")
  cat("- *.png (grafici)\n\n")
  
  return(invisible(df))
}

# =============================================================================
# ESECUZIONE
# =============================================================================

if (!interactive() && sys.nframe() == 0) {
  # Esegui solo se lanciato direttamente come script (non se source-ato)
  main()
} else if (!interactive()) {
  # File caricato via source() da un altro script: non eseguire main()
} else {
  cat("\n[MODALITÀ INTERATTIVA]\n")
  cat("Per eseguire l'analisi, usa: df <- main()\n")
  cat("Per singole funzioni:\n")
  cat("  - scarica_rss()\n")
  cat("  - analizza_effetto_venerdi(df)\n")
  cat("  - crea_grafici(df)\n\n")
}
