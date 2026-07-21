# Il weekend lungo dello sciopero

### Dodici anni di dati del Ministero dei Trasporti mostrano che negli scioperi del trasporto pubblico la data non la sceglie la vertenza: la sceglie il calendario. E lo strumento, usato così, si consuma.

> **BOZZA**: versione di lavoro. Tutti i numeri sono calcolati
> dall'archivio pubblico MIT (scioperi.mit.gov.it, 04/01/2014 → 21/07/2026,
> 8.201 proclamazioni, 5.391 scioperi effettuati) con la pipeline
> riproducibile di questo repository. Nessun dato esterno o stimato.

## Un giorno su tre è venerdì

Se gli scioperi fossero distribuiti a caso nella settimana, ogni giorno ne raccoglierebbe il 14,3%. Nei trasporti italiani il venerdì ne raccoglie il **34,4%**: uno sciopero su tre. Il lunedì è secondo con il 18,9%. Insieme, i due giorni che allungano il fine settimana assorbono **più della metà degli scioperi** di un settore che lavora sette giorni su sette.

Non è una fluttuazione: il test chi-quadrato sulla distribuzione settimanale respinge l'ipotesi di casualità con p < 2,2×10⁻¹⁶, e il venerdì è il giorno più scioperato **in ciascuno dei tredici anni osservati**, dal 26,5% del 2024 al 46,8% del 2022. Chi volesse liquidare il fenomeno come "un'annata particolare" non trova nemmeno un'annata a cui appigliarsi.

*([figura 1](../output_scioperi/figura1_weekend_lungo.png): distribuzione settimanale, heatmap, stabilità per anno)*

## Non è colpa dei ponti, ed è peggio

La spiegazione più citata ("scioperano per farsi il ponte") è sbagliata, e la verità è più interessante. Solo il **4,3%** dei venerdì di sciopero cade vicino a una festività: la legge 146/1990 e le regole della Commissione di Garanzia impongono periodi di franchigia attorno a festività, elezioni ed esodo estivo (agosto è infatti quasi vuoto: l'1,3% degli scioperi, 68 su 5.391, contro l'8–11% di ogni altro mese). I ponti festivi, insomma, sono chiusi per legge.

Quello che resta sempre disponibile è il weekend ordinario. Il venerdì non è la scorciatoia per il ponte di primavera: è il ponte *che si può fare ogni settimana*.

## Il lunedì che avanza

Il volume totale non cresce: in media circa 430 scioperi effettuati l'anno, con il minimo nel 2020 (284, l'anno del Covid) e gli ultimi anni sotto i primi (2025: 358 contro i 459–508 del quadriennio 2014–2017). Quello che cambia è *dove* si collocano. Il venerdì è fermo (era già al 38,2% nel 2014, non ha margine di crescita), ma il lunedì sale: la regressione logistica sull'anno dà un trend positivo netto (p = 0,0006), e il blocco venerdì–lunedì (sabato e domenica inclusi) passa dal 62% del quadriennio 2014–2017 al 71% del 2022–2025. A parità di scioperi, la loro collocazione converge sempre più attorno al fine settimana. Saturato il venerdì, si colonizza il lunedì.

## La controprova: bus e metro risparmiano sabato e domenica, i treni li colpiscono

C'è un'obiezione seria alla tesi del weekend lungo: forse si sciopera di venerdì non perché è comodo, ma perché è il giorno in cui lo sciopero fa più male alla controparte. I dati permettono di verificarlo, perché due comparti dello stesso settore hanno un rapporto opposto con il fine settimana.

| | Trasporto pubblico locale | Ferroviario |
|---|---|---|
| Venerdì | 36,6% | 25,5% |
| Lunedì | 25,1% | 13,6% |
| **Venerdì+Lunedì** | **61,7%** | 39,1% |
| Sabato+Domenica | **8,3%** | **27,7%** |

Nel TPL, dove di sabato e domenica il servizio è ridotto e il turno festivo è il meno ambito, quei due giorni sono quasi intoccati, e sei scioperi su dieci cadono venerdì o lunedì. Nel ferroviario, dove sabato e domenica sono il picco dei viaggiatori, è proprio lì che si sciopera, più che in qualunque altro comparto. Stessa legge, spesso le stesse sigle: la data segue la convenienza di chi sciopera, non la massimizzazione della vertenza.

E la conferma arriva dalla *durata*. Il 43% degli scioperi dura al massimo 4 ore, ma le ore non sono distribuite a caso: nel TPL **lo sciopero di venerdì o lunedì è di giornata intera nel 41–42% dei casi, quello di giovedì solo nel 29%**. Dove il giorno allunga il weekend si sciopera tutto il giorno; a metà settimana, quando il giorno non regala nulla, si preferisce l'astensione di poche ore. Anche l'intensità dello sciopero, non solo la sua data, segue il calendario del fine settimana.

E il pattern del TPL è ovunque lo stesso: negli undici bacini provinciali con almeno cinquanta scioperi, la quota venerdì-o-lunedì va dal 56% di Firenze all'83% di Catania (Roma 61,0%, Napoli 65,9%, Bari 66,3%, Milano 62,1%, Torino 59,3%), con la sola eccezione di Genova (42,6%, comunque sopra l'atteso casuale del 28,6%). Città diverse, aziende diverse, vertenze per forza di cose diverse: identica collocazione. Se la data fosse dettata dal merito della vertenza, ci aspetteremmo variabilità. L'uniformità dice che la scelta del giorno risponde a una logica che col merito non c'entra.

*([figura 2](../output_scioperi/figura2_trend.png): trend e caratteristiche)*

## Lo sciopero proclamato per non farlo

C'è un secondo indicatore, meno visibile del venerdì ma forse più eloquente: **tra il 30% e il 38% delle proclamazioni viene revocato** prima della data (TPL 30,2%, ferroviario 38,1%), una quota stabile da dodici anni. Quasi quattro proclamazioni ferroviarie su dieci non diventano mai sciopero: si proclama per trattare, non per fermarsi. Lo sciopero funziona qui come minaccia a costo zero, per chi lo proclama. Il costo lo paga l'utente, che riorganizza la propria settimana attorno a scioperi che poi non avvengono.

Anche gli scioperi revocati cadono negli stessi giorni di quelli effettuati: nel TPL, sei su dieci in venerdì o lunedì. E c'è un dettaglio rivelatore: il venerdì è il giorno che, una volta proclamato, viene ritirato meno di tutti (31,7% di revoche), il sabato quello ritirato di più (40,3%). Quando si tratta, si rinuncia volentieri allo sciopero di sabato o domenica (quello che il fine settimana lo *costa*) e molto meno a quello del venerdì, che lo *allunga*.

## Lo Stato interviene (quasi) mai

La precettazione, cioè l'ordinanza ministeriale o prefettizia che riduce o differisce lo sciopero, riguarda **146 proclamazioni su 8.201: l'1,8%**, due terzi delle quali nel solo trasporto aereo. Quando arriva, funziona: il 52% degli scioperi precettati non si tiene. Ma nel TPL e nel ferroviario, dove il weekend lungo è sistematico, l'ordinanza è un evento raro. Il presidio pubblico esiste, ed è usato col contagocce: quasi mai dove il pattern è più evidente. (Dato da leggere per difetto: contiamo le ordinanze annotate dal MIT in tabella.)

## Chi resta a piedi

Vale la pena ricordare chi paga il conto del weekend lungo: in gran parte altri lavoratori. Il venerdì di sciopero non ferma chi può lavorare da casa o spostare la riunione; ferma chi timbra: il pendolare del turno, la commessa, l'infermiere. La categoria che si allunga il weekend lo fa accorciando quello di categorie con meno tutele e meno voce.

Ed è un conto che non si ferma alle persone. Gli economisti usano proprio gli scioperi del trasporto pubblico come esperimenti naturali per misurare cosa succede a una città rimasta senza mezzi. In Germania, nei giorni di sciopero le ore-auto crescono dell'11–13%, gli incidenti stradali del 14% (con un +20% di feriti), il particolato del 14% e i ricoveri per malattie respiratorie dei bambini piccoli dell'11% ([Bauernschuster, Hener e Rainer, *American Economic Journal: Economic Policy*, 2017](https://www.aeaweb.org/articles?id=10.1257/pol.20150414)). A Los Angeles, lo sciopero dei trasporti del 2003 aumentò i ritardi autostradali del 47% ([Anderson, *American Economic Review*, 2014](https://www.aeaweb.org/articles?id=10.1257/aer.104.9.2763)). A Rotterdam gli scioperi congestionano soprattutto la viabilità urbana nelle ore di punta ([Adler e van Ommeren, *Journal of Urban Economics*, 2016](https://www.sciencedirect.com/science/article/abs/pii/S0094119016000024)). Ogni venerdì di sciopero è, misurabilmente, un giorno di città più lenta, più sporca e più pericolosa: un costo che non entra in nessuna trattativa.

Il confronto con i vicini rende l'anomalia visibile. Nella [mappa degli scioperi dell'European Trade Union Institute](https://www.etui.org/strikes-map), la Svizzera (pace del lavoro, arbitrato prima del conflitto) perde **meno di 10 giornate di lavoro l'anno ogni 1.000 dipendenti**. Un pendolare di Zurigo può non vedere uno sciopero dei treni per anni; in Italia il solo comparto ferroviario conta in media **35 giornate l'anno con almeno uno sciopero**, il trasporto pubblico locale **78**. E l'Italia, in quella mappa europea, semplicemente **non c'è**: non per merito, ma perché non fornisce dati recenti.

## Quello che non si può verificare

Il vuoto statistico non è un dettaglio. **L'ISTAT ha interrotto nel 2010 la rilevazione sui conflitti di lavoro**: l'ultima statistica ufficiale italiana su ore non lavorate per sciopero risale al 2009 ([Osservatorio CPI, Università Cattolica](https://osservatoriocpi.unicatt.it/ocpi-pubblicazioni-quanti-sono-gli-scioperi-in-italia)). E **nessuna fonte pubblica espone le motivazioni dei singoli scioperi**: non il portale MIT, non il calendario della Commissione di Garanzia (date, sigle, modalità, ambito: tutto tranne il perché). Le causali esistono solo in forma aggregata nelle Relazioni annuali della Commissione al Parlamento. Un paese in cui un terzo degli scioperi dei trasporti cade di venerdì registra *quando* si sciopera, ha smesso di misurare *quanto* costa e non ha mai pubblicato *perché*: per il cittadino, verificare se le rivendicazioni giustifichino il calendario è semplicemente impossibile.

## Perché riguarda anche chi sciopera

Questi dati non dicono che le vertenze del trasporto pubblico siano pretestuose: su salari, appalti e condizioni di lavoro i problemi sono reali. Dicono una cosa diversa: che la collocazione degli scioperi è sistematicamente ottimizzata su una convenienza privata (il weekend lungo di chi sciopera, la minaccia revocabile) e non sul merito. È la traiettoria di uno strumento che si consuma: uno sciopero a settimana, prevedibilmente di venerdì, prevedibilmente revocabile, smette di essere un segnale e diventa rumore. L'utente non si chiede più "perché scioperano?" ma "come mi organizzo venerdì?". E quando lo strumento sarà servito a tutti tranne che a segnalare un conflitto vero, a rimetterci saranno i lavoratori che di quel conflitto avranno davvero bisogno.

## Una previsione, per chi vuole verificare

Le statistiche sul passato si possono sempre sospettare. Le previsioni no: o si avverano o no. Chiudiamo quindi con un piccolo esperimento, con le regole fissate ora.

**La regola.** Consideriamo i primi 20 scioperi del trasporto pubblico locale che verranno *proclamati* dopo il 22 luglio 2026, e per ciascuno guardiamo il giorno della settimana per cui è convocato, qualunque cosa accada poi, effettuato o revocato (la collocazione si sceglie al momento della proclamazione).

**La previsione.** Gli scioperi collocati di venerdì o lunedì saranno più numerosi di quelli collocati tra martedì e giovedì.

Non è una previsione coraggiosa quanto sembra, ed è questo il punto: se la collocazione fosse casuale, avrebbe il **18,4%** di probabilità di avverarsi (due giorni contro tre); con le frequenze osservate negli ultimi dodici anni ne ha il **92,1%**. Nel repository c'è lo script che aggiorna il conteggio dai dati MIT, e [un piccolo calcolatore](https://datiallamano.github.io/scioperi-weekend-lungo/previsione/calcolatore.html) permette di rifare i conti (o inventare regole diverse) da soli. Se la previsione fallisce, lo si leggerà lì prima che altrove.

---

## Le obiezioni, una per una

**"Chi sciopera perde lo stipendio di quel giorno: altro che weekend lungo."**
Vero per gli scioperi effettuati, ed è giusto ricordarlo. Ma tre numeri ridimensionano l'obiezione. Primo: **il 43% degli scioperi dura al massimo 4 ore**; la trattenuta è una frazione della giornata, non lo stipendio intero. Secondo: nel TPL lo sciopero si allunga proprio a ridosso del weekend. **Di venerdì e lunedì è di giornata intera nel 41–42% dei casi, il giovedì solo nel 29%**: dove il giorno regala il weekend si sciopera tutto il giorno, a metà settimana poche ore. Terzo: **un terzo delle proclamazioni viene revocato**, e una minaccia ritirata non costa nulla. La trattenuta, comunque, è identica il martedì e il venerdì: spiega il costo dello sciopero, non il suo calendario.

**"Si sciopera di venerdì perché massimizza la pressione."**
Se il criterio fosse davvero "fare più danno possibile", nei dati vedremmo tre cose. Non ne vediamo nessuna.

Primo: ogni comparto colpirebbe il proprio giorno di punta. Per i treni i giorni di massimo danno sono il sabato e la domenica, e infatti è lì che i treni scioperano più di ogni altro comparto (28%). Ma bus e metro, che pure hanno passeggeri in quei due giorni, non li toccano quasi mai (8%). La differenza non sta nei passeggeri: sta nel fatto che a chi guida un bus lo sciopero del venerdì regala il weekend lungo, quello del sabato no.

Secondo: il "giorno che fa più danno" cambierebbe da città a città e da vertenza a vertenza (a Milano un giorno, a Catania un altro). Invece è sempre venerdì, ovunque, da tredici anni.

Terzo: in una trattativa si scambia l'arma migliore in cambio delle concessioni migliori. Se il venerdì fosse l'arma più efficace, sarebbe il primo sciopero a essere revocato per ottenere qualcosa. Succede l'esatto contrario: il venerdì è il giorno che si revoca meno di tutti (31,7%), il sabato quello che si revoca di più (40,3%).

**"Ma le rivendicazioni sono reali: salari, appalti, sicurezza."**
Probabilmente sì, e questo articolo non le discute né le sminuisce. Il punto è un altro: una vertenza vera spiega *se* si sciopera, non perché la data cada di venerdì a Roma come a Bolzano, nel 2014 come nel 2025, con qualunque sigla e contro qualunque controparte. Il merito non ha un giorno della settimana preferito; questi scioperi sì.

**"Lo sciopero è un diritto costituzionale."**
E qui nessuno lo mette in discussione. In discussione è un modo di esercitarlo che lo consuma: uno sciopero prevedibile, ottimizzato sul beneficio di chi lo fa e revocabile senza costo smette di segnalare un conflitto e diventa rumore di fondo. Il primo interesse a proteggere lo strumento dovrebbe averlo chi ne avrà davvero bisogno.

**"E l'adesione? Magari gli scioperi del venerdì sono i meno partecipati."**
A livello nazionale il dato non esiste: nessuna fonte pubblica sistematica riporta i tassi di adesione. Ma dove le aziende li pubblicano, l'obiezione si può testare, e non regge. [ATM Milano espone data, sigla e adesione di ogni sciopero dal 2016](https://www.atm.it/it/IlGruppo/personale/Pagine/Adesionescioperi.aspx): su 92 scioperi, l'adesione di quelli di venerdì (mediana 15,3%) non è inferiore agli altri giorni (13,9%; Wilcoxon, p=0,17). [ATAC Roma comunica le adesioni dal 2014](https://romamobilita.it/comunicato/sciopero-generale-adesione-personale-atac-al-273/): su 50 scioperi, venerdì al 21,8% contro 23,3% degli altri giorni (p=0,90), statisticamente indistinguibili. Nelle due maggiori città, peraltro, il venerdì assorbe rispettivamente il 58% e il 46% degli scioperi. Chi partecipa lo fa di venerdì quanto negli altri giorni; l'obiezione, dove è misurabile, cita un fenomeno che non esiste. Nel resto d'Italia, e in tutto il gruppo FS che non pubblica nulla, resta non verificabile.

**"State scegliendo i dati che vi fanno comodo."**
I dati sono l'archivio pubblico del MIT (tutte le 8.201 proclamazioni dal 2014, non un campione) e ogni numero di questo articolo si rigenera con un comando dalla pipeline pubblicata insieme ai dati. Chiunque può rifare gli stessi conti con gli stessi strumenti e controllare se tornano.

---

## Nota metodologica

**Fonte.** Archivio pubblico del Ministero delle Infrastrutture e dei Trasporti (scioperi.mit.gov.it), 8.201 proclamazioni dal 04/01/2014 al 21/07/2026, raccolte via POST HTTP in finestre semestrali. Salvo dove indicato, le analisi usano i 5.391 scioperi con stato "Effettuato" (esclusi revocati, sospesi, differiti); i test di trend usano solo gli anni completi 2014–2025, le quote per comparto, bacino ed esito l'intero periodo. Ogni riga del dataset riporta fonte e data di download; ogni numero citato è riproducibile eseguendo la pipeline del repository (`Rscript analisi_scioperi.R`, report statistico incluso).

**Adesioni.** Le percentuali di adesione sono quelle dichiarate dalle aziende: ATM Milano (tabella pubblica, 92 scioperi, 2016–2026) e ATAC Roma (comunicati su romamobilita.it, 50 scioperi, 2014–2026), raccolte con audit trail e analizzate nella stessa pipeline. I sindacati talvolta contestano le cifre aziendali, ma il confronto venerdì/altri giorni usa la stessa fonte per tutti i giorni, quindi un eventuale bias uniforme non altera il confronto; la replica indipendente su due città rafforza il risultato.

**Fonti esterne** (citate, non ricalcolate): [ETUI Strike Map](https://www.etui.org/strikes-map) per le giornate non lavorate ogni 1.000 dipendenti; [Osservatorio CPI, Università Cattolica](https://osservatoriocpi.unicatt.it/ocpi-pubblicazioni-quanti-sono-gli-scioperi-in-italia) sull'interruzione della rilevazione ISTAT dal 2010; per gli effetti dei giorni di sciopero su traffico, incidenti, inquinamento e salute: Bauernschuster, Hener e Rainer (AEJ: Economic Policy 9(1), 2017), Anderson (AER 104(9), 2014), Adler e van Ommeren (Journal of Urban Economics 92, 2016).

**Cosa i dati non dimostrano.** (1) Le motivazioni non sono pubbliche per singolo sciopero: l'assenza di legame tra data e merito è inferita dall'uniformità del comportamento, non osservata direttamente. (2) Il calendario dei singoli bacini non è saturo (Roma ha ~12 giorni di sciopero TPL l'anno contro un tetto teorico di ~36 imposto dalla rarefazione): la stabilità del totale annuo non va letta come "massimo consentito". (3) I tassi di adesione non esistono a livello nazionale: le serie di ATM e ATAC usate qui sono dichiarazioni aziendali e vanno lette come tali. (4) Il conteggio delle precettazioni è una stima per difetto.

**Test statistici.** Uniformità settimanale: chi-quadrato, χ² = 2136, df = 6, p < 2,2×10⁻¹⁶. Trend lunedì e blocco venerdì–lunedì: regressione logistica sull'anno, 2014–2025 (lunedì p = 0,0006; blocco ven+sab+dom+lun p < 0,0001).

**Redazione.** Il testo è stato scritto con l'assistenza di strumenti di intelligenza artificiale; ogni fonte, ogni dato e ogni calcolo citati sono stati verificati direttamente prima della pubblicazione.
