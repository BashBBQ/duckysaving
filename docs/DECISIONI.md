# Decisioni tecniche

[English version](en/DECISIONS.md)

Ogni voce riporta la scelta, il motivo e le alternative scartate.

## 1. Flutter per tutte le piattaforme

**Scelta:** un'unica base di codice in Flutter (linguaggio Dart) per Windows, Linux e Android.

**Motivi:**

- Flutter compila app native per le tre piattaforme dallo stesso progetto e disegna da sé l'interfaccia, che quindi è identica ovunque.
- Un'app di budget è fatta di tabelle, form e grafici, che Flutter gestisce bene; non servono funzioni native particolari.
- Esistono librerie Dart pronte per SQLite, per le API di Google e per leggere file `.xlsx`.

**Alternative scartate:**

- **Tauri o Electron:** validi su desktop, deboli o assenti su Android.
- **Web app / PWA:** funziona ovunque, ma offline, file locali e integrazione col telefono restano limitati.
- **Kotlin Multiplatform:** valido, ma meno rodato su Linux e Windows e con più lavoro di contorno.

**Svantaggi accettati:** bisogna imparare Dart; su Linux il login Google passa dal browser; ogni versione desktop va compilata sul proprio sistema operativo.

## 2. Dati locali in SQLite ("local-first")

**Scelta:** ogni dispositivo tiene una copia completa dei dati in un database SQLite, gestito con la libreria Drift.

**Motivi:** il budget deve funzionare senza rete e rispondere all'istante; lo stesso database gira su tutte e tre le piattaforme.

## 3. Sincronizzazione tramite cartella di Dropbox

**Scelta:** i dispositivi si allineano attraverso una cartella nello spazio cloud dell'utente, senza server da gestire. È possibile anche l'uso su un solo dispositivo, senza sincronizzazione. Il proprietario usa soprattutto **Dropbox** (17 novembre 2026).

**Dettagli (17 novembre 2026):**

- **Su Windows e Linux** si usa una cartella sincronizzata dal client di Dropbox (che esiste per entrambi): niente account dentro l'app. **Su Android** il client non sincronizza cartelle normali, quindi l'app si collegherà direttamente a Dropbox con le sue API (OAuth con PKCE, senza segreti nell'app), in una cartella riservata all'app. Prima la cartella su desktop, poi Android. **Dropbox su Android fatto il 26 novembre 2026** (voce 37); resta rimandata la sincronizzazione Wi‑Fi locale.
- **Nella cartella finisce un registro di modifiche per dispositivo, non il database intero.** Con un unico file, se due dispositivi modificano il budget offline, uno sovrascrive l'altro; con i registri ogni dispositivo unisce le modifiche degli altri. Ogni file è scritto da un solo dispositivo, così Dropbox non crea copie in conflitto. Il registro si scrive in coda (25 novembre 2026); si riscrive tutto solo se il file manca o non ha la dimensione lasciata l'ultima volta.
- **Sincronizzazione per budget.** Ogni budget condiviso ha la sua sottocartella, con un id di sincronizzazione proprio (`<cartella>/<id>/`): `budget.json` (nome), `<dispositivo>.jsonl` (registro, una modifica per riga) e `<dispositivo>.json` (nome del computer, ultima scrittura). L'id del dispositivo è diverso per ogni budget su ogni computer.
- **Registro con i trigger di SQLite** (tabella `sinc_registro`, fuori dallo schema di Drift): a ogni inserimento si annota la riga intera, a ogni modifica ogni campo cambiato, a ogni eliminazione la chiave; con l'ora in millisecondi e l'id del dispositivo. Così nessun metodo del database deve ricordarsene. I trigger si ricreano a ogni avvio, così seguono le colonne aggiunte dalle migrazioni. Restano attivi anche a sincronizzazione spenta: riattivandola, le modifiche fatte nel frattempo partono.
- **Unione campo per campo, vince la modifica più recente** (a parità d'ora decide l'id del dispositivo). Modifiche a campi diversi della stessa riga si sommano. L'ora di una modifica è quella del computer, ma sempre dopo tutte quelle già nel registro (orologio logico, 25 novembre 2026): una modifica fatta dopo averne vista un'altra vince anche se l'orologio di chi la fa è indietro.
- **Le eliminazioni vincono:** una riga eliminata non ricompare per modifiche arrivate dopo da un altro dispositivo. Eccezione: le assegnazioni, la cui chiave (categoria e mese) si riusa, seguono l'ordine di tempo (togliere e poi rimettere un'assegnazione la rimette). **Righe rimesse (11 dicembre 2026):** una riga reinserita da un dispositivo che ne conosceva l'eliminazione («Annulla», ripristino di una copia) è segnata `*rinata` nel registro e torna anche sugli altri; tra eliminazione e rinascita vince la più recente. Le modifiche fatte senza sapere dell'eliminazione non la fanno ricomparire.
- **Audit dell'11-12 dicembre 2026 (`AUDIT.md`):** dopo le modifiche arrivate da un altro dispositivo, e dopo le scadenze create da `generaRicorrentiFuoriAnnulla`, il registro di «Annulla» si svuota (ricorda le righe per `rowid`, che le righe nuove possono riusare). `CartellaCifrata` ricorda il testo già decifrato di ogni file e lo riusa se il file è identico; una lettura incompleta non si ricorda. Una riga illeggibile in mezzo a un registro si salta (con un messaggio nel terminale); si aspetta il giro dopo solo se è l'ultima, perché può essere scritta a metà. Date e fuso orario: `PIANO_DATE.md`.
- **Primo collegamento:** attivando la sincronizzazione su un budget con dati, tutte le righe entrano nel registro; un computer nuovo ricostruisce il budget leggendo i registri ("I miei budget → Apri un budget condiviso"). **Riassunto (25 novembre 2026):** ogni 2000 modifiche nuove nel registro, un dispositivo scrive anche `<dispositivo>.riassunto`: per ogni riga solo l'ultima modifica di ogni campo, l'ultima riga intera e l'eliminazione (di una riga eliminata resta solo quella), più il numero fino a cui ha letto il registro di ogni dispositivo. Un dispositivo appena collegato applica il riassunto più completo e dai registri legge solo il seguito; se il riassunto è illeggibile usa i registri. I registri `.jsonl` restano completi.
- **Ricorrenti senza doppioni:** le transazioni e le scadenze preparate dalle ricorrenti hanno id ricavati da ricorrenza e numero della scadenza (UUID versione 5), così due dispositivi che le preparano entrambi producono la stessa riga. **Serie ripartita e conferme (11 dicembre 2026):** cambiando data o frequenza il numero riparte da zero; se l'id è di una riga di un altro giorno, o di una eliminata, vi entra anche la data (una riga dello stesso giorno non si ricrea). Anche la transazione che conferma una scadenza ha l'id ricavato da scadenza e data, casuale solo se già usato.
- **Banche senza doppioni (11 dicembre 2026):** anche transazioni, «Da abbinare» e storico nati da un movimento hanno id ricavati da conto e id della banca. Perché il secondo scarico non cancelli ciò che si è già cambiato, la creazione di una riga dà solo i valori di partenza: una modifica a un campo la batte qualunque sia l'ora (non per le assegnazioni).
- **Quando:** all'apertura del budget (prima di preparare le ricorrenti), ogni 30 secondi, 3 secondi dopo una modifica e al ritorno in primo piano.
- **Righe orfane (25 novembre 2026):** le modifiche degli altri si applicano con le chiavi esterne spente. Dopo ogni unione, una riga che punta a una riga eliminata (non a una che deve ancora arrivare) si sistema: un riferimento facoltativo si toglie (una categoria diventa "Da assegnare"), assegnazioni e scadenze da confermare si eliminano. Caso tipico: la scadenza preparata offline per una ricorrente eliminata su un altro dispositivo. Ogni dispositivo lo fa da sé, senza scriverlo nel registro.
- **Registri di altre versioni (25 novembre 2026):** si applicano solo tabelle e colonne che l'app conosce; colonne aggiunte da una versione più nuova si ignorano, così la sincronizzazione non si ferma (quei valori non arrivano finché l'app non si aggiorna e non si riapre il budget condiviso). Una modifica a un campo arrivata prima della sua riga si riapplica quando la riga arriva.
- **Transazioni modificate su due dispositivi (25 novembre 2026):** la modifica cambia la riga sul posto, tenendo il suo id (voce 22), quindi le due modifiche si uniscono campo per campo come per le altre tabelle.
- **Cifratura con password:** fatta il 26 novembre 2026 (voce 38): i file di un budget protetto sono cifrati riga per riga.

## 4. Importazione da fogli Google e file Excel

**Scelta (confermata il 16 novembre 2026):** l'obiettivo è la lettura e anche la scrittura sul foglio Google. Si parte dalla sola lettura: nella prima versione l'app importa, da un foglio Google o da un file `.xlsx`, con abbinamento delle colonne scelto dall'utente e riconoscimento delle righe già presenti.

**Motivo:** la sola lettura copre il caso d'uso principale con molto meno rischio; la scrittura sul foglio verrà aggiunta in un secondo momento senza cambiare l'architettura, che va quindi progettata già pensando alla scrittura.

**Fatto il 17 novembre 2026:** dettagli nella voce 23.

## 5. Distribuzione

**Scelta:** per l'uso personale, installazione diretta senza store.

| Sistema | Pacchetto |
|---|---|
| Android | file `.apk` |
| Windows | cartella con `.exe`, oppure installer |
| Linux | AppImage, oppure `.deb` |

**Conseguenze:** Windows mostra un avviso al primo avvio perché l'app non è firmata; gli aggiornamenti sono manuali. La pubblicazione sugli store resta possibile in seguito senza cambiare il codice.

## 6. Nome

**Scelta:** repository e pacchetto Dart si chiamano `duckysaving`, tutto attaccato e in minuscolo, così coincidono senza trattini da convertire. Anche il nome mostrato nell'app è "DuckySaving" (confermato il 16 novembre 2026): il segnaposto "Busta" dei mockup va sostituito.

## 7. Sistema Linux di sviluppo

**Scelta:** il computer Linux di sviluppo usa Arch Linux. Flutter si installa dal repository git ufficiale (ramo stabile, in `~/development/flutter`) e non dall'AUR, il cui pacchetto non si è installato; i pacchetti di sistema vengono da pacman e il JDK è il 21. Procedura in `SETUP.md`.

## 8. Struttura del codice e nomi

**Scelta (16 novembre 2026):**

- `lib/core/`: logica pura in Dart, senza Flutter né database (importi, mesi, calcolo del budget). Si prova con test veloci.
- `lib/dati/`: database Drift, che legge e scrive le righe e passa i dati alla logica di `core`.
- I nomi del dominio sono in italiano (`Conto`, `Categoria`, `Transazione`, `daAssegnare`), come la documentazione; restano in inglese solo le parole imposte da Flutter e Drift.
- Il codice generato da Drift (`*.g.dart`) è nel repository, così il progetto compila subito dopo il clone. Dopo una modifica alle tabelle va rigenerato con `dart run build_runner build`.

## 9. Database

**Scelta (16 novembre 2026):**

- **Id testuali UUID** al posto dei numeri progressivi: in vista della sincronizzazione, due dispositivi possono creare righe senza scontrarsi sugli id.
- **Importi** in colonne intere, in centesimi; le uscite sono negative.
- **Mesi** salvati come numero `aaaamm` (es. 202611); **date** come testo ISO 8601.
- **Trasferimenti** tra conti: due transazioni, una per conto, con lo stesso `trasferimentoId`. Così ogni conto ha il suo registro completo e la sua riconciliazione.
- **Obiettivi** salvati come colonne della categoria (importo e scadenza facoltativa).
- **Versioni dello schema:** 1 iniziale; 2 aggiunge `saldo_iniziale` alle transazioni (voce 16); 3 aggiunge `spesa_fissa` alle categorie (voce 18); 4 aggiunge la tabella `ricorrenze` e `ricorrenza_id` alle transazioni; 5 aggiunge la tabella `scadenze_in_attesa` (voce 19); 6 aggiunge `fuori_budget` ai conti (voce 20); 7 aggiunge `automatica` alle ricorrenze (voce 19); 8 aggiunge `mese_successivo` a transazioni e ricorrenze (voce 25); 9 aggiunge `chiuso_il` ai conti; da 10 a 16 banche, storico, ricorrenti in pausa e indici; 17 aggiunge `parti_transazione` (voce 60); 20 giorni di calendario (voce 76); 21 aggiunge `saldi` ai collegamenti banca (voce 63); 22 aggiunge `accantonati` (voce 63). Le migrazioni sono in `lib/dati/database.dart` e sono provate dai test.

## 10. Regole del budget

**Scelta (16 novembre 2026):**

- Una transazione senza categoria, e che non è un trasferimento, va in "Da assegnare" (entrata) o lo riduce (uscita).
- Disponibile della categoria = riportato dal mese precedente + assegnato + movimenti del mese.
- A fine mese il disponibile positivo passa al mese successivo. Per quello negativo (categoria sforata) si sceglie categoria per categoria (richiesta del 16 novembre 2026):
  - **sottrai da "Da assegnare" del mese successivo** (predefinito): la categoria riparte da zero;
  - **sottrai dal disponibile della categoria del mese successivo**: la categoria parte in negativo e "Da assegnare" non cambia.

  La scelta vale per tutti i mesi, anche quelli passati, perché il budget si ricalcola dai movimenti. Durante il mese lo sforamento resta visibile nella categoria, in arancione.
- La carta di credito è un conto come gli altri con saldo negativo: le spese con la carta riducono subito il disponibile della categoria e il pagamento della carta è un trasferimento dal conto corrente. Non ci sono categorie speciali per il pagamento delle carte.
- Il mese mostrato ignora entrate e assegnazioni dei mesi successivi (confermato il 25 novembre 2026, senza avvisi aggiuntivi).
- Un'entrata da assegnare può valere per il mese successivo alla sua data ("Da assegnare: mese prossimo", voce 25).
- La quota mensile di un obiettivo con scadenza è (importo − disponibile a inizio mese) diviso i mesi dal mese corrente alla scadenza compresi, arrotondata per eccesso al centesimo. Con i dati di esempio dà esattamente gli importi assegnati nei mockup (150,00 e 60,00). Se nel mese si è speso intaccando il riportato (attività negativa e disponibile sotto il riportato), il mese del pagamento chiude la raccolta: la quota è (importo − disponibile) diviso i mesi dal mese successivo alla scadenza (21 dicembre, bollo pagato).

## 11. Interfaccia

**Scelta (16 novembre 2026):**

- **Una sola app adattiva:** da 800 pixel di larghezza in su barra laterale (desktop), sotto barra in basso (telefono). Le schermate Budget e Transazioni passano alla versione da telefono sotto i 640 pixel del loro spazio.
- **Nessuna libreria per lo stato:** un `ChangeNotifier` (`StatoApp`) per mese, sezione e conto aperto; le schermate rileggono il database a ogni modifica (`Osserva`).
- **Caratteri inclusi nell'app** (Inter e Space Grotesk, licenza OFL) invece di scaricarli: l'app deve funzionare offline.
- **Trasferimento** come terzo tipo nel modulo "Nuova transazione", accanto a uscita ed entrata (nel mockup del telefono c'erano solo le prime due).
- **Riconciliazione semplice:** un solo stato per transazione (riconciliata o no). "Riconcilia" chiede se il saldo corrisponde a quello della banca e, se sì, segna riconciliate tutte le transazioni del conto.
- **Primo avvio:** scelta tra un budget vuoto con gruppi e categorie di base e i dati di esempio.

## 12. Riordino e assegnazione dallo storico

**Scelta (16 novembre 2026):**

- **Riordino:** si trascinano le categorie, anche da un gruppo all'altro. Anche i gruppi si trascinano (richiesta del 16 novembre 2026): un gruppo si sposta con tutte le sue categorie e va dopo il gruppo in cui viene lasciato, o in cima se lasciato sopra il primo. L'ordine è salvato nel database.
- **"Come il mese scorso"** assegna lo stesso importo assegnato nel mese precedente; **"Media degli ultimi 3 mesi"** la media di quanto assegnato nei tre mesi precedenti. Si usa l'assegnato, non lo speso.
- **Menu sull'assegnato (11 dicembre 2026):** "Come lo speso" assegna lo speso netto del mese (zero se i rimborsi superano le spese). Sul telefono la pressione lunga sul disponibile apre il menu: la riga si trascina dal nome.
- **Media:** divide sempre per tre, contando zero i mesi senza assegnazione; arrotonda al centesimo più vicino e, a metà strada, verso l'importo più grande in valore assoluto.
- **Gruppo e tutte le categorie:** l'importo sostituisce quello già assegnato nel mese, dopo una conferma che mostra il totale. Per una sola categoria le due proposte riempiono il campo, che si può ancora modificare.

## 13. Report

**Scelta (16 novembre 2026):**

- **Periodi:** "Mese singolo", "Tre mesi" e "Da inizio anno" (da gennaio), che finiscono sempre con il mese mostrato; il mese è lo stesso del Budget e si cambia con le frecce o con il calendario dei mesi. I nomi non dicono "questo mese" né "ultimi", perché il mese mostrato può essere uno passato (richiesta del 16 novembre 2026).
- **Trasferimenti** esclusi: non sono né entrate né uscite.
- **Saldi iniziali** esclusi (deciso il 16 novembre 2026): il saldo con cui si apre un conto va in "Da assegnare", ma non è un'entrata del periodo. La transazione è segnata nel database (`saldo_iniziale`, schema versione 2).
- **Uscite di una categoria:** spesa netta del periodo, cioè spese meno rimborsi. Se i rimborsi superano le spese, il saldo conta tra le entrate e la categoria non compare.
- **Senza categoria:** un'entrata senza categoria è un'entrata; un'uscita senza categoria va nella riga "Senza categoria", sempre in fondo all'elenco.
- Così la **differenza** (entrate − uscite) è la variazione del totale dei conti nel periodo, saldi iniziali esclusi.
- **Ordine:** dalla categoria con più uscite; a parità, nell'ordine del Budget. Le percentuali sono calcolate in millesimi interi e arrotondate.
- **Percentuali (9 dicembre 2026):** gruppi e categorie mostrano la quota sul totale dei gruppi (assegnato o speso; speso nel flusso delle uscite), con un decimale, nella legenda della barra, nei due flussi (anche al passaggio del mouse) e in «Voce per voce». Resto, entrate e conti non hanno percentuale. Se nel flusso manca spazio si accorcia il nome, non le cifre.
- **Aspetto (16 novembre 2026):** rifatto sul modello dell'modello "Budget mensile" del proprietario, con l'aspetto chiaro di DuckySaving. Dall'alto: i tre numeri (entrate, assegnato o speso, resto), "Le entrate divise per gruppi" (barra unica a blocchi, resto a righe, segno tratteggiato), "Il flusso delle entrate" (diagramma entrate → gruppi → categorie, con l'importo al passaggio del mouse; sul telefono si scorre di lato) e "Voce per voce" (una scheda per gruppo, barrette sulla stessa scala). Un colore per gruppo, uguale nelle tre viste; il primo è l'accento blu.
- **Assegnato o speso:** si sceglie con un interruttore; si parte da "Assegnato", come nel modello. Con "Assegnato" gli importi sono le assegnazioni dei mesi del periodo e il resto sono le entrate non assegnate; con "Speso" sono le uscite nette e il resto è il risparmiato. Le categorie a zero e i gruppi vuoti non compaiono.
- **Ordine (16 novembre 2026):** gruppi e voci vanno dal più grande al più piccolo, nella barra, nel flusso e nelle schede; a parità resta l'ordine del Budget. Il colore di un gruppo dipende invece dalla sua posizione nel Budget, così non cambia da un mese all'altro.
- **Flusso delle uscite (17 novembre 2026):** sotto il flusso delle entrate, un secondo diagramma conti → gruppi → categorie che mostra da quali conti escono i soldi. Usa sempre lo speso, qualunque sia la scelta Assegnato/Speso. Conta la spesa netta di ogni categoria su ogni conto (un rimborso arrivato su un altro conto non la riduce); trasferimenti, conti fuori budget, entrate senza categoria e saldi iniziali restano fuori. I gruppi hanno gli stessi colori degli altri grafici.
- **Tolto** l'elenco "Uscite per categoria" del primo Report: le stesse cifre sono nelle schede "Voce per voce" con "Speso".

- **Schede (17 novembre 2026, dai report di YNAB classic mostrati dal proprietario):** in testa al Report, sotto mese e periodo, cinque schede: "Dove vanno i soldi" (tutto quanto sopra), "Beneficiari", "Andamento", "Entrate e uscite" e "Patrimonio". Su desktop stanno in una riga, sul telefono vanno a capo. L'interruttore Assegnato/Speso compare solo nella prima. "Spesa per categoria" di YNAB non c'è: flussi e voce per voce mostrano già lo stesso. L'aspetto è quello di DuckySaving (riquadri chiari, colori dei gruppi), non quello di YNAB.
- **Periodi:** si aggiungono "Sei mesi" e "Dodici mesi", sempre fino al mese mostrato. Le schede mese per mese (Andamento, Entrate e uscite, Patrimonio) hanno un periodo a parte che parte da "Dodici mesi" (dal 1° dicembre 2026 anche con "Mese singolo"); "Dove vanno i soldi" e "Beneficiari" ripartono da "Mese singolo". Nelle schede mese per mese il periodo comincia dal mese della prima transazione, se è più tardi: i mesi in cui l'app non era usata non abbassano le medie.
- **Beneficiari:** spesa netta (spese meno rimborsi) per beneficiario nel periodo, dal più grande; i nomi si uniscono senza badare a maiuscole e spazi ai lati ("Lidl" e "lidl"). Contano le stesse transazioni delle uscite del Report: niente entrate senza categoria, trasferimenti tra conti del budget, saldi iniziali, conti fuori budget e promemoria senza importo. Un trasferimento verso un conto fuori budget compare come "Trasferimento a …". Si mostrano i primi 20, con "Mostra tutti"; toccando un beneficiario si apre l'elenco delle sue transazioni nel periodo con il totale.
- **Andamento:** una colonna per mese con la spesa divisa per gruppi (colori come nelle altre schede, gruppi nell'ordine del Budget dal basso) e la media tratteggiata. Ogni mese segue le regole del Report (spesa netta per categoria nel mese). Toccando o passando sopra una colonna si vede il dettaglio per gruppo con la media di ogni gruppo; sotto, l'elenco dei mesi con la freccia rispetto al mese prima.
- **Entrate e uscite:** tabella con una colonna per mese, poi Media e Totale; righe Totale entrate, un gruppo per riga (toccandolo si aprono le categorie), Totale uscite e Netto (entrate meno uscite, blu se positivo e arancione se negativo). La colonna dei nomi resta ferma e i mesi scorrono di lato, partendo dai più recenti, con una barra di scorrimento sempre visibile; su desktop si trascinano anche con il mouse. Le medie sono divisioni intere arrotondate al centesimo.
- **Patrimonio:** la somma dei saldi di tutti i conti a fine mese, compresi i conti fuori budget, i saldi iniziali e i conti chiusi. Sopra lo zero i conti con saldo positivo, sotto quelli negativi (carte, prestiti), la linea è il patrimonio netto; in alto patrimonio, attivo, debiti del mese scelto e variazione nel periodo; sotto, l'elenco dei mesi con la variazione.

## 14. Mesi affiancati nel Budget

**Scelta (16 novembre 2026):**

- Solo su desktop, da 1 a 3 mesi; sul telefono il Budget mostra sempre un mese.
- Il mese scelto con le frecce è il **primo** a sinistra; gli altri sono i mesi successivi. Le frecce spostano tutto di un mese.
- Quanti mesi mostrare si sceglie nella schermata; se la finestra è troppo stretta se ne mostrano meno, e la scelta torna valida allargandola. La scelta non è salvata: all'avvio si riparte da un mese.
- Con più mesi il riquadro grande "Da assegnare" lascia il posto a un'intestazione per mese, con le stesse azioni.
- La barra dell'obiettivo sotto il nome della categoria si riferisce al primo mese mostrato.

## 15. Obiettivi nell'interfaccia

**Scelta (16 novembre 2026):**

- Un solo tipo di obiettivo, di risparmio: un totale da accumulare nel disponibile della categoria, con scadenza facoltativa espressa come mese.
- Si imposta, si cambia e si toglie dalla finestra della categoria nel Budget. Le scadenze proposte vanno dal mese mostrato a cinque anni dopo.
- La quota mensile (voce 10) compare accanto alla barra solo se c'è una scadenza e l'obiettivo non è ancora raggiunto; con più mesi affiancati si riferisce al primo mese mostrato.

## 16. Saldo iniziale dei conti

**Scelta (16 novembre 2026):**

- Il saldo iniziale è una sola transazione per conto, marcata `saldoIniziale`, senza categoria e riconciliata. Si imposta alla creazione del conto e si corregge da "Modifica conto"; portarlo a zero la elimina.
- Conta come entrata da assegnare nel mese della sua data (un debito iniziale, per esempio di una carta di credito, riduce "Da assegnare"); il Report non lo conta tra le entrate.
- La data è sceglibile: chi inizia a usare l'app a metà mese può mettere il saldo al primo giorno del mese o a un'altra data.

## 17. Scelta del mese e semaforo dei mesi

**Scelta (16 novembre 2026):**

- Accanto al nome del mese, in Budget e Report, c'è un pulsante con il calendario (lo apre anche un tocco sul nome). Si apre un anno alla volta, con le frecce per cambiare anno, i dodici mesi e "Mese corrente". È un unico componente (`lib/ui/selettore_mese.dart`).
- **Semaforo dei mesi:** ogni mese con assegnato o spesa si colora secondo lo speso nelle categorie rispetto all'assegnato del mese: verde sotto il 90%, giallo dal 90% al 100%, rosso oltre (o se c'è spesa senza assegnato). Sotto il nome compare anche la percentuale, così l'informazione non sta solo nel colore. Lo speso è la spesa netta per categoria, come nel Budget. Soglie confermate il 25 novembre 2026 (mesi: 90% e 100%; giorni: media e doppio della media).

## 18. Spese fisse e calendario dei giorni

**Scelta (16 novembre 2026):**

- **Spesa fissa:** contrassegno sulla categoria (colonna `spesa_fissa`, schema versione 3), da attivare toccando la categoria nel Budget. Chi aggiorna un database esistente o parte da zero trova già segnate le categorie del gruppo "Spese fisse".
- **Calendario dei giorni** nel Report, per l'ultimo mese del periodo: ogni giorno mostra la spesa variabile (uscite nette nelle categorie non fisse e uscite senza categoria; trasferimenti e saldi iniziali esclusi) e si colora rispetto alla media giornaliera del mese: verde fino alla media, giallo fino al doppio, rosso oltre. I giorni senza spesa variabile restano bianchi; le spese fisse compaiono come "+ 750 fisse", senza colore.
- **Media:** spesa variabile del mese divisa per i giorni del mese; per il mese in corso, per i giorni fino a oggi. In un mese futuro non ci sono colori.
- Toccando un giorno compaiono sotto il calendario tutte le sue transazioni, comprese spese fisse, entrate e trasferimenti.

## 19. Transazioni ricorrenti

**Scelta (16 novembre 2026):**

- **Cosa si ripete:** uscita, entrata o trasferimento, con conto (e conto di arrivo), beneficiario, categoria, nota e importo in centesimi; si salvano nella tabella `ricorrenze` (schema versione 4).
- **Frequenze** (dal 17 novembre 2026 le stesse di YNAB 4, su richiesta del proprietario): una volta sola, ogni giorno, ogni settimana, ogni 2 settimane, due volte al mese, ogni 4 settimane, ogni mese, ogni 2 mesi, ogni 3 mesi, ogni 4 mesi, ogni 6 mesi, ogni anno, ogni 2 anni. Più una data di inizio ("Prima volta") e una fine facoltativa ("Fino al", compresa). "Due volte al mese" cade nel giorno della prima volta e 15 giorni dopo (o prima, se la prima volta è oltre il 15): il 10 e il 25, oppure il 30 e il 15, con l'ultimo del mese nei mesi più corti. "Una volta sola" ha una sola scadenza; nel "Ripeti" di Nuova transazione non c'è, perché sarebbe la transazione stessa.
- **Importo variabile** (17 novembre 2026): una ricorrente può non avere importo (lo stipendio, le bollette che cambiano ogni mese); si salva con importo zero. Di norma è da confermare: attivando "Importo variabile" l'interruttore "Inserisci da sola" si spegne e nella conferma il campo dell'importo parte vuoto. Lasciandolo vuoto si conferma come promemoria senza importo. Se invece si riaccende "Inserisci da sola", a ogni scadenza entra da sola come promemoria senza importo (aggiornato il 17 novembre 2026 con la voce 22). "Conferma tutte" la lascia in attesa. In elenco l'importo compare come "Variabile".
- **Calendario:** ogni scadenza si calcola dalla data di inizio e dal suo numero d'ordine. Nei mesi più corti un giorno che non esiste diventa l'ultimo del mese (31 gennaio → 28 febbraio → 31 marzo); il 29 febbraio annuale diventa il 28 negli anni non bisestili.
- **Inserita da sola o da confermare** (deciso dal proprietario il 17 novembre 2026): ogni ricorrente ha l'interruttore "Inserisci da sola" (colonna `automatica`, schema versione 7), nel modulo di Ricorrenti e sotto "Ripeti" nella nuova transazione. Acceso, ed è la scelta di partenza, alla scadenza la transazione entra direttamente nel registro, da riconciliare, con il simbolo della ripetizione. Spento, vale il flusso "da confermare" del punto seguente. Nell'elenco delle ricorrenti quelle da confermare lo dicono ("· da confermare").
- **Ricorrenti già esistenti:** passando alla versione 7 restano da confermare, cioè si comportano come prima; per renderle automatiche si accende l'interruttore modificandole. Cambiando l'interruttore, le volte già in attesa restano da confermare: cambia solo il trattamento delle volte successive.
- **Da confermare** (deciso dal proprietario il 16 novembre 2026; vale per le ricorrenti con "Inserisci da sola" spento): alla scadenza l'app prepara una "scadenza in attesa" (tabella `scadenze_in_attesa`), che compare in cima alla schermata Ricorrenti sotto "Da confermare". Si conferma (si possono correggere importo e data), si scarta (quella volta non avviene) oppure si confermano tutte. Confermata, diventa una transazione del registro, da riconciliare come le altre, con il simbolo della ripetizione e i dati attuali della ricorrente.
- **Prima della conferma non conta** (ricorrenti da confermare): una scadenza in attesa non è una transazione, quindi non entra in saldi, Budget, Report e calendario dei giorni. Così il registro resta fatto solo di movimenti sicuri.
- **Dove si vede:** un contatore accanto a "Ricorrenti" nella barra laterale; sul telefono sull'icona "Altro" e accanto a "Transazioni ricorrenti".
- **Avviso nel Budget** (richiesto il 17 novembre 2026): con almeno una volta in attesa, il Budget mostra una striscia azzurra tenue, sotto i totali su desktop e sotto "Da assegnare" sul telefono: "2 ricorrenti da confermare" e, sotto, "In attesa dal 03/11/2026 · non contano nel Budget finché non le confermi" (con una sola: "Scadenza del …"). Toccandola, o con "Vedi e conferma" su desktop, si apre la sezione Ricorrenti, dove "Da confermare" è in cima. Compare in ogni mese mostrato, anche se le volte in attesa sono di un altro mese, perché finché non si confermano mancano nel Budget; sparisce da sola quando non ce ne sono più. Non c'è un "Conferma tutte" nell'avviso: confermare senza vedere importi e date sarebbe troppo facile da sbagliare, e le ricorrenti a importo variabile vanno comunque completate una per una.
- **Spese previste a fine mese** (richieste il 22 novembre 2026): il Budget del mese in corso mostra "Previste fino a fine mese", la somma delle uscite ricorrenti con scadenza dopo oggi ed entro fine mese (quelle di oggi o già scadute sono già inserite o da confermare). Scelta più semplice: solo le ricorrenti, nessuna stima di spese non programmate; contano le uscite dei conti nel budget e i trasferimenti verso conti fuori budget con categoria; le entrate e i conti fuori budget no; l'importo variabile non ha cifra e si legge come "+ N a importo variabile"; nei mesi passati o futuri la voce non compare.
- **Quando si preparano:** all'apertura dell'app, quando torna in primo piano (sul telefono può restare aperta per giorni) e subito dopo aver salvato una ricorrente.
- **Giorni con l'app chiusa:** all'apertura si inseriscono (o si preparano da confermare) tutte le volte arretrate, ognuna con la sua data, così ogni spesa cade nel mese giusto del Budget. Per sicurezza non più di 1000 per volta.
- **"Ripeti" nel modulo "Nuova transazione":** scegliendo una frequenza, la transazione salvata diventa la prima volta di una nuova ricorrente con gli stessi dati; le volte successive entrano da sole o sono da confermare secondo l'interruttore "Inserisci da sola", che compare sotto "Ripeti". Senza data di fine: la si aggiunge modificando la ricorrente.
- **Volte future:** non compaiono nel registro né nel Budget, che restano fatti di movimenti avvenuti (coerente con la voce 10); la schermata Ricorrenti mostra la prossima data di ognuna.
- **Modifica:** il modulo mostra la "Prossima volta". Se frequenza e prossima volta non cambiano, la serie resta agganciata alla data di inizio originale; altrimenti riparte dalla nuova data. Le transazioni già inserite non cambiano. Una prossima volta nel passato inserisce subito le volte arretrate (o le prepara da confermare).
- **Eliminazione:** toglie la ricorrente e le sue volte da confermare; le transazioni già confermate restano come transazioni normali.
- **Dove:** voce "Ricorrenti" nella barra laterale su desktop, "Transazioni ricorrenti" in Altro sul telefono.
- **Sincronizzazione (22 dicembre 2026):** ogni campo della ricorrente vince da solo (l'ultimo che scrive), quindi se A sposta la prossima volta (`inizio` nuovo, `generate` a zero) mentre B genera una volta (`generate` avanti), dopo l'unione la serie saltava mesi. Dopo un'unione che tocca `inizio`, `frequenza` o `generate` (o la riga intera) di una ricorrente, se l'ultima volta segnata come fatta cade oltre 5 giorni da oggi, `generate` torna alla prima volta non ancora arrivata (`_riportaGenerate`). Non si fa a ogni generazione: «Nuovo anno» e le ricorrenti con importo dalla banca possono avere `generate` avanti. Ogni dispositivo la fa da sé con lo stesso risultato e la correzione non entra nel registro; le volte già inserite non si rifanno (stesso seme). La transazione generata da B prima di sapere dello spostamento resta.

## 20. Importazione da YNAB 4 e conti fuori budget

**Scelta (16 novembre 2026):**

- **Da dove:** i due file di YNAB 4 "File > Export": `Register.csv` (transazioni) e `Budget.csv` (assegnato, uscite e saldo di ogni categoria mese per mese). Si legge il CSV e non `Budget.yfull`, perché contiene tutto quello che serve. Il lettore accetta tabulazioni o virgole, importi come "€1234,56" o "$1,234.56", date "gg/mm/aaaa" o "mm/gg/aaaa" (si capisce dai giorni oltre il 12) e mesi in italiano o in inglese.
- **Dove:** sezione "Importa" (sul telefono in Altro) e, al primo avvio, il pulsante "Importa da YNAB 4". Si scelgono i due file, anche insieme (l'app li riconosce dalle colonne), si vede un riepilogo e si importa.
- **Sostituisce tutto:** l'importazione toglie conti, categorie, transazioni, assegnazioni e ricorrenti presenti e li sostituisce; se c'erano dati chiede conferma. Unire i dati di YNAB a quelli già presenti creerebbe doppioni. Si tolgono anche banche collegate, «Da abbinare», storico e regole sui beneficiari, che puntano a conti e categorie sostituiti. Dalla voce 21 si può invece importare in un budget nuovo.
- **Conti fuori budget:** YNAB li ha ("Off-Budget") e ora anche DuckySaving (colonna `fuori_budget`, interruttore "Fuori budget" in Nuovo conto e Modifica conto). Il saldo si segue, ma i loro movimenti non toccano categorie, "Da assegnare", Report, semaforo e calendario dei giorni. Un trasferimento tra un conto nel budget e uno fuori conta, sul lato nel budget, come un'uscita o un'entrata: con una categoria è una spesa di quella categoria (per esempio i risparmi spostati su un conto deposito fuori budget), senza va in "Da assegnare". Nella barra laterale e nell'elenco dei conti stanno sotto "Fuori budget" e il "Totale" non li conta.
- **Come si riconoscono:** il CSV non dice quali conti sono fuori budget. In YNAB 4 solo le righe dei conti nel budget hanno una categoria (anche il saldo iniziale, che va in "Income"), quindi un conto senza nessuna riga con categoria è fuori budget.
- **Conti vuoti:** un conto con solo il saldo iniziale a zero (o righe a zero) e saldo zero si importa chiuso, così non affolla l'elenco.
- **Categorie:** gruppi e categorie nell'ordine del Budget. Le categorie nascoste di YNAB restano nascoste, nel loro gruppo se esiste ancora, altrimenti nel gruppo "Categorie nascoste". "Income: Available this month" diventa un'entrata senza categoria, cioè "Da assegnare"; "Income: Available next month" diventa "Da assegnare: mese prossimo" (voce 25). YNAB non ha le spese fisse: si segnano dopo, dal Budget.
- **Sforamenti:** la regola di ogni categoria si ricava dai saldi del budget. Se il mese dopo uno sforamento il saldo porta con sé il negativo (la freccia rossa di YNAB), la categoria usa "sottrai dal disponibile della categoria"; altrimenti quella predefinita. Conta l'ultimo mese in cui la categoria era sforata.
- **Trasferimenti:** YNAB scrive una riga per conto ("Transfer : nome del conto"); le due metà si accoppiano per data, conti e importo, anche quando ce ne sono di uguali nello stesso giorno. Quelli a importo zero non si importano; una metà senza compagna diventa un movimento normale senza categoria.
- **Altro:** le transazioni divise ("Split") diventano una transazione per riga, con la nota senza "(Split 1/2)"; "C" e "R" diventano riconciliate. Il tipo di conto si ricava dal nome (contanti, carta di credito, altrimenti conto corrente). Le transazioni programmate di YNAB non sono nei CSV: si leggono da `Budget.yfull` (punto seguente).
- **Transazioni programmate** (richieste il 17 novembre 2026): si sceglie facoltativamente anche `Budget.yfull`, il file del budget nella cartella di YNAB (`…/nome~….ynab4/data1~…/cartella del dispositivo/`), che è JSON. Ogni programmata non cancellata diventa una ricorrente con conto, conto di arrivo, beneficiario, categoria, nota, importo e prossima data. Gli importi nel JSON sono numeri decimali: prima di leggerlo diventano testo e poi centesimi, senza passare dalla virgola mobile.
  - **Frequenze:** tutte quelle di YNAB 4 hanno la loro corrispondente (voce 19). Il riepilogo elenca, con il motivo, solo le programmate che non si possono importare (per esempio su un conto che non c'è).
  - **Senza importo:** in YNAB una programmata a zero (stipendio, bollette variabili) si completa a ogni volta; qui diventa una ricorrente con importo variabile, da confermare scrivendo l'importo. Le altre sono automatiche, come in YNAB.
  - **Trasferimenti verso un conto fuori budget con categoria** (per esempio un risparmio mensile): la ricorrente tiene la categoria e, a ogni volta, la mette sulla metà nel budget, così conta come spesa di quella categoria come in YNAB. Vale anche per i trasferimenti ricorrenti creati nell'app.
- **Verifica:** con i file reali del proprietario (non inclusi nel repository) il disponibile di ogni categoria in ogni mese esportato è uguale al "Category Balance" di YNAB. I test usano dati inventati.

## 21. Più budget sullo stesso dispositivo

**Scelta (16 novembre 2026, su osservazione del proprietario):**

- **Un file per budget.** Ogni budget è un database SQLite a sé nella cartella dei dati dell'app (`duckysaving-<id>.sqlite`), con un indice `duckysaving_budget.json` che ne tiene nome, id e file e ricorda l'ultimo aperto. Si è scartata la colonna "budget" in ogni tabella: avrebbe richiesto di filtrare ogni interrogazione e di riscrivere lo schema, con il rischio di mescolare i dati.
- **Chi aggiorna non perde nulla:** il database di prima (`duckysaving.sqlite`) diventa "Il mio budget". Se l'indice manca o è illeggibile, si ricostruisce dai file presenti (al più si perdono i nomi).
- **Cartella (25 novembre 2026):** la cartella dei dati dell'app (`getApplicationSupportDirectory`, su Linux `~/.local/share/…`, su Windows `AppData\Roaming\…`), non quella dei documenti, che su Windows è spesso sincronizzata da OneDrive. Al primo avvio i database e l'indice si spostano dalla cartella dei documenti, se la nuova non ha ancora l'indice; gli altri file restano dove sono.
- **Sincronizzazione:** ogni budget ha un id stabile (non cambia rinominandolo), così più avanti potrà avere la sua cartella su Drive o Dropbox e il suo registro di modifiche (voce 3).
- **Interfaccia:** "I miei budget" si apre dal nome del budget sotto "DuckySaving" nella barra laterale, da Altro sul telefono e dalla schermata di benvenuto. Toccando un budget lo si apre; "Nuovo budget" ne crea uno vuoto e lo apre sul benvenuto (da zero, dati di esempio o YNAB 4); dal menu di ogni riga si rinomina o si elimina, con conferma. Il budget aperto non si elimina (prima se ne apre un altro) e nemmeno l'unico rimasto. I nomi non possono essere vuoti né ripetuti (senza badare alle maiuscole).
- **Cambio di budget:** l'app chiude le finestre aperte e ricomincia dal Budget del nuovo, nel mese corrente; all'avvio riapre l'ultimo usato.
- **Importazione da YNAB 4:** se il budget aperto ha già dei dati, si sceglie tra "Importa in un nuovo budget" (proposta, nome iniziale "Da YNAB 4") e "Sostituisci i dati". In un budget vuoto si importa lì, come prima.

## 22. Transazioni senza importo e modifica delle transazioni

**Scelta (17 novembre 2026, richiesta del proprietario):**

- **Senza importo = promemoria.** Nel modulo della transazione l'importo è facoltativo: vuoto vale zero. Una transazione a zero non cambia saldi, Budget, Report e semaforo, ma resta nel registro per ricordare che qualcosa è successo. Un'uscita senza importo può restare senza categoria. Vale anche per i trasferimenti.
- **Nel registro:** su desktop le colonne Uscita ed Entrata restano vuote; sul telefono l'importo è "—". Senza categoria la colonna dice "Senza importo".
- **Ricorrenti:** una ricorrente con importo variabile si può confermare lasciando vuoto l'importo, oppure renderla automatica: entra da sola come promemoria a zero. Con "Ripeti" e importo vuoto nasce una ricorrente a importo variabile.
- **Modifica:** toccando una riga del registro (desktop e telefono) si apre "Modifica transazione", lo stesso modulo della nuova, con "Ripeti" solo se la transazione non è un trasferimento, una divisa o già una ricorrente: scegliendo una frequenza la transazione esistente diventa la prima volta di una nuova ricorrente (`ripetiTransazioneEsistente`, 14 dicembre 2026). Si cambiano tipo, importo, conti, beneficiario, categoria, data e nota; così un promemoria si completa con l'importo. Pressione lunga e tasto destro continuano a eliminare.
- **Sul posto (25 novembre 2026):** la modifica cambia le righe esistenti invece di sostituirle; passando da spesa o entrata a trasferimento si aggiunge solo l'altra metà, e al contrario se ne toglie una.
- **Cosa resta:** lo stato "riconciliata" sui conti che non cambiano e il legame con la ricorrente. Un trasferimento si modifica su entrambi i conti, e la categoria verso un conto fuori budget resta quella che aveva (il modulo non la mostra).
- **Saldo iniziale:** non si apre da qui; si cambia da "Modifica conto" (voce 16).
- **Disponibile della categoria:** modificando, "dopo la modifica" toglie l'effetto della transazione com'era, se era nella stessa categoria e nello stesso mese.

## 23. Importazione da foglio di calcolo

**Scelta (17 novembre 2026, richiesta del proprietario):**

- **Da dove:** un file `.xlsx` (anche scaricato da Google Fogli), un CSV (anche l'estratto movimenti di una banca: separatore tabulazione, punto e virgola o virgola, testo UTF-8 o Latin-1, righe di presentazione prima delle colonne) oppure il link di un foglio Google. Non si leggono `.xls` e `.ods`: si salvano come `.xlsx`.
- **Foglio Google senza account:** l'app scarica l'esportazione `.xlsx` che Google offre per i fogli condivisi con "Chiunque abbia il link" o pubblicati sul web; se il foglio non è condiviso lo dice e suggerisce di scaricarlo. Niente accesso con l'account Google per ora: servirebbe un'app registrata su Google e il login, e resta l'opzione per la scrittura sul foglio (voce 4). È l'unico punto dell'app che usa la rete, e solo su richiesta; su Android il permesso INTERNET è ora anche nella versione di rilascio.
- **Due contenuti:** "Transazioni" (data, importo oppure uscite ed entrate in due colonne, beneficiario, categoria, nota, conto) e "Piano del budget" (categoria, importo mensile, gruppo facoltativo). L'app propone tipo, riga delle intestazioni e colonne leggendo i nomi delle colonne (anche quelli delle banche, come "Data contabile", "Addebiti", "Accrediti", "Causale"); l'utente li può cambiare e vede subito l'anteprima.
- **Piano del budget** (il foglio del proprietario è di questo tipo): l'importo previsto diventa l'**assegnato del mese** scelto (di partenza il mese corrente), non un obiettivo, perché nel metodo a base zero è quanto si mette nella categoria ogni mese; per i mesi dopo c'è "Come il mese scorso" (voce 12). Le categorie si abbinano per nome, senza badare alle maiuscole; quelle che mancano si creano nel loro gruppo o, senza gruppo, in "Importate". Un nome di gruppo vale dalla sua riga fino al gruppo successivo e le categorie prima del primo gruppo vanno nel primo; nella colonna dei gruppi gli importi (subtotali) non contano. Si saltano la riga del totale, le righe senza importo (titoli e note) e le categorie ripetute. L'assegnato importato sostituisce quello del mese, e l'anteprima dice per quante categorie.
- **Categorie con lo stesso nome (11 dicembre 2026):** se il foglio indica un gruppo che esiste, vale solo la categoria di quel gruppo (se manca, si crea lì). Un gruppo che non esiste trova la categoria di un altro solo se il nome è unico nel budget e il foglio non lo ripete sotto più gruppi.
- **Transazioni:** si aggiungono a quelle presenti, mai al loro posto: per questo non c'è la scelta tra budget nuovo e sostituzione dell'importazione da YNAB (per partire puliti si crea prima un budget nuovo da "I miei budget"). Conti e categorie si abbinano per nome ("Gruppo: Categoria" o solo il nome); quelli che mancano si creano. Le righe senza conto vanno sul conto scelto (o su un conto nuovo). Senza categoria si usa quella dell'ultima transazione con lo stesso beneficiario, altrimenti la riga va in "Da assegnare". Senza importo la riga è un promemoria (voce 22). Entrano da riconciliare.
- **Doppioni:** una riga è "già presente" se sullo stesso conto c'è una transazione con stessa data e stesso importo, "forse già presente" se l'importo è uguale e la data dista al massimo 3 giorni (la spesa scritta a mano e poi contabilizzata dalla banca). Ogni transazione presente vale per una sola riga, così due spese uguali nello stesso giorno restano due. Le une e le altre partono non scelte; ogni riga si sceglie o si toglie, e ci sono "Solo le nuove", "Tutte", "Nessuna". Il beneficiario non conta, perché le banche lo scrivono in modo diverso.
- **Importi e date senza virgola mobile:** nel `.xlsx` i numeri si leggono come testo e diventano centesimi spostando la virgola sulle cifre (anche "12.300000000000001" e la notazione scientifica), arrotondando al centesimo. Le date possono essere giorni di Excel, "gg/mm/aaaa" (o con trattini e punti, anno a due cifre), "aaaa-mm-gg", "3 nov 2026", con o senza ora; "mm/gg/aaaa" si riconosce se un giorno supera 12. Gli importi accettano "1.234,56", "1,234.56", "€ 12,5", "(12,00)", "12,00-"; un solo separatore seguito da tre cifre è delle migliaia.
- **Modello da compilare:** "Scarica il modello da compilare" salva un `.xlsx` con i fogli "Budget" (Gruppo, Categoria, Importo mensile), "Transazioni" (Data, Conto, Beneficiario, Categoria, Nota, Uscita, Entrata) e "Istruzioni", con righe di esempio. Le intestazioni sono quelle che l'importazione riconosce da sola. Importi e date sono scritti come testo, così si vedono come vanno scritti.
- **Pensata anche per gli estratti conto delle banche:** l'abbinamento delle colonne, i doppioni e le righe da scegliere servono anche per gli estratti in CSV o Excel; i trasferimenti tra conti nel foglio non si riconoscono ancora e arrivano come uscite ed entrate normali.
- **Codice:** `lib/importa/tabella.dart` (lettura di `.xlsx` e CSV, scrittura del modello), `lib/importa/foglio.dart` (colonne, righe, doppioni), `lib/importa/importa_foglio.dart` (anteprima e scrittura nel database), `lib/importa/google.dart`, `lib/ui/importa/importa_foglio.dart`. Pacchetti aggiunti: `archive` e `xml`.

## 24. Filtri del Report

**Scelta (17 novembre 2026):**

- Una barra "Filtri" in cima al Report, uguale per tutte le schede, con tre scelte multiple: **conti**, **categorie** (per gruppo o una per una) e **beneficiari** (con la ricerca). "Azzera filtri" li toglie tutti. I filtri restano finché l'app è aperta e non sono salvati.
- Contano solo le transazioni che passano tutti i filtri. Il filtro sui beneficiari confronta i nomi senza badare a maiuscole e spazi, come la scheda Beneficiari.
- **Categorie:** con questo filtro restano fuori le entrate da assegnare e le uscite senza categoria, quindi "Dove vanno i soldi" mostra solo le uscite (niente entrate, niente resto, niente flusso delle entrate). Anche l'assegnato si limita alle categorie scelte.
- **Assegnato:** non dipende da conti e beneficiari, perché si assegna alle categorie e non ai conti.
- **Patrimonio:** dipende solo dal filtro sui conti.
- Il semaforo nel calendario dei mesi non usa i filtri.

## 25. Entrate da assegnare il mese prossimo

**Scelta (17 novembre 2026, richiesta del proprietario dopo l'uso di YNAB):**

- **Cosa:** un'entrata senza categoria può contare nel mese della sua data ("Da assegnare: questo mese", come prima) oppure nel mese successivo ("Da assegnare: mese prossimo"). Serve per lo stipendio che arriva a fine mese: a novembre si spendono i soldi entrati a ottobre, e il Budget di novembre non resta vuoto fino al giorno della paga. È anche il primo passo per vivere con un mese di anticipo.
- **Dove si sceglie:** nel menu della categoria di un'entrata, nel modulo della transazione (nuova e in modifica) e in quello delle ricorrenti. Sotto il menu della transazione si legge "Conta nel Budget di dicembre 2026"; nella ricorrente "Ogni volta conta nel Budget del mese dopo la sua data". Nel registro e negli elenchi delle ricorrenti la categoria è "Da assegnare: mese prossimo"; quella dell'altro caso resta "Da assegnare".
- **Nel database:** la transazione resta senza categoria, con la colonna `mese_successivo` (schema versione 8); la stessa colonna nelle ricorrenze passa il segno a ogni volta inserita o confermata, anche da "Ripeti". Il segno si tiene solo per le entrate senza categoria: scegliendo una categoria o passando a un'uscita si toglie. Scartate una categoria speciale (andrebbe esclusa da Budget, Report e filtri) e lo spostamento della data (il registro deve mostrare quando sono arrivati i soldi, per la riconciliazione).
- **Cosa conta il mese scelto:** "Da assegnare" del Budget e le entrate del Report ("Dove vanno i soldi", "Entrate e uscite"), in tutti i periodi e con tutti i filtri. Restano sulla data vera il registro, i saldi dei conti, il Patrimonio e il calendario dei giorni, che seguono i movimenti dei conti.
- **Regola di controllo:** alla fine di un mese, il totale dei conti è la somma dei disponibili più "Da assegnare" più le entrate già arrivate per il mese dopo.
- **Mese in ora locale:** il mese si calcola dalla data della transazione letta dal database (in ora locale), mai da un minimo o un massimo calcolato da SQLite.
- **Trasferimenti:** il segno vale solo per la metà nel budget di un trasferimento da un conto fuori budget, che è un'entrata vera (voce 20).
- **Importazione da YNAB 4:** le righe del registro con la categoria "Income: Available next month" (o con "mese prossimo"/"mese successivo") e le programmate di `Budget.yfull` con la categoria `Category/__DeferredIncome__` diventano entrate e ricorrenti per il mese prossimo, così i mesi tornano come in YNAB.

## 26. Conto di "Da assegnare"
- **Cosa:** nel Budget, sotto i totali del mese, il pulsante "Come si arriva a Da assegnare" (chiuso di partenza) apre un piccolo conto: rimasto dal mese prima, sforamenti del mese prima, entrate del mese, messo nelle categorie, e il totale "Da assegnare". Con più mesi affiancati ce n'è uno per mese; sul telefono sta sotto il riquadro "Da assegnare".
- **Formula** (`RiepilogoBudget`, `lib/core/budget.dart`, nessun dato nuovo): rimasto + sforamenti + entrate − assegnato = `daAssegnare`. Il rimasto è il "Da assegnare" di fine mese precedente prima dei suoi sforamenti; gli sforamenti sono solo quelli delle categorie con la regola predefinita (le altre tengono il negativo nella categoria); le entrate contano nel mese scelto (voce 25). I saldi iniziali (voce 16) contano allo stesso modo, ma hanno la riga «Saldi iniziali dei conti», presente solo nei mesi che ne hanno: non sono entrate del mese, e quelli negativi non sono «spese senza categoria», né nel riquadro né nel registro.
- **Scelte:** entrate in una riga sola; l'assegnato è quello di tutte le categorie, anche nascoste.

## 27. Calcoli nei campi importo
- **Operazioni:** `+`, `-`, `*` `×` `x`, `/` `÷` `:` e parentesi, con la precedenza solita. Numeri all'italiana come in `analizzaImporto`.
- **Centesimi interi:** il calcolo usa frazioni esatte di interi (nessun `double`); solo il risultato si arrotonda al centesimo, a metà via dallo zero. Divisione per zero e testi incompleti sono "Importo non valido".
- **Valore attuale:** nel campo "Assegnato" della categoria un testo che comincia con `+`, `-`, `*` o `/` parte dal valore attuale (200 e `+50` danno 250, `-50` dà 150; 28 dicembre 2026, richiesta del proprietario). Per scrivere un importo negativo: `0-50`. Il `−` tipografico con cui l'app scrive gli importi resta un segno, così una cifra negativa non viene sottratta di nuovo (il tasto `−` del tastierino Android scrive `-`). Negli altri campi `+50` vale 50 e `-50` vale −50.
- **Android (5 dicembre 2026):** la tastiera numerica non ha gli operatori, quindi nei tre campi importo con tastiera numerica (transazione, ricorrente, conferma di una scadenza) `CampoConOperatori` (`lib/ui/barra_operatori.dart`) mostra, solo su Android, un tasto calcolatrice accanto al campo. Aprendolo compare sotto la cifra un tastierino dell'app (cifre, virgola, + − × ÷ ( ), cancella, «=») e la tastiera di sistema resta chiusa (`TextInputType.none`); richiudendolo torna la tastiera numerica. Non è sempre aperto. Il calcolo riusa `calcolaImporto` (centesimi interi) e scatta con «=» o alla perdita del focus. I tasti non rubano il focus. Su desktop nulla cambia. Non provato su un telefono vero. Gli altri campi (Assegnato, saldo, obiettivo) usano già la tastiera di testo.
- **Dove:** `calcolaImporto` sostituisce `analizzaImporto` nei campi dell'interfaccia; l'importazione da file continua a usare `analizzaImporto`.

## 28. Ricorrenti divise per conto
- **Elenco generale:** una sezione per conto, nello stesso ordine della barra laterale (prima i conti nel budget, poi quelli fuori budget); dentro, l'ordine di prima. Il conto è quello di partenza (per un trasferimento, il conto "dal").
- **Per conto:** nel registro di un conto il pulsante "Transazioni ricorrenti" (a destra di "Aggiungi transazione") (telefono: icona con frecce circolari nella barra) apre `SchermataRicorrenti(nomeConto: ...)`. Su desktop resta nell'area di contenuto (`StatoApp.ricorrentiDelConto`), con la barra laterale sempre visibile e il conto evidenziato; sul telefono è una schermata a parte. Barra con tasto indietro e titolo "Ricorrenti · nome conto", solo le ricorrenti e le scadenze da confermare di quel conto. "Nuova ricorrente" parte già da quel conto (`nomeConto` anche in `apriModuloRicorrenza`).
- **Scartato:** spostare le ricorrenti dentro il menu del conto togliendo la sezione generale; la sezione resta per avere il quadro d'insieme.

## 29. Conti riordinabili nella barra laterale
- **Come:** su desktop le righe dei conti nella barra si trascinano (`ReorderableListView`); l'ordine si salva in `Conti.ordine` (`riordinaConti`), quindi resta nei dati locali e si sincronizza con il budget. Le ricorrenti lo seguono già.
- **Conti fuori budget:** restano in fondo, nella loro sezione, con un ordine proprio: si trascina solo dentro la propria sezione (scelta più semplice, nessun passaggio da una sezione all'altra: si cambia con la modifica del conto).
- **Telefono:** la barra non c'è, nessuna modifica.


## 30. Controllo aggiornamento
- **Fonte (30 novembre 2026):** il repository è privato, quindi l'API delle release di GitHub non risponde senza token e l'app non deve contenerne. L'app legge il file pubblico https://bashbbq.github.io/duckysaving/versione.json (`versione`, `pagina`, `note`) dal repository pubblico `BashBBQ/bashbbq.github.io`; lo aggiorna `tool/versione_json.dart` a ogni release (`RELEASE.md`). Si scarica solo quel file, senza inviare dati.
- **Quando (9 dicembre 2026):** all'avvio e quando l'app torna visibile, in silenzio, scaricando il file ogni volta (niente risposta salvata: con un solo controllo al giorno una release uscita dopo il primo avvio si vedeva solo il giorno dopo). Interruttore «Controlla aggiornamenti» in Altro (acceso di norma). Preferenze in `aggiornamenti.json` nella cartella privata dell'app.
- **Avviso:** banner in cima con «È disponibile la versione X», le note brevi, «Scarica» (apre `pagina` nel browser con `url_launcher`) e «Più tardi» (niente avviso fino al giorno dopo). Nessuna installazione automatica.
- **Local-first:** senza rete, senza file o con risposte strane il risultato è "nessun aggiornamento": nessun errore, nessun blocco.
- **Download pubblici (scelta del proprietario, 30 novembre 2026):** gli asset delle release di un repository privato non si scaricano senza accesso, quindi zip, APK e bundle Linux si pubblicano anche in una release del repository pubblico `BashBBQ/bashbbq.github.io`, tag `duckysaving-v<versione>`; `pagina` punta a quella release.
- **Test:** rete, preferenze e orologio iniettabili; `DuckySavingApp.controlloAggiornamento` è null nei test.

## 31. Annulla
- **Come:** trigger temporanei (`lib/dati/annulla.dart`, creati a ogni apertura del database) registrano per ogni modifica a una tabella del budget l'SQL inverso, in una tabella temporanea. Non si salva su disco: chiudendo l'app la pila riparte da zero.
- **Operazione:** le righe registrate a meno di 0,4 s l'una dall'altra sono una sola operazione; ogni "Annulla" ne disfa una, quindi si può ripetere risalendo le ultime (fino a 5000 righe di registro).
- **Interfaccia:** dopo una modifica (0,6 s di calma) compare "Modifica salvata" con "Annulla"; su desktop Ctrl+Z fa lo stesso (dentro un campo di testo vale l'annulla del testo).
- **Esclusi:** sincronizzazione, ricorrenti automatiche, dati d'esempio; operazioni oltre 400 righe (importazioni) non si annullano e svuotano il registro. Annullando, le modifiche si sincronizzano come qualsiasi altra.
- **Limite:** non annulla il cambio di budget aperto o le impostazioni fuori dal database.

## 32. Rinominare e nascondere categorie, chiudere conti
- **Rinomina:** il nome si cambia dalla finestra della categoria (tocco sulla riga nel Budget). Lo storico segue perché punta all'id.
- **Nascondere:** pulsante "Nascondi categoria" nella stessa finestra. Solo con disponibile zero nel mese mostrato e senza ricorrenti che la usano; altrimenti un avviso spiega cosa fare. Nascosta: fuori dal Budget e da tutte le scelte, ma transazioni, assegnazioni e sforamenti restano e contano in "Da assegnare" come prima. Si ripristina da "Categorie nascoste (N)", sotto il Budget. Modificando una transazione vecchia la sua categoria nascosta resta scelta.
- **Chiudere un conto:** "Chiudi conto" nella finestra di modifica del conto. Con saldo zero basta confermare; altrimenti si sceglie un conto aperto e il saldo passa con un trasferimento "Chiusura conto" (da lui, o a lui se il saldo è negativo). Non si chiude un conto usato da ricorrenti o collegato a una banca (si scollega prima, da Banche); un conto già chiuso non riceve movimenti (11 dicembre 2026).
- **Chiuso:** sparisce da barra, totale e scelte (nuove transazioni, report); resta nel patrimonio. Lo storico si vede da "Conti chiusi (N)" (barra su desktop, elenco Conti su telefono), dove si può anche riaprire: torna in fondo all'ordine. Si riapre anche dal registro del conto chiuso: pulsante "Riapri conto" (desktop) o icona del lucchetto aperto (telefono), oltre che da "Modifica conto". L'elenco è per data di chiusura, il più recente in alto (colonna `chiusoIl`, salvata alla chiusura e tolta alla riapertura); i conti chiusi senza data (chiusi prima, o importati chiusi) stanno in fondo, nell'ordine dei conti. Modificando una transazione vecchia il suo conto chiuso resta scelto.
- **Annulla e sincronizzazione:** sono solo modifiche alle colonne `nascosta` e `chiuso` più, per la chiusura, un trasferimento: un'unica operazione annullabile, sincronizzata come le altre.

## 33. Backup automatico

**Scelta (25 novembre 2026, richiesta del proprietario):**

- **Quando:** all'apertura di un budget e al ritorno in primo piano, una volta al giorno, prima della sincronizzazione. Si tengono gli ultimi 14 giorni.
- **Dove:** nella cartella dei dati dell'app, `backup/<file del budget>/aaaa-mm-gg.sqlite`, fatti con `VACUUM INTO` (copia coerente anche a database aperto). Eliminando un budget si eliminano anche i suoi backup.
- **Ripristino:** "I miei budget → menu del budget → Apri un backup" apre la copia come un budget nuovo, "Nome (backup del gg/mm/aaaa)", accanto agli altri: il budget di partenza non cambia, e quello vecchio si elimina a mano se non serve più. La copia non è sincronizzata (registro e impostazioni della sincronizzazione svuotati), così non si mescola con il budget nella cartella condivisa.

## 34. Esportazione in Excel

**Scelta (25 novembre 2026, richiesta del proprietario):**

- **Dove:** pulsante "Esporta in Excel" nel Report (accanto al periodo su desktop, nella barra in alto sul telefono). Si sceglie dove salvare il file, "DuckySaving - <budget> - aaaa-mm.xlsx".
- **Contenuto:** tre fogli. "Transazioni": tutte, di tutti i conti, dalla più recente, con data, conto, beneficiario, categoria (come nel registro), nota, uscita, entrata e riconciliata. "Budget <mese>": per categoria visibile assegnato, speso e disponibile del mese mostrato, poi i totali e "Da assegnare". "Entrate e uscite": la tabella della scheda omonima per il periodo delle schede mese per mese, con i filtri del Report.
- **Numeri veri:** importi e date sono celle numeriche (formato con due decimali e data), scritte nel file dai centesimi come testo decimale, senza virgola mobile. Il modello da compilare dell'importazione resta invece tutto testo.

## 35. Beneficiari nel modulo, Esc, periodo a scelta

**Scelta (26 novembre 2026, richiesta del proprietario):**

- **Autocompletamento:** scrivendo il beneficiario compaiono fino a 8 nomi già usati (prima quelli che cominciano con il testo, poi quelli che lo contengono, dal più usato), con l'ultima categoria sotto il nome. Nomi uniti come nei filtri (maiuscole e spazi ai lati non contano); trasferimenti e saldi iniziali esclusi.
- **Categoria proposta:** scegliendo un nome dall'elenco, la categoria diventa quella dell'ultima transazione con quel beneficiario che ne ha una (se è ancora visibile). Scrivendo per intero un nome noto, la categoria si propone solo se non è già scelta.
- **Esc** chiude il modulo della transazione senza salvare (su desktop è una finestra); con l'elenco dei nomi aperto, il primo Esc chiude l'elenco.
- **Rinominare un beneficiario:** modificando una transazione, se il nome cambia e altre transazioni hanno il vecchio nome, si sceglie "Solo questa transazione" o "Tutte (N)". "Tutte" rinomina anche le ricorrenti con quel beneficiario.
- **Registro:** i trasferimenti tra conti hanno un'icona ⇄ accanto al beneficiario.
- **Patrimonio:** il calcolo partiva già dal primo giorno del periodo (la variazione del primo mese è rispetto alla fine del mese prima), ma il grafico mostrava solo i punti di fine mese. Ora la linea parte dal bordo sinistro con il patrimonio al primo giorno, che compare anche in alto ("a inizio …") e in fondo a "Mese per mese".
- **Periodo "Mesi a scelta…":** nel menu del periodo del Report si scelgono primo e ultimo mese; l'ultimo diventa il mese mostrato, come per gli altri periodi. Un pulsante accanto al menu cambia i mesi. Se le frecce portano il mese prima dell'inizio scelto, il periodo è il solo mese mostrato.

## 36. Firma di release Android e prima release

- **Keystore fuori dal repository:** `~/.duckysaving-firma/duckysaving-release.jks` (alias `duckysaving`, RSA 4096, validità 10000 giorni) con la password in `~/.duckysaving-firma/key.properties`. Una copia di `key.properties` sta in `android/key.properties`, ignorata da git come `*.jks` e `*.keystore`. Senza questo keystore non si possono pubblicare aggiornamenti installabili sopra l'APK esistente: va tenuto un backup fuori dal PC.
- **Build senza keystore:** `android/app/build.gradle.kts` usa la firma di release solo se `android/key.properties` esiste; altrimenti la release si firma con le chiavi di debug, e la build di debug non cambia.
- **Versione:** si parte da `0.1.0` (`pubspec.yaml`), tag `v0.1.0`; ogni release alza la versione e il numero di build (es. `0.1.1+2`, tag `v0.1.1`). La release su GitHub porta l'APK firmato e il bundle Linux compresso; Windows si compila solo su Windows (voce 1). Dalla 0.1.2 gli stessi file vanno anche nella release pubblica `duckysaving-v<versione>` di `bashbbq.github.io` (voce 30, `RELEASE.md`).

## 37. Dropbox diretto su Android

- **Stessa cartella dei computer:** l'app Dropbox del proprietario ha accesso "Full Dropbox" (non "cartella dell'app"), così il telefono legge `Dropbox/DuckySaving` come Windows e Linux. Il formato dei file è identico: `CartellaDropbox` implementa `CartellaSinc` e il registro non cambia.
- **OAuth2 con PKCE, senza segreti:** la chiave dell'app (pubblica, `chiaveAppPredefinita` in `lib/dati/dropbox.dart`) è già nella schermata e si può sostituire con quella di un'altra app; nessun segreto nel repository. Finché l'app Dropbox è in sviluppo si collega solo chi il proprietario abilita (max 50). Nessun indirizzo di ritorno: Dropbox mostra un codice che si incolla nell'app, così non servono schemi personalizzati nel manifest. Permessi: `files.metadata.read`, `files.content.read`, `files.content.write`; token di rinnovo (`token_access_type=offline`).
- **Dove si salva:** chiave e token di rinnovo nel portachiavi di sistema (voce 56), fuori dai budget (non finiscono nei backup né nel registro). Un solo collegamento per telefono, valido per tutti i budget.
- **Nel budget** la cartella si salva come `dropbox:/DuckySaving` (`sinc_info.cartella`); un percorso normale resta una cartella del disco.
- **Scambi di rete:** Dropbox non sa aggiungere in coda, quindi si riscrive il file del proprio registro (un solo scrittore per file, nessun conflitto). Le revisioni (`rev`) evitano di riscaricare i registri degli altri se non sono cambiati e di rileggere il proprio. Giri automatici ogni minuto (30 secondi su desktop). Token scaduto: si rinnova da solo; limiti di frequenza (429): si riprova.
- **Fuori:** il Wi‑Fi locale.

## 38. Budget protetti da password

**Scelta (26 novembre 2026, richiesta del proprietario: una password per ogni budget):**

- **Facoltativa e per budget.** Si mette, cambia e toglie dal menu del budget aperto in "I miei budget". La password si chiede all'avvio (schermata di sblocco, da cui si può aprire anche un altro budget) e passando a quel budget. Minimo 8 caratteri.
- **Chiave dei dati casuale (256 bit) avvolta dalla password.** Dalla password, con **Argon2id** (64 MiB, 3 passaggi per le protezioni nuove, 2 per quelle scritte prima del 1° dicembre 2026; i parametri sono salvati in ogni protezione; sale casuale di 16 byte, in un isolate a parte) si ricava una chiave che cifra la chiave dei dati con **AES-256-GCM**. Il risultato sta in `<file del budget>.chiave` accanto al database e in `budget.json` della cartella condivisa. La password non si salva mai; una password sbagliata non supera il controllo di GCM. Nessun recupero: se si dimentica, i dati sono persi (lo dicono la guida e il pulsante "Password dimenticata?").
- **Sottochiavi con HKDF-SHA256** dalla chiave dei dati: una per il database, una per i file della cartella, una per la firma della protezione.
- **Database:** **SQLite3MultipleCiphers** (ChaCha20-Poly1305) al posto di SQLite, scelto con `hooks: user_defines: sqlite3: source: sqlite3mc` in `pubspec.yaml`; legge normalmente i budget non cifrati. Si cifra e decifra sul posto con `PRAGMA rekey` (giornale `DELETE`: in WAL non si può). Un'interruzione a metà si sistema all'apertura guardando l'intestazione del file: in chiaro inizia con `SQLite format 3`. I backup con `VACUUM INTO` restano cifrati con la stessa chiave.
- **Cambio della password:** si cifra di nuovo solo la chiave dei dati (sale nuovo), quindi database, backup e registri restano come sono. Nella cartella condivisa vince la protezione con `modificata` più recente, ma solo se la sua firma (HMAC-SHA256 con la chiave dei dati) è valida: chi può scrivere nella cartella senza conoscere la chiave non può sostituirla.
- **Cartella condivisa:** ogni riga di ogni file è cifrata a sé con AES-256-GCM (`dsc1:` + base64 di nonce, testo e codice), con budget e nome del file come dati autenticati; così il registro si scrive ancora in coda e una riga incompleta ferma la lettura come prima. `budget.json` tiene in chiaro solo id e protezione; nome e resto sono cifrati.
- **Mettere o togliere la password a un budget già condiviso** fa ricominciare la condivisione con un id nuovo (registro rifatto da tutte le righe) e toglie i file vecchi dalla cartella, lasciando un `budget.json` con `sostituito: true`: gli altri dispositivi si fermano con un avviso e il budget si riapre da "Apri un budget condiviso". Scartata la riscrittura sul posto: ogni registro ha un solo scrittore, e i registri degli altri dispositivi resterebbero in chiaro.
- **Backup:** mettendo o togliendo la password si eliminano i backup di prima (in chiaro, o non più apribili) e se ne fa subito uno nuovo. "Apri un backup" di un budget protetto chiede la password, se il budget non è quello aperto.
- **Importi:** invariati, sempre interi in centesimi; la cifratura lavora sotto, sul file e sulle righe di testo.
- **Interruzioni e corse (22 dicembre 2026):** dopo il `rekey` di `proteggi` si riscrive il file della protezione (un'altra chiamata di `protetto()` poteva averlo cancellato mentre il database era ancora in chiaro). `_sistemaProtezione` non tocca i file della chiave finché esiste un `<file>.sqlite-journal` non vuoto: SQLite deve prima annullare il rekey interrotto. Provato uccidendo il processo: per `proteggi` il budget si riapre senza password (400000 righe); per `togliPassword` interrotto con la prima pagina già in chiaro SQLite non riesce a ripristinare nemmeno con la chiave (file «non è un database»): per questo dal 23 dicembre 2026 `togliPassword` tiene accanto al database una copia ancora cifrata (`.sqlite-cifrato`, `VACUUM INTO`) finché la decifratura non è finita. `ArchivioBudget.apri` la rimette al posto del database solo se il journal non è vuoto, la prima pagina è in chiaro e nessun'altra finestra lo sta usando; anche questa ripresa si può interrompere (`.sqlite-ripristino`). Con la prima pagina ancora cifrata SQLite si ripara da sé. Serve spazio libero pari al budget. Test in `test/dati/protezione_interrotta_test.dart`.

## 39. Riempi il budget

- Menu nel riquadro "Da assegnare" (al posto dell'icona dell'orologio di quel riquadro; gruppi e categorie tengono l'orologio). Vale per il mese mostrato e per le categorie visibili; sostituisce l'assegnato di quel mese, dopo un'anteprima, in una sola operazione annullabile. Le categorie che non cambiano non si toccano.
- Spesa = spesa netta del mese per categoria, senza trasferimenti tra conti del budget; i rimborsi oltre la spesa contano zero. Medie: si divide sempre per 3 o per 12 (un mese senza spese vale zero) e si arrotonda al centesimo più vicino, metà verso l'importo più grande.
- "Spese ricorrenti": somma, per categoria, di tutte le scadenze del mese delle uscite ricorrenti (anche già inserite); le entrate, i trasferimenti e le ricorrenti a importo variabile (zero) non contano.
- "Disponibile a zero": assegnato = assegnato − disponibile; può essere negativo se la categoria riporta denaro (il denaro torna in "Da assegnare").

## 40. Dopo la voce 39 (27 novembre 2026)

- **Ctrl+Z** ascolta la tastiera in tutta l'app (non serve un campo a fuoco): nei campi di testo annulla la scrittura, con una finestra aperta non fa nulla.
- **Frecce dei mesi** ferme: il titolo ha la larghezza del periodo più lungo, anche con 2 o 3 mesi affiancati.
- **Sincronizzazione:** il nome del budget si riscrive subito nella cartella quando cambia; "Quale budget?" mostra l'ultimo aggiornamento (non per i protetti, file cifrati).
- **Report, flussi:** schermo intero ruotato in verticale con zoom a due dita (niente zoom di pagina); condivisione di sistema su Android (`share_plus`), PNG su desktop.
- **Speso:** transazioni dalla più recente; a parità di data prima l'ultima inserita.
- **Totalissimo:** somma di tutti i conti aperti, in e fuori budget; compare solo se esistono conti fuori budget.

## 41. Collegamento alle banche (ING, Webank, Enable Banking)

**Scelta (30 novembre 2026), piano in `BANCHE.md`:**

- **Segreti nel portachiavi** (`flutter_secure_storage`): Application ID, chiave `.pem` (importata da file) e, per ogni conto collegato, sessione e `uid`.  I valori si salvano in base64: su Linux il plugin rompe il suo JSON con un valore su più righe e l'app si chiude alla lettura. Mai nel budget, nel repository né nei log. Application ID e chiave `.pem` non lasciano mai il portachiavi; le sessioni vanno anche nella cartella condivisa solo con l'opzione della voce 74.
- **JWT RS256** firmato in locale (`pointycastle`), valido un'ora. Chiave PKCS#8 o PKCS#1.
- **Ritorno dalla banca** con la pagina `https://bashbbq.github.io/duckysaving/callback`: si incolla il codice (o l'indirizzo intero); l'app controlla lo `state`.
- **Tabella `collegamenti_banca`** (schema 10) nel budget, senza segreti: chiave = `identification_hash` del conto (stabile tra un consenso e l'altro; l'`uid` cambia a ogni sessione), conto dell'app, banca, descrizione, scadenza del consenso, ultimo scarico. Si sincronizza; su un altro dispositivo la sessione arriva dalla cartella condivisa solo con l'opzione della voce 74, altrimenti serve "Rinnova".
- **Colonna `transazioni.id_esterno`:** `entry_reference`, altrimenti un hash di data, importo, causale e numero d'ordine. `entry_reference` è unico solo per conto: il confronto si fa sul conto collegato.
- **Doppioni:** stesso id = già scaricato; solo movimenti `BOOK`. Importi con `centesimiDaNumero`, segno da `credit_debit_indicator`.
- **Abbinamento con le spese scritte a mano (30 novembre 2026):** contro le transazioni del conto non ancora legate alla banca, compreso il lato del conto di un trasferimento (niente saldi iniziali), stesso importo in centesimi. Un movimento non si abbina a più voci la cui somma torna: una ricorrente con importo diverso (es. 16 + 36 contro 72) resta separata e va corretta a mano. Stessa data: abbinata. Entro 5 giorni: abbinata se è l'unica candidata e non è candidata di altri movimenti dello stesso scarico; altrimenti il movimento va nella tabella `movimenti_da_abbinare` (schema 11, fuori dal budget) e nella lista "Da abbinare", dove si sceglie "Stesso movimento" o "Nuovo". L'abbinata riceve l'id della banca e tiene data, categoria e note dell'utente; nel registro ha l'icona della banca ("Confermata dalla banca", come le scaricate).
- **Pulizia dei doppioni già importati:** "Cerca doppioni" propone le coppie transazione della banca + transazione a mano (stesso conto e importo, entro 5 giorni, le più vicine prima); la voce a mano può essere un lato di trasferimento, che resta senza categoria; per le coppie scelte resta quella a mano, che prende l'id della banca e solo i campi che le mancano; l'altra si elimina. Al massimo 190 coppie per volta, così l'operazione resta annullabile (Annulla modifica o Ctrl+Z). Una transazione abbinata in passato non si distingue da una scaricata: per questo ogni coppia si conferma.
- **Beneficiario breve:** dalle descrizioni di ING (`pulisciBeneficiario`): nome dopo «presso» per le carte, creditore dopo «Creditor id.» per gli SDD, nome dopo «a favore di»/«Ordinante», «Giroconto automatico» senza numero; tutto maiuscolo diventa con le iniziali. Il testo intero va nella nota. Vale solo per i movimenti nuovi: quelli già salvati non si riscrivono.
- **Categoria:** regola (`regole_beneficiario`, testo contenuto in beneficiario o causale, vince il più lungo), poi ultima categoria del beneficiario, altrimenti nessuna ("Da categorizzare", solo uscite). Le entrate restano senza categoria.
- **Scarico:** a richiesta ("Aggiorna dalla banca"); prima volta 90 giorni, poi dall'ultimo scarico meno 5 giorni. **Data di partenza** (schema 12, `collegamenti_banca.data_inizio` e `inizio_scelto`): prima del primo scarico di ogni conto si chiede "Tutto" o "Dal gg/mm/aaaa"; si cambia dal menu del conto ("Data di partenza…"), e allora lo scarico riparte da lì. I movimenti prima della data non si importano. Lo scarico automatico all'apertura è rimandato.
- **Più banche (30 novembre 2026):** "Collega banca" chiede la banca tra ING, Webank, N26 e HYPE (nomi dell'elenco `/aspsps` per l'Italia). Un consenso per banca: i conti della stessa banca condividono la sessione, che si chiude solo quando si scollega l'ultimo conto che la usa. Ogni conto bancario va in un conto dell'app.
- **Bonifici tra conti propri:** dopo ogni scarico, un'uscita su un conto collegato e un'entrata dello stesso importo su un altro conto collegato, entro 3 giorni, con almeno una delle due appena scaricata, diventano un trasferimento (stesso `trasferimentoId`, senza categoria). Solo se la coppia è senza alternative; altrimenti restano come sono.
- **Beneficiario breve, Webank:** oltre alle regole di ING, nome dopo «C/O» o «Esercente» (senza «Carta …», «ore …», «del …»), dopo «Creditore», «Benef.» e «Ord.». Regole scritte senza movimenti veri di Webank: da correggere al primo scarico.
- **Errori nella schermata Banche:** in una finestra che resta aperta finché si chiude, con testo selezionabile e «Copia», e nel terminale (`debugPrint`, senza chiavi né token). Anche il riepilogo dello scarico, se un conto ha avuto problemi. I messaggi di esito restano brevi.
- **Codice:** `lib/core/movimenti_banca.dart`, `lib/banche/enable_banking.dart`, `lib/banche/portachiavi.dart`, `lib/ui/banche/schermata_banche.dart`.
- **Id stabile del movimento (deciso il 22, fatto il 23 dicembre 2026).** `transaction_id` può cambiare tra uno scarico e l'altro (BANCHE), quindi non è un id stabile. L'id è `entry_reference`, altrimenti l'hash di data, importo e causale con contatore; il ripiego su `transaction_id` è tolto. Transizione: `MovimentoBanca` porta anche il `transaction_id` (`idTransazione`), e un movimento il cui `transaction_id` è già salvato come `id_esterno` (anche nello storico) conta come già scaricato. Rischio noto: un dispositivo con la versione vecchia, davanti a un movimento salvato con l'hash, lo riscarica e crea un doppione; prima di scaricare vanno aggiornati tutti i dispositivi.
- **Beneficiario scelto a mano (deciso il 22, fatto il 23 dicembre 2026).** `_accorciaBeneficiari` è eliminata, senza cambiare schema né fare migrazioni: riscriveva «Bar presso Stazione» in «Stazione» a ogni scarico, perché non distingue un nome scritto a mano da uno lungo della banca. I movimenti nuovi arrivano già accorciati (`pulisciBeneficiario`); restano com'erano solo quelli scaricati prima dell'accorciamento e mai più riscaricati (problema piccolo, non vale una migrazione).

## 42. Banche: dispositivo, pagina di ritorno, N26 e HYPE (30 novembre 2026)

- **Collegamento per dispositivo:** Application ID e chiave `.pem` stanno solo nel portachiavi del dispositivo, mai nel budget né su Dropbox: su un altro dispositivo si importano di nuovo. Le sessioni stanno nel portachiavi e, con l'opzione «Condividi la sessione tra i miei dispositivi» (voce 74), anche nella cartella condivisa; senza l'opzione su un altro dispositivo si usa "Rinnova".
- **Repository pubblico `bashbbq.github.io`:** ospita la pagina di ritorno `/duckysaving/callback`, statica, che mostra `code` e `state` senza inviarli né salvarli; dal 30 novembre 2026 anche `duckysaving/versione.json` e le release pubbliche con i file da scaricare (voce 30). Niente altro va in quel repository.
- **N26 e HYPE:** i primi tentativi davano 0 conti con la sessione `AUTHORIZED`; il 30 novembre, sistemato il consenso, funzionano come ING e Webank. Beneficiari presi da `creditor`/`debtor` o dalla causale, come per le altre banche; regole di accorciamento specifiche solo se servono dopo i primi scarichi veri.
- **Android:** collegamento non supportato fino al 18 dicembre 2026; da allora abilitato per la prova (voce 75).

## 43. Banche: conti fuori budget e «Da abbinare» (30 novembre 2026)

- **Conti fuori budget collegabili:** nella scelta del conto al collegamento e in «Cambia conto dell'app…» (menu ⋮ del conto collegato) compaiono tutti i conti aperti, quelli fuori budget con «(fuori budget)». Cambiando conto, le transazioni già scaricate restano dove sono e il prossimo scarico chiede di nuovo la data di partenza.
- **Movimenti fuori budget:** senza categoria (le regole non si applicano), fuori da «Da categorizzare», nessun effetto su Assegnato/Disponibile. Abbinamento alle spese scritte a mano, «Da abbinare» e «Cerca doppioni» funzionano come per gli altri conti.
- **Bonifico tra un conto nel budget e uno fuori:** diventa un trasferimento come gli altri; la metà nel budget tiene la categoria (conta come spesa o entrata, voce sui trasferimenti fuori budget) e, se non ne ha, va in «Da categorizzare». Tra due conti nel budget o due fuori, nessuna metà ha categoria.
- **«Da abbinare»:** ogni voce mostra il movimento della banca (data, beneficiario, importo, conto, testo della banca) e sotto le spese candidate (data, beneficiario, categoria, nota, importo, giorni di differenza), ognuna con «Abbina a questa»; «Nuovo movimento» lo aggiunge com'è. È evidenziata come «Più probabile» la candidata con una parola in comune col testo della banca, poi la più vicina per data.

## 45. Storico dei movimenti scaricati (1° dicembre 2026)

- **Tabella `storico_banca`** (schema 13): una riga per movimento scaricato (conto + id della banca), con banca, data, importo, beneficiario, testo della banca, esito e transazione legata. Non ha vincoli verso conti e transazioni: una transazione eliminata dopo lo scarico appare come «Transazione eliminata».
- **Esiti:** abbinato a mano, abbinato a ricorrente (la transazione ha `ricorrenzaId`), nuova transazione, da abbinare, ignorato. Si aggiornano allo scarico, in «Da abbinare» e in «Cerca doppioni».
- **Ignora:** in «Da abbinare» lascia il movimento fuori dal registro; non torna con gli scarichi successivi. Dallo storico si ripristina (torna in «Da abbinare», o nuovo se non ci sono candidate).
- **Ciò che è nello storico non torna (11 dicembre 2026):** anche una transazione eliminata o spostata su un altro conto non viene ricreata dagli scarichi successivi; se serve, si riscrive a mano.
- **Solo euro (11 dicembre 2026):** i movimenti in un'altra valuta non si importano e lo scarico lo segnala.
- **Migrazione:** i movimenti già nel registro diventano «Già nel registro» (non si sa se erano nuovi o abbinati), o «abbinato a ricorrente» se la transazione viene da una ricorrente; quelli in attesa restano «da abbinare».

## 44. Cartelle condivise col nome del budget (30 novembre 2026)

- **Nome:** la sottocartella di un budget condiviso diventa `<id>_<nome>` (es. `1111aaaa-…_prova_generale`): minuscole, accenti tolti, ogni altro carattere come `_`, al massimo 40 caratteri; senza caratteri utili resta solo l'id. Codice in `lib/dati/cartelle_budget.dart`.
- **L'id resta l'identificativo:** la cartella si trova dal prefisso UUID, mai dal nome. Se per lo stesso id ci sono due cartelle, vince quella con `budget.json`, poi quella col nome.
- **Rinomina solo con tutti i dispositivi aggiornati:** ogni dispositivo scrive `"cartelle": 1` nel suo `<dispositivo>.json`; la cartella si rinomina solo se tutti i `<dispositivo>.json` lo hanno. Un'app vecchia cercherebbe la cartella col solo id, la ricreerebbe e il budget si dividerebbe. Un dispositivo vecchio mai aggiornato tiene la cartella col solo id.
- **Quando:** alla fine di ogni scrittura nella cartella; anche una rinomina del budget rinomina la cartella. La rinomina è un'unica operazione (rename sul disco, `move_v2` su Dropbox), senza sovrascrivere: se fallisce (file in uso su Windows, rete) si riprova al giro dopo. Un dispositivo che scrive nella cartella vecchia durante la rinomina riscrive il suo registro al giro dopo (dimensione diversa da quella attesa).
- **Budget protetti:** la cartella resta col solo id, perché il nome finirebbe in chiaro.
- **Fuori:** i file locali (`duckysaving-<id>.sqlite`, `backup/…`) non cambiano nome: sono file aperti dall'app e il nome è già nell'indice.

## 46. Movimenti della banca: dicitura in nota e riconciliate (1° dicembre 2026)

- **Riconciliata:** una transazione legata a un movimento della banca (nuova, abbinata allo scarico, in «Da abbinare» o con «Cerca doppioni») è riconciliata: la banca ne conferma importo e data. Coerente con la voce «Riconciliazione semplice»: riconciliata vuol dire che corrisponde alla banca. Le spese a mano non abbinate restano da riconciliare.
- **Dicitura in nota:** per le nuove il testo della banca va nella nota (come prima). Per le abbinate la nota scritta a mano resta e in coda si aggiunge la causale della banca (o, se manca, il suo beneficiario) dopo « · »; non si aggiunge se è già nella nota o uguale al beneficiario (`notaConDicitura`).
- **Migrazione (schema 14):** le transazioni con id della banca diventano riconciliate; quelle abbinate nello storico ricevono la dicitura in nota con le stesse regole.

## 47. Finestra ricordata su desktop (1° dicembre 2026)

- **Nel codice nativo dei runner**, senza pacchetti: `window_manager` 0.7 compila una libreria C++ anche per Android, troppo per questa funzione.
- **Linux:** `~/.config/duckysaving/finestra.ini` (grandezza, tutto schermo, posizione). Su Wayland la posizione la decide il compositor: si ricordano solo grandezza e tutto schermo. Si salva alla chiusura della finestra.
- **Windows:** `WINDOWPLACEMENT` nel registro, `HKCU\Software\DuckySaving\Finestra`, salvato alla chiusura.
- **Schermo staccato:** se il punto salvato non cade su uno schermo collegato, la finestra si apre dove la mette il sistema, con la grandezza salvata (Linux) o predefinita (Windows).

## 48. Ricorrenti in pausa e categorie da nascondere (1° dicembre 2026)

- **Pausa:** colonna `ricorrenze.in_pausa` (schema 15). In pausa una ricorrente non prepara scadenze e non conta in «Previste fino a fine mese» né in «Riempi il budget» con le ricorrenti. Alla ripresa le volte cadute prima di oggi si saltano (non entrano nel registro); quella di oggi sì.
- **Nascondere una categoria:** la bloccano solo le ricorrenti attive (né in pausa né concluse). L'avviso dice «Ci sono N ricorrenti attive» e «Vedi ricorrenti» apre l'elenco della categoria.
- **Nome della ricorrente:** non c'è un campo apposta; il nome è il titolo già usato (beneficiario, o «Trasferimento a …»). La ricerca guarda titolo, beneficiario, categoria e nota.
- **Totale al mese:** somma delle attive riportate al mese in centesimi interi (annuale 120 € = 10 €, settimanale × 52 / 12, ogni due anni / 24), arrotondata al centesimo; le entrate lo riducono.

## 49. Migrazioni dello schema (1° dicembre 2026)

- **Schemi storici:** `test/dati/schemi/vN.sql` è lo schema reale di ogni versione (tabelle e indici, senza annulla). A ogni nuova versione si aggiunge `vN.sql` con lo schema di un database nuovo e si alza `versioneCorrente` in `test/dati/migrazioni_test.dart`; il test lo ricorda.
- **Il test:** da ogni versione, con conto, gruppo, categoria, assegnazione, transazioni e ricorrente, si arriva alla corrente con dati intatti e colonne, chiavi e predefiniti uguali a un database nuovo.
- **Ripetibili:** ogni passo si deve poter rifare (migrazione interrotta). Colonne solo con la funzione `aggiungi` di `onUpgrade`, che le aggiunge se mancano; tabelle con `createTable` (già `IF NOT EXISTS`).

## 50. Scarico banche solo manuale (2 dicembre 2026)

- Niente scarico automatico all'apertura dell'app: alcune banche consentono solo poche operazioni al giorno. Resta il tasto manuale.

## 51. Prestazioni, ordinamento e tasto banche (2 dicembre 2026)

- **Registro pigro:** le liste di transazioni (telefono ed elenco desktop) e i dettagli delle spese costruiscono solo le righe visibili.
- **`Osserva`:** raggruppa le modifiche ravvicinate (attesa 80 ms, massimo 1 s) in una sola ricarica.
- **Indici e SQL (schema 16):** indici su transazioni e assegnazioni; calendario e spese di una categoria filtrano in SQL, i beneficiari si contano con `GROUP BY`. Misura: `test/prestazioni/benchmark_test.dart`.
- **Ordinamento dei dettagli:** «Data» o «Importo» con l'intestazione comune `ordine_spese.dart`; secondo tocco inverte, «Importo» parte dalla spesa più alta.
- **Tasto banche:** un tocco aggiorna tutte le banche (`AggiornatoreBanche`, condiviso con la schermata Banche), solo con banche collegate; resta manuale (voce 50).

## 52. Rinomina ed elimina gruppi (3 dicembre 2026)

**Scelta:** nel Budget il menu del gruppo (⋮) ha «Rinomina gruppo» (nome non vuoto, `rinominaGruppo`) ed «Elimina gruppo» (`eliminaGruppo`). Se il gruppo ha movimenti, si sceglie una categoria visibile di un altro gruppo: transazioni, ricorrenze e regole per beneficiario passano a lei, le assegnazioni si sommano mese per mese a quelle già presenti. Tutto in una transazione del database, importi in centesimi; poi si eliminano categorie e gruppo. Un gruppo senza movimenti si elimina senza destinazione. Le scadenze in attesa seguono la ricorrenza.

**Motivo:** le chiavi esterne non hanno ON DELETE, quindi senza spostamento resterebbero riferimenti orfani. «Da assegnare» non è una categoria (le uscite senza categoria sarebbero ambigue), perciò la destinazione è sempre una categoria. Non c'è eliminazione di singole categorie (si nascondono, voce 48).

## 53. Ricorrenti e movimenti già scaricati (3 dicembre 2026)

Quando una ricorrente crea una transazione (automatica o confermata), cerca sul conto una transazione già scaricata dalla banca, non legata a ricorrenti né a trasferimenti, con lo stesso importo in centesimi e data entro 5 giorni (stessa regola di `confrontaMovimenti`, `scaricataPerRicorrenza`). Se la trova la lega alla ricorrente (`ricorrenzaId`; categoria della ricorrente solo se manca) e non crea la riga. Non vale per importi a zero. Restano fuori i movimenti in "Da abbinare".

**Trasferimenti e movimenti in anticipo (24 dicembre 2026):**

- Un trasferimento ricorrente si lega al bonifico già arrivato se le due metà sono unite in un trasferimento sugli stessi due conti, con lo stesso importo. Con una sola metà scaricata no: potrebbe essere una spesa qualunque dello stesso importo. Se così nasce un doppione, lo trova «Cerca doppioni».
- Il collegamento non aspetta la scadenza: dopo lo scarico e all'apertura dell'app `legaRicorrentiArrivate` guarda le volte da confermare e quelle dei prossimi 5 giorni. Se il movimento c'è già, la volta è fatta: esce dall'elenco o la serie passa alla successiva, e in «Movimenti scaricati» l'esito diventa «Abbinato a ricorrente». Prima, fino alla scadenza, la previsione (voce 81) contava due volte la stessa uscita.

## 54. Uscite senza categoria evidenziate (3 dicembre 2026)

**Scelta:** nel riquadro «Come si arriva a Da assegnare» le uscite senza categoria stanno su una riga a parte, «Spese senza categoria (N)» con l'importo negativo, in arancio scuro con icona di avviso; «Entrate di <mese>» mostra solo le entrate. Toccando la riga si apre il registro di tutti i conti con il filtro «Senza categoria · <mese>» (uscite senza categoria che contano in quel mese, trasferimenti esclusi). Il filtro è un chip nel registro (`soloSenzaCategoria` in `StatoApp`), spegnibile; nel registro le uscite senza categoria hanno icona di avviso e testo arancio in tabella e in elenco, con etichetta a voce «Uscita senza categoria».

**Motivo:** `entrateMese` è la somma con segno dei movimenti senza categoria, quindi diventava negativa e incomprensibile. Il calcolo di Da assegnare non cambia: `entrateSole + usciteSenzaCategoria = entrateMese`.

**Semplificazioni:** il filtro riguarda solo le uscite (le entrate senza categoria sono il normale «Da assegnare»); non c'è un filtro per categoria in generale; il filtro resta finché l'app è aperta.

## 55. Firma di release e backup di Android (4 dicembre 2026)

- **Firma:** senza `android/key.properties` la build di release fallisce; `-PaccettaFirmaDebug=true` serve solo per prove. L'APK si controlla con `apksigner` prima di caricarlo (`RELEASE.md`).
- **Backup automatico:** il collegamento a Dropbox, i segreti e (nel backup in cloud) i budget sono esclusi. Nel passaggio diretto a un telefono nuovo (Android 12+) i budget si copiano; fino ad Android 11 le regole sono uniche, quindi i budget non si copiano. Per recuperarli: sincronizzazione o esportazione.

## 56. Token di Dropbox e limiti dei file .xlsx (4 dicembre 2026)

- **Token:** nel portachiavi (`ArchivioDropbox`); se non risponde, in `dropbox.json` con permessi 600 (su Windows i permessi della cartella utente). Il vecchio file si sposta alla prima lettura e si cancella solo dopo aver riletto il valore dal portachiavi.
- **.xlsx:** massimo 100 MB di file, 200 MB decompressi, 2000 voci (`LimitiXlsx`), controllati sull'indice dell'archivio prima di aprirlo e di nuovo durante la lettura.

## 57. Eliminazione dalla cartella condivisa e storico della migrazione 13 (4 dicembre 2026)

- **Eliminazione:** opzione non selezionata nella conferma, solo se il budget è condiviso. Prima la cartella, poi il dispositivo: se la cartella non risponde il budget resta. Nella sottocartella resta un `budget.json` senza dati (`sostituito` ed `eliminato`): togliendo tutto, gli altri dispositivi la ricreerebbero dalla loro copia. Il segno si scrive per primo, così un'interruzione si completa ripetendo. Le versioni precedenti dell'app si fermano con il messaggio del budget sostituito.
- **Sugli altri dispositivi (8 dicembre 2026):** la copia locale resta; l'avviso nel Budget e in Sincronizzazione ha «Elimina da questo dispositivo», con conferma. Si apre un altro budget (meglio senza password) o, se era l'unico, uno nuovo vuoto.
- **Budget protetti:** non aperti, non si sa se sono condivisi: l'opzione c'è sempre e chiede la password.
- **Migrazione 13:** lo storico ricostruito ha id derivato (UUID v5) da conto e id della banca e salta i movimenti già presenti. Non si svuota la tabella: conterrebbe anche esiti scritti dall'app, non ricostruibili.

## 58. Budget sul telefono: nome e disponibile (5 dicembre 2026)

- **Scelta:** nel Budget su Android il tocco sul nome della categoria apre le sue spese del mese (`mostraSpeseCategoria`); il tocco sul disponibile apre la modifica della categoria (`mostraAzioniCategoria`). Prima tutta la riga apriva la modifica, e lo speso non si vedeva dal telefono. Su desktop nulla cambia.

## 59. Schermo protetto e blocco automatico (5 dicembre 2026)

- **Solo per i budget con password, solo Android.** Nessun interruttore: si attiva da solo con la password.
- **Schermo protetto:** `FLAG_SECURE` su `MainActivity` (canale `io.github.bashbbq.duckysaving/schermo`, servizio `SchermoProtetto` con versione finta per i test). Attivo mentre è aperto un budget protetto; si toglie passando a uno senza password, togliendo la password o chiudendo l'app. Anteprima nelle app recenti e screenshot restano neri.
- **Blocco automatico:** se l'app resta in background 5 minuti o più (`attesaBlocco`), al ritorno in primo piano si chiede di nuovo la password in una finestra che copre tutto e non si può annullare. Il budget non si chiude: sotto resta com'è. Il valore è fisso, non c'è un'impostazione. I budget senza password non cambiano.

## 60. Transazioni divise tra più categorie (5 dicembre 2026)

- **Dati:** tabella `parti_transazione` (transazione, categoria, importo in centesimi, nota), schema 17. Una transazione è divisa se ha parti: categoria nulla, almeno due parti, nessuna a zero, stesso segno del totale, somma uguale al totale. Non si dividono trasferimenti, saldi iniziali e conti fuori budget; una divisa non vale per il "mese prossimo". Parti positive (rimborsi) vanno nelle loro categorie, non in "Da assegnare".
- **Lettura unica:** Budget, Report, andamento, beneficiari, calendario, elenchi per categoria ed esportazioni leggono le categorie da `importiPerCategoria` (`ripartisci` in `core/budget.dart`). La categoria nulla di una divisa non è mai "Da assegnare" né "Senza categoria". Se le parti non tornano (modifiche concorrenti), la differenza resta senza categoria, così totale dei conti = disponibili + "Da assegnare".
- **Registro:** una transazione divisa resta una riga, con categoria «Divisa: …»; filtrando per categoria conta solo la sua quota (`RigaRegistro.importo`). Nelle esportazioni c'è una riga per parte.
- **Modifica:** la divisione resta se importo e categoria non cambiano; cambiare l'importo richiede le parti nuove; dare una categoria o farne un trasferimento la toglie. Le parti si eliminano con la transazione (chiave esterna a cascata, controllo rimandato per l'Annulla).
- **Sincronizzazione:** i trigger coprono la tabella nuova anche a sincronizzazione spenta; le parti di una transazione eliminata altrove si cancellano; dopo l'aggiornamento allo schema 17 si rileggono le parti che la versione di prima aveva saltato; i riassunti scritti con uno schema più vecchio non si usano.
- **Limite:** le fasi 2 (modulo, registro, Annulla) e 3 (divisione da «Movimenti scaricati», controllo della somma dopo la sincronizzazione) si rilasciano insieme.

## 61. Interfaccia delle transazioni divise (5 dicembre 2026)

- **Modulo:** parti con importo senza segno (vale il tipo, uscita o entrata); per salvare la somma deve essere uguale al totale; una divisa non ha «Ripeti». La nota di una parte si conserva ma non si modifica.
- **Divisioni che non tornano:** nessuna riparazione automatica (non si può sapere quali parti siano quelle giuste). `divisioniDaControllare` le calcola dal database e Budget e Transazioni mostrano un avviso con l'elenco; si sistemano riaprendole.
- **Banche:** da «Movimenti scaricati» si divide la transazione collegata; movimento e abbinamento non cambiano. I movimenti ancora «Da abbinare» si dividono dopo la scelta.

## 62. Android: Banche in «Altro» e filtro «Senza categoria» (5 dicembre 2026)

- **Banche:** la voce «Banche» in «Altro» non compariva su Android; dal 18 dicembre 2026 compare (voce 75).
- **Filtro «Senza categoria» in «Movimenti scaricati»:** stessa regola della voce 54, per le uscite collegate a una transazione senza categoria; i trasferimenti restano esclusi. Il filtro non cambia i conti.

## 63. Confronto del saldo della banca (6 dicembre 2026)

- **Saldo:** dopo lo scarico si legge `GET /accounts/{uid}/balances` (contabile o disponibile) e si confronta con il saldo del conto collegato in DuckySaving, in centesimi (`lib/core/saldo_banca.dart`).
- **Dove sta (aggiornato il 28 dicembre 2026, schema 21):** il saldo sta nel budget, colonna `saldi` di `collegamenti_banca` (JSON di `SaldiBanca`, con data e ora dello scarico), e si sincronizza come ogni campo (vince l’ultimo che scrive). Ogni scarico lo riscrive; la schermata Banche mostra «letto il giorno/mese alle ora» e, se ha più di un giorno, invita ad aggiornare. Se la colonna è vuota si ripiega sul vecchio saldo del portachiavi (chiave `enablebanking.saldo.<collegamento>`), così nessuno perde quello già letto. Un dispositivo con schema vecchio rifiuta il budget nuovo come per ogni migrazione (voce 49).
- **Differenza:** si mostra in «Banche» senza correggere nulla in automatico.
- **Contabile e disponibile:** se il saldo contabile non torna ma il disponibile sì (risparmi impegnati, come in HYPE), si confronta il disponibile e il testo lo dice.
- **N26:** non fornisce il saldo tramite Enable Banking: il confronto non compare.
- **In attesa di addebito (7 dicembre 2026):** le transazioni del conto non legate alla banca né riconciliate, degli ultimi 15 giorni o future, che spiegano la differenza si mostrano come «In attesa di addebito» (o «accredito») in blu, non come avviso; l'eventuale resto resta «Differenza».
- **Conti di accantonamento (9 dicembre 2026):** se sulla banca un portafoglio di accantonamento sta dentro lo stesso conto (HYPE e «Bombardini 2027»), in DuckySaving è un conto a parte e il confronto segnava la sua cifra come differenza. Menu del conto collegato → «Conti di accantonamento…»: si segnano i conti dell'app da sommare. Il confronto usa conto collegato + conti segnati e lo dice («Compresi gli accantonamenti: …»). La scelta (29 dicembre 2026, schema 22) sta nel budget, colonna `accantonati` di `collegamenti_banca` (JSON con gli id dei conti), e si sincronizza; se la colonna è vuota si ripiega sul vecchio elenco del portachiavi, che si riscrive nel budget al primo salvataggio.
- **Colori (7 dicembre 2026):** verde se i saldi coincidono, blu per ciò che è in attesa; in rosso consenso scaduto o in scadenza, chiave mancante e «Problema con la banca».

## 64. Dati in arrivo all'apertura (7 dicembre 2026)

- **Causa degli importi vecchi:** il budget locale si mostrava subito, mentre il primo giro di sincronizzazione (dopo il backup del giorno) arrivava dopo.
- **All'apertura**, solo per i budget sincronizzati, il Budget mostra righe grigie senza importi (e la barra laterale una rotella al posto dei saldi) finché il giro non finisce.
- **Limite di 10 secondi:** poi si mostrano i dati salvati con un avviso, perché l'app deve funzionare senza rete. Se il giro fallisce, l'avviso dice che sono i dati del dispositivo.
- **Ritorno in primo piano:** sul telefono gli importi restano visibili, con una barra di avanzamento sottile, per non interrompere l'uso.

## 65. Nuovo anno da questo budget (8 dicembre 2026)

- **Dove:** menu del budget aperto in «I miei budget». Crea un budget nuovo e lo apre sul mese di partenza; quello vecchio non cambia.
- **Partenza:** un mese a scelta (di partenza gennaio dell'anno dopo). **Mese modello:** a scelta; di partenza nessuno, così va solo il riporto e «Da assegnare» resta quello del budget vecchio (un modello impegna anche lo stipendio non ancora arrivato).
- **Si copiano:** conti aperti, gruppi, categorie (anche nascoste), obiettivi non scaduti né raggiunti, ricorrenti ancora attive dalla partenza (comprese quelle in pausa) e regole per beneficiario. **No:** transazioni, scadenze da confermare, banche collegate, condivisione.
- **Saldi:** saldo iniziale (voce 16) alla data di partenza, pari alle transazioni fino al giorno prima.
- **Assegnato:** solo nel mese di partenza, come nel mese modello; non nei mesi dopo, perché si assegna il denaro che c'è. Le categorie nascoste non ricevono l'importo del modello.
- **Riporto** (attivo di partenza): il disponibile accumulato si somma all'assegnato del mese di partenza. Di conseguenza «Come il mese scorso» nel mese dopo copierebbe anche il riporto.
- **Password:** un budget protetto dà un budget protetto con la stessa password.

## 66. Budget condiviso già sul dispositivo (8 dicembre 2026)

- **«Apri un budget condiviso»** non crea copie: se sul dispositivo c'è già un budget con lo stesso id di sincronizzazione, apre quello (riattivando la sincronizzazione nella cartella scelta, se era spenta). Tra più copie vince quella aperta.
- **Nome della sottocartella:** quello condiviso (in `budget.json`), non il nome locale del budget, che può essere «Casa (2)».

## 67. Cartella eliminata: doppioni e ricondivisione (8 dicembre 2026)

- Se un altro budget del dispositivo usa la stessa cartella condivisa, eliminando non si offre «Elimina anche dalla cartella condivisa». I budget protetti non aperti non si possono controllare.
- L'avviso del budget eliminato altrove ha «Condividi di nuovo»: riparte con un id nuovo e tutti i dati locali.

## 68. Sfogliare le cartelle di Dropbox (8 dicembre 2026)

- **Dove:** «Sfoglia Dropbox» accanto al campo del percorso, in Sincronizzazione e in «Apri un budget condiviso» (Android). Il percorso si può sempre scrivere a mano.
- **Evidenza:** una cartella è segnata se ha sottocartelle col nome di un id di budget (vale anche per il segnaposto di un budget eliminato). Si controllano una alla volta le prime 60 dell'elenco, un solo livello sotto.
- **Permessi:** l'app Dropbox predefinita ha accesso "Full Dropbox" (voce 37), quindi si vede tutto. Con una chiave propria di tipo "App folder" si vedrebbe solo la cartella dell'app, che i computer tengono in `Dropbox/Apps/<nome app>`.

## 69. Soldi di partenza nel Report (8 dicembre 2026)

- **Patrimonio:** i saldi iniziali (voce 16) non sono una variazione. Quelli del primo mese del periodo stanno in «a inizio …»; quelli dei conti aggiunti nei mesi dopo hanno un numero a parte, «saldi iniziali di conti aggiunti».
- **Dove vanno i soldi, Assegnato:** il confronto è con le entrate più i soldi già disponibili, così il resto è il «Da assegnare» del Budget nell'ultimo mese del periodo. Se i soldi già disponibili sono zero, la schermata è quella di sempre.
- **Invariati:** Speso (resta il confronto con le sole entrate), i report con un filtro (i soldi già disponibili non si dividono per conto, categoria o beneficiario), Beneficiari, Andamento ed Entrate e uscite (già escludono i saldi iniziali).

## 70. «Transazioni» mostra tutti i conti (9 dicembre 2026)

- **Scelta:** il pulsante «Transazioni» apre il registro di tutti i conti per il mese scelto (`registroPerMese` in `StatoApp`), con menu «Filtra per conto» e «Tutti i mesi». Il conto singolo resta dalla barra laterale e da Conti.
- **Telefono:** il filtro per conto c'è solo nel registro di tutti i conti (da Conti, «Totale»).

## 71. Movimenti in sospeso in banca (9 dicembre 2026)

- **Scelta:** i movimenti `PDNG` e `HOLD` non si importano (importo e identificativo possono cambiare), ma «Banche» li elenca sotto il conto come «In sospeso in banca» con importo e nome. HYPE li manda senza data.
- **Dove stanno:** solo sul dispositivo (portachiavi), come i saldi; si aggiornano a ogni scarico riuscito.

## 72. Ricorrente con importo preso dalla banca (14 dicembre 2026)

- **Scelta:** colonna `importo_da_banca` sulle ricorrenti (schema 19, `v19.sql`), valida solo con importo variabile (zero) e non per i trasferimenti. Interruttore «Importo = quello della banca» nel modulo, sotto «Importo variabile»; in elenco «importo dalla banca».
- **Generazione:** non entra mai da sola né come promemoria a zero (a prescindere da «Inserisci da sola»): la volta è una scadenza da confermare. Se un movimento già scaricato (stesso conto, stesso segno, senza ricorrente, entro 5 giorni dalla scadenza, il più vicino) c'è già, la transazione si lega alla ricorrente e tiene il suo importo.
- **Scarico:** un movimento «nuovo» con stesso conto e segno entro 5 giorni da una scadenza in attesa, o dalla prossima non ancora preparata (che si prepara in quel momento), diventa la transazione della ricorrente: importo, data e testo della banca, categoria e nota della ricorrente, riconciliata; esito «Abbinato a ricorrente», niente «Nuova transazione senza categoria». Gli abbinamenti a transazioni a mano e i dubbi hanno la precedenza.
- **Limite noto:** si guardano solo conto, segno e data; per un'uscita variabile un altro pagamento vicino alla scadenza potrebbe essere scelto al posto della bolletta.
- **Sincronizzazione:** il campo viaggia come ogni colonna (voce 47); le app non aggiornate lo ignorano e trattano la ricorrente come variabile da confermare.

## 73. Aspetti selezionabili (16 dicembre 2026)

- **Scelta:** quattro aspetti (Classico predefinito, Paperella, Notte, Nebbia) con stile, navigazione e disposizione di Budget e Transazioni propri; funzioni e dati identici, il Classico resta com’era. Guida e README mostrano solo il Classico.
- **Come:** ogni aspetto è una `Palette` in `lib/ui/tema.dart`, con i colori indicati per ruolo; le schermate leggono `Colori.x`. Al cambio si ricostruisce e ridipinge tutto, senza perdere lo stato. La scelta sta in `aspetto.json`, fuori dai budget.
- **Disposizione:** la decide `Palette.disposizione` (classica, alta = Nebbia, icone = Notte, carte = Paperella). I riquadri di Notte valgono con un solo mese a schermo.
- **Regola:** nelle schermate niente colori scritti a mano; un colore nuovo è un ruolo in `Palette`, con la sua coppia in `test/ui/aspetto_test.dart`.

## Indirizzo di ritorno personalizzabile (17 dicembre 2026)

- **Perché:** chi ospita da sé la pagina di ritorno non dipende dal sito del progetto.
- **Come:** `SegretiBanca.indirizzoRitorno()` (portachiavi, mai nel budget né nella sincronizzazione); predefinito `indirizzoRitorno`; solo https; `avviaAutorizzazione(redirect:)` lo usa in `POST /auth`. Il modello della pagina è `docs/modello-callback/callback.html`. Sessioni e sincronizzazione banche invariate.

## 74. Sessione della banca condivisa tra i dispositivi (17 dicembre 2026)

- **Perché:** un nuovo consenso (N26, HYPE, Webank…) su un dispositivo invalida quello degli altri.
- **Opzione «Condividi la sessione tra i miei dispositivi»** in «Banche»: spenta di default, per budget (vale per tutti i suoi dispositivi); serve la sincronizzazione con una cartella. Si accende con una finestra di avviso e un «Ho capito» esplicito; si spegne quando si vuole, dopo una conferma, e cancella tutti i file `.banca` e il marcatore. Avviso nella conferma: spegnendo si cancellano i file, ma Dropbox può tenere le versioni precedenti per un po'; se la cartella è stata esposta, si revoca il consenso alla banca.
- **Dove:** nella cartella del budget, `condivisione.banca` (marcatore) e un file `<dispositivo>.banca` per dispositivo, scritto solo da lui (niente conflitti). Per conto (`identification_hash`): `sessione`, `uid`, `banca`, `scadenza`, `creata`. Non entrano nel database né nei backup.
- **Cifratura:** budget con password, file cifrato con la chiave dei dati (`CartellaCifrata`). Budget senza password: file **in chiaro**, con avviso più duro e conferma «Ho capito: la sessione sarà scritta in chiaro». Cambiare la protezione del budget crea un budget nuovo nella cartella e ritira i vecchi file: l'opzione si riaccende a mano.
- **Quale sessione:** per ogni conto vince la `creata` più recente non scaduta; se è più nuova di quella del portachiavi la si copia lì (`SessioneCondivisa.adotta`, prima di ogni scarico). Rinnovo e collegamento pubblicano subito la propria; scollegare toglie il conto dal proprio file.
- **REVOKED_SESSION:** si rilegge la cartella e, se c'è una sessione più nuova, si riprova una volta; solo se manca o fallisce di nuovo si propone «Rinnova».
- **Limiti:** nessun errore di cartella blocca le banche (senza rete vale la sessione locale). Application ID e chiave `.pem` restano solo nel portachiavi. Codice: `lib/banche/sessione_condivisa.dart`.

## 75. Banche su Android, in prova (18 dicembre 2026)

- **Scelta:** tolti i blocchi Android a «Banche» in «Altro», al tasto di aggiornamento e all'avviso dei consensi. Le voci 42 e 62 restano per la storia.
- **Come funziona:** stesso flusso del desktop: credenziali nel Keystore (`flutter_secure_storage`), `.pem` scelto con il selettore di file, collegamento nel browser e codice incollato dalla pagina di ritorno. Nessun permesso nuovo.
- **Stato:** non provato su un telefono vero; l'APK di prova passa dal proprietario prima del merge in `main`.

## 76. Date come giorni di calendario, schema 20 (18 dicembre 2026)

- **Perché:** le date erano salvate come mezzanotte con il fuso del dispositivo (`2027-01-01T00:00:00.000 +01:00`); lette in un fuso più a ovest scalavano al giorno, al mese o all'anno prima (punto 2 di `AUDIT.md`).
- **Giorni:** le colonne-giorno sono testo `AAAA-MM-GG`, senza ora né fuso: `transazioni.data`, `ricorrenze.inizio` e `fine`, `scadenze_in_attesa.data`, `movimenti_da_abbinare.data`, `storico_banca.data`, `collegamenti_banca.data_inizio`. `ConvertitoreGiorno` (`lib/dati/giorno.dart`) scrive il giorno e legge le prime 10 lettere, quindi accetta anche il formato vecchio; restituisce `DateTime(a, m, g)` locale. Elenco unico: `DatabaseDuckySaving.colonneGiorno`.
- **Istanti invariati:** `conti.chiuso_il`, `collegamenti_banca.scadenza_consenso` e `ultimo_scarico`, `storico_banca.scaricato_il` restano date con ora e fuso.
- **Confronti:** sono di testo, solo `>=` dal primo giorno (`dalGiorno`) e `<` dal giorno dopo l'ultimo (`primaDelGiorno`): così anche le righe vecchie, che hanno l'ora dopo il giorno, cadono dal lato giusto. Niente `<=`, `=` o funzioni di data di SQLite sulle colonne-giorno. In Dart i giorni si contano con `DateTime(a, m, g ± n)`, non con `Duration`.
- **Migrazione 20:** `UPDATE … SET c = substr(c, 1, 10) WHERE length(c) > 10` su ogni colonna-giorno, in una transazione, con i trigger della sincronizzazione fermi (`applica` in `sinc_info`, come `_applica`): ogni dispositivo converte da sé e nulla entra in `sinc_registro`. Si può rifare. Prima, una copia del file in `backup/<file>/prima-dello-schema-20.sqlite`, verificata (`quick_check`, versione, righe) prima di toccare i dati; se la verifica fallisce la migrazione si ferma e il database resta alla versione 19. Un budget protetto migra dopo lo sblocco e la copia resta cifrata con la stessa chiave.
- **Sincronizzazione:** i trigger scrivono `AAAA-MM-GG`. Righe nel formato vecchio (registri e riassunti di prima dello schema 20, dispositivi non aggiornati) si normalizzano alle prime 10 lettere in `_applicaUna`: riga intera, modifica di un campo e modifiche riapplicate dopo l'`INSERT`. Il registro tiene il testo com'è arrivato. `_schemaMinimoRiassunto` resta 17.
- **Dispositivi non aggiornati:** leggono `2027-01-01` come mezzanotte UTC, senza errori e con lo stesso giorno; fuori dal fuso italiano possono ancora sbagliare come prima. Vanno aggiornati tutti.
- **Test:** `test/dati/date_giorni_test.dart`, `migrazione_giorni_test.dart`, `sincronizzazione_giorni_test.dart`, da lanciare anche con `TZ=America/New_York` e `TZ=Asia/Tokyo`.


## 77. Un budget di una versione più recente non si apre (18 dicembre 2026)

- **Perché:** Drift chiama `onUpgrade` anche quando `user_version` del file è più alta di `schemaVersion`, e scrive la nuova `user_version` (quella vecchia) dopo la migrazione: una versione vecchia dell'app apriva il file di una più nuova e lo riportava indietro. Con lo schema 20 il rischio è concreto (le colonne-giorno, voce 76).
- **Dove:** nell'`onUpgrade` di `DatabaseDuckySaving` (`if (da > a) throw BudgetDaVersionePiuNuova(da, a)`). Provato: Drift scrive `user_version` solo dopo `beforeOpen`, quindi l'eccezione lascia il file identico (hash uguale, test in `test/dati/versione_piu_nuova_test.dart`; senza la riga i test falliscono). Scelto al posto del `setup` di `NativeDatabase` perché vale per ogni apertura (anche i test e le copie di lavoro) senza ripeterlo, e funziona uguale con la chiave: con la chiave sbagliata SQLite fallisce prima (`file is not a database`), con quella giusta si legge la versione.
- **Errore:** `BudgetDaVersionePiuNuova(versioneDelFile, versioneDelProgramma)`; il testo è `budgetDaVersionePiuNuova` in `app_it.arb` e `app_en.arb`, tradotto con `testo(l)`. Non si propone di aprirlo comunque.
- **Apertura vera:** `ArchivioBudget.apriConChiave` fa una lettura subito (`SELECT 1`) e chiude il database se fallisce: prima Drift apriva il file solo alla prima lettura, e un budget che non si apriva dava una schermata piena di errori di lettura.
- **Punti:** avvio (`main.dart`: se l'ultimo budget non si apre, `SbloccoAvvio` mostra l'errore e lascia scegliere un altro budget, anche per un errore qualunque, non solo per la versione); sblocco all'avvio con password giusta (errore della versione, non «password errata»); «I miei budget» (resta aperto il budget di prima, errore in fondo all'elenco); «Apri un backup» (nessun budget creato, file del backup intatto); ripristino di una copia (la copia di sicurezza appena fatta si toglie, nulla cambia); eliminazione del budget aperto (salta i budget troppo nuovi). Un budget condiviso si scarica in un file nuovo, quindi non può essere più nuovo; se è il budget locale collegato a essere troppo nuovo, `riprendiCondiviso` lo salta come ogni budget che non si apre.
- **Limite:** protegge dalle versioni future; la 0.1.28 e le precedenti non hanno il controllo.

## 78. Il registro su Dropbox cresce per sempre (19 dicembre 2026; B e poi A il 23 dicembre)

**Scelta del proprietario: anche A, fatta il 23 dicembre 2026.** Il registro è a segmenti:

- **Nomi:** il primo resta `<dispositivo>.jsonl`; superati 256 KB (`RegistroSinc.sogliaSegmento`, circa 550 modifiche) quello dopo è `<dispositivo>.<n>.jsonl`, dove n è il numero dell'ultima modifica dei file prima. I file chiusi non cambiano più. Un registro già lungo si chiude alla prima modifica dopo l'aggiornamento: nessuna conversione.
- **Chi scrive** tiene gli inizi dei segmenti in `sinc_info.segmenti`. Il file nuovo si scrive prima di segnarlo: se l'app si ferma in mezzo, al giro dopo si riscrive con lo stesso nome. Un segmento chiuso che manca dalla cartella si riscrive alla prima modifica; di uno chiuso ma alterato non ci si accorge.
- **Chi legge** tiene in `sinc_letti` un numero per file, quindi un segmento arrivato in ritardo si legge comunque; quelli chiusi e già letti non si scaricano più, nemmeno al riavvio. Finché ne manca uno il dispositivo non scrive il riassunto, che lo darebbe per letto.
- **Versioni vecchie:** leggono i segmenti come altri dispositivi, senza perdere nulla; dopo l'aggiornamento riprendono da dove erano. Conviene comunque aggiornare tutti i dispositivi.
- **Misura**, KB per una modifica nel caso peggiore (segmento quasi pieno; in media circa la metà): chi scrive passa da 826 a 240 a 1 anno, da 4.063 a 240 a 5 anni, da 8.118 a 241 a 10 anni; chi legge circa 1.
- **I segmenti vecchi non si cancellano** dopo un riassunto: non rallentano più nulla, e a un dispositivo rimasto indietro mancherebbero modifiche.

**Prima, B:** `ConnessioneDropbox.scaricaCoda` chiede con `Range` i byte dopo quelli già noti, ripartendo 1 KB prima: se quel KB non coincide, o la risposta non è un 206 valido (200, 416), vale il file intero. Solo per i `.jsonl` già letti da quando l'app è aperta: la prima lettura resta intera. Sulla misura chi legge passa da 8.118 KB a circa 1 KB per modifica a 10 anni. `Range` risulta dalla documentazione di Dropbox (un solo intervallo, risposta 206) e dal suo SDK Java, ed è **provato con un Dropbox vero** il 23 dicembre 2026: 206 con la sola coda (circa 1 KB su 79), 416 se il file si è accorciato, `dropbox-api-result` presente anche nel 206. Se un giorno non funzionasse, l'app scarica il file intero, al più con una richiesta in più. Sul desktop con la cartella locale non cambia nulla.

Sotto, l'analisi del 19 dicembre (misure di prima di A e B).

- **Problema:** Dropbox non sa aggiungere in coda. `CartellaDropbox.aggiungi` ricarica il file intero (`<dispositivo>.jsonl`) a ogni invio, e gli altri dispositivi lo riscaricano intero a ogni cambio di `rev` (`RegistroSinc.ricevi` → `leggi`). Il file non si accorcia mai: `scriviRiassunto` serve solo ai dispositivi nuovi.
- **Misura** (`test/prestazioni/dropbox_registro_test.dart`, Dropbox finto in memoria con conteggio dei byte; 5 movimenti al giorno, un record di registro per movimento, ~455 byte l'uno; kilobyte per **una** modifica fatta dopo N anni di storia):

  | Anni | Movimenti | Registro | Riassunto | A carica | B scarica |
  |---|---|---|---|---|---|
  | 0 | 1 | 18 | 0 | 18 | 18 |
  | 1 | 1.826 | 826 | 0 | 826 | 826 |
  | 2 | 3.651 | 1.635 | 1.791 | 1.635 | 1.635 |
  | 5 | 9.126 | 4.063 | 4.448 | 4.063 | 4.063 |
  | 10 | 18.251 | 8.118 | 8.886 | 8.118 | 8.118 |

  Il costo per modifica è lineare nella storia, e chi scrive paga quanto chi legge. Con 5 modifiche al giorno, dopo 5 anni sono ~20 MB al giorno caricati da chi scrive e ~20 MB scaricati da ogni altro dispositivo; sul telefono in rete mobile pesa. È una stima su dati sintetici: il file reale dipende da quante colonne si modificano (una modifica di campo pesa meno di una riga intera) e dall'uso reale.
- **Il riassunto non accorcia nulla in questo caso:** tiene l'ultima modifica di ogni campo, quindi per movimenti mai ritoccati è grande quanto il registro (8,9 MB contro 8,1 MB a 10 anni). Si riscrive ogni 2000 record e costa un altro caricamento intero. Il solo «scrivi il riassunto e riparti con un file nuovo» è dunque utile solo se il riassunto resta fuori dal giro di ogni modifica (lo scaricano solo i dispositivi nuovi, come oggi).
- **Proposta A (consigliata): registro a segmenti.** Superata una soglia (per esempio 500 record, ~230 KB) il dispositivo chiude il segmento e ne apre uno nuovo `<dispositivo>.<k>.jsonl` (k crescente). I segmenti chiusi non cambiano più: gli altri li leggono una volta sola e li ricordano (`sinc_letti` con il numero dell'ultimo record per dispositivo, già presente). A ogni modifica si carica e si scarica solo il segmento aperto: al massimo ~230 KB, a qualunque età del budget. Il riassunto resta per i dispositivi nuovi, e potrebbe permettere di cancellare i segmenti vecchi (passo successivo, da decidere a parte).
- **Proposta B (passo intermedio, nessun cambio di formato): lettura a pezzi.** Chi legge scarica solo i byte nuovi (intestazione `Range` di `files/download`, se Dropbox la accetta: **da verificare con una prova vera**) partendo dal punto già letto, e riscarica tutto se la dimensione cala o il file non è più un prolungamento. Chi scrive continua a caricare il file intero. Dimezza il traffico totale e non tocca i formati; il caricamento di chi scrive resta lineare.
- **Compatibilità con 0.1.28 e precedenti** (letto nel codice della 0.1.28: `ricevi` prende ogni file che finisce con `.jsonl` e ricava il dispositivo dal **nome del file**, non dalle righe):
  1. Con A i segmenti `<dispositivo>.<k>.jsonl` sono per una versione vecchia «dispositivi» diversi (`<dispositivo>.<k>`): le righe si applicano lo stesso (l'unione è per ora, non per dispositivo) e nulla si rompe, ma `sinc_registro` e `sinc_letti` si riempiono di pseudo-dispositivi, e il vettore del riassunto ha chiavi strane. Se invece i segmenti avessero un'estensione diversa, la versione vecchia non li vedrebbe e **smetterebbe di ricevere in silenzio**: da evitare.
  2. Un dispositivo che ha letto solo il file vecchio (il primo, `<dispositivo>.jsonl`) e non vede i segmenti nuovi (Dropbox non ancora sincronizzato) resta indietro finché non arrivano: stesso comportamento di oggi per un file in arrivo, si rimette in pari al giro dopo. Un dispositivo appena collegato parte dal riassunto e poi legge i segmenti dal vettore.
  3. Un dispositivo che torna indietro di versione dopo aver scritto segmenti rilegge i propri segmenti come fossero di un altro (righe già note, applicate di nuovo senza danno, solo `sinc_registro` più grande).
  4. Con B nessun problema di compatibilità: il formato non cambia.
- **Rischi:** rotazione interrotta a metà (si chiude il segmento k ma il k+1 non è ancora scritto: va scritto prima il nuovo, poi si smette di aggiungere al vecchio); un segmento chiuso modificato per errore (si controlla con la dimensione già salvata in `inviate_byte`); budget protetti (i nomi cifrati dei file segmento passano da `CartellaCifrata`, da provare); `.riassunto` non va rotto. Servono test con due dispositivi su cartella finta, con un dispositivo «vecchio» simulato (il codice di oggi senza la lettura dei segmenti).
- **Chiede al proprietario:** 1) fare A, B oppure prima B e poi A; 2) soglia dei segmenti; 3) accettare i pseudo-dispositivi sui dispositivi non aggiornati, oppure aspettare che siano aggiornati tutti prima di usare i segmenti (come per lo schema 20); 4) se serve cancellare i segmenti vecchi dopo un riassunto.

## 79. Dividere `lib/dati/database.dart` (19 dicembre 2026, fatto il 23 dicembre)

**Fatto** (punto 10 di `AUDIT.md`), un solo commit di spostamento. Differenze dalla proposta: `migration` resta nella classe (un'estensione non può sovrascrivere), in `database_migrazioni.dart` ci sono solo i passi dello schema 20; i membri statici privati sono diventati funzioni private della libreria; chi chiama i metodi deve importare `database.dart` (sette file corretti). Un metodo nuovo va nell'estensione della sua sezione; un membro statico pubblico nella classe, da chiamare con `DatabaseDuckySaving.`. `sincronizzazione.dart` non è diviso.

Sotto, la proposta del 19 dicembre.

- **Com'è:** 4905 righe, 132 metodi pubblici in una sola classe `DatabaseDuckySaving` (righe 779–4880), dopo 355 righe di tabelle e 375 di tipi e classi di dati. Tutti i metodi sono già raggruppati per titoli: migrazioni (791–1035), «Creazione» (1035–1492, 457 righe), «Transazioni divise» (1492–2187, 695), «Transazioni ricorrenti» (2187–2916, 729), «Letture» (2916–3719, 803), «Banche» (3720–4880, 1160). 113 file importano `database.dart`; 16 commit negli ultimi 14 giorni l'hanno toccato.
- **Proposta:** `part` + `extension` sullo stesso tipo, così nulla cambia per chi chiama (`db.metodo()` resta uguale) e i membri privati (`_regoleBudget`, `_uuid`, …) restano visibili perché la libreria è una sola:
  1. `database.dart` tiene la classe, le tabelle in `@DriftDatabase`, `schemaVersion`, `migration`, i membri privati condivisi e i `part`.
  2. `database_tabelle.dart` (le 13 classi `Table` e gli enum): ~355 righe.
  3. `database_tipi.dart` (eccezioni, `RigaRegistro`, `Dati*`, `SaldoConto`): ~375 righe.
  4. `database_migrazioni.dart`: ~245 righe.
  5. `database_scritture.dart` (creazione e modifica), `database_divise.dart`, `database_ricorrenti.dart`, `database_letture.dart`, `database_banche.dart`: ognuno `part of 'database.dart'` con `extension … on DatabaseDuckySaving`.
- **File toccati:** 1 modificato (`database.dart`, ridotto a ~400 righe), 8 nuovi, `database.g.dart` rigenerato con `dart run build_runner build` (le tabelle non cambiano, ma il file è versionato); i 113 file che importano `database.dart` **non cambiano**. Test: nessuno da riscrivere; la prova è `tool/verifica.sh` verde e lo stesso elenco di membri prima e dopo (`flutter analyze` con lo stesso numero di simboli; `git diff --color-moved` sul solo spostamento).
- **Limiti:** un metodo di un'`extension` non si può sovrascrivere né chiamare con `super` (oggi nessuno lo fa: da controllare con `grep`), e un metodo con lo stesso nome in due estensioni è ambiguo (il compilatore lo segnala). Drift va provato: il generatore deve leggere le tabelle dai `part`.
- **Conflitti con rami aperti:** oggi non ci sono altri rami di lavoro aperti oltre a questo; ogni ramo che tocca `database.dart` dopo lo spostamento va rifatto a mano su file diversi. Si fa quindi in una finestra senza altro lavoro, con un solo commit di puro spostamento, subito unito.
- **Chiede al proprietario:** 1) farlo o lasciarlo; 2) se sì, quando (senza rami aperti); 3) se dividere anche `sincronizzazione.dart` (1.630 righe) con lo stesso metodo.

## 80. Prestazioni rimaste: cosa si è fatto e cosa no (23 dicembre 2026)

Punti lasciati fuori dalle verifiche del 2 dicembre (P4, P6, P7) e del 4 dicembre (I2). Misure in debug sul PC Linux, 19.200 movimenti (`test/prestazioni/benchmark_test.dart`).

- **P6, fotografia mensile del Budget: non fatta, risultato ottenuto in un altro modo.** Una fotografia salvata può restare sbagliata dopo una modifica a un mese passato. `budgetDeiMesi` fa invece sommare a SQL, per mese, le spese con una categoria e legge una per una solo le righe con altre regole (senza categoria, trasferimenti, divise). Tre mesi di budget: da 105 a 16 ms (obiettivo 60). Un test su dati casuali confronta con il calcolo di prima.
- **P4, paginazione del registro: no.** Con la lista pigra (P1) lo schermo costruisce solo le righe visibili; leggere tutti i 19.200 movimenti costa 93 ms. Ricerca e totali hanno comunque bisogno di tutte le righe.
- **P7 e I2 (lo stesso punto: potare il registro delle modifiche): no.** Da 1.000 a 100.000 modifiche una scrittura resta sotto 1 ms e il Budget non cambia; un giro a vuoto passa da 3 a 6 ms. Con i segmenti (voce 78) non cresce più nemmeno il traffico. Restano lo spazio su disco (circa 60 MB a 100.000 modifiche) e il primo collegamento di un dispositivo senza riassunto (13 s): poco, contro il rischio di perdere modifiche.

## 81. Previsione del saldo (24 dicembre 2026)

- **Cosa conta:** saldo di oggi dei conti aperti nel budget, più transazioni già nel registro con data futura, scadenze da confermare e volte future delle ricorrenti non in pausa. Niente stima delle spese non programmate: sarebbe un numero inventato, e la schermata lo dice. Conti fuori budget e chiusi esclusi.
- **Importo variabile:** media delle ultime tre volte con un importo (`volteDaMediare`); senza precedenti non conta e la schermata elenca quali. Contarlo zero farebbe scattare l'avviso a chi ha lo stipendio variabile.
- **Per giorno, non per mese:** il saldo si guarda a fine giornata, così si vede un conto che scende sotto zero a metà mese e poi risale. Entrate e uscite dello stesso giorno si sommano. Una scadenza in ritardo vale come se fosse di oggi.
- **Avviso:** sotto zero vuol dire meno di 0,00. Le carte di credito sono nel totale ma non avvisano. Nel Budget l'avviso guarda fino alla fine del mese prossimo e tace per i conti già sotto zero oggi (si vedono da sé); la chiusura vale fino al prossimo avvio.
- **Dove:** sesta scheda del Report, senza mese, periodo, filtri né esportazione, perché parte sempre da oggi. Sul telefono l'avviso apre la stessa vista in una schermata a sé.
- **Voci contate:** toccando un conto si vedono i movimenti sommati, con origine (nel registro, da confermare, ricorrente) e saldo dopo ognuno; il giorno del minimo è evidenziato. Senza, una cifra inattesa non si poteva controllare.
- **Codice:** calcolo in `lib/core/previsione.dart`, lettura in `previsioneSaldo` (`database_ricorrenti.dart`). Nessuna modifica allo schema.

## 82. Sblocco con l'impronta (24 dicembre 2026)

- **Facoltativo, per budget e per telefono,** solo Android 9 (API 28) e successivi. Si attiva scrivendo la password anche a budget aperto, così chi trova il telefono sbloccato non può aggiungere la propria impronta.
- **Come funziona:** la chiave dei dati (voce 38) si cifra con AES-256-GCM usando una chiave del Keystore che richiede l'impronta a ogni uso; `BiometricPrompt` sblocca proprio quel `Cipher` (`CryptoObject`), quindi non basta aggirare un «sì» dell'interfaccia. Prima dell'impronta sul `Cipher` si chiama solo `init`: anche `updateAAD` usa la chiave e il Keystore la rifiuta. Accettata solo la biometria forte, non il PIN del telefono. Il risultato sta nelle `SharedPreferences` «impronta», già escluse dal backup.
- **Si disattiva** se cambiano le impronte del telefono, se si toglie la password o si elimina il budget. Alla lettura la chiave si controlla con la firma della protezione: se è di un'altra protezione si butta e si chiede la password. Cambiare la password non la disattiva, perché la chiave dei dati resta la stessa.
- **Password sempre possibile;** resta necessaria per togliere o cambiare la password e per eliminare un budget protetto dalla cartella condivisa.
- **Scartato `local_auth`:** dà solo un sì o un no, chiede `FlutterFragmentActivity` e aggiunge una dipendenza. Il codice è in `SbloccoImpronta.kt` e `lib/ui/impronta.dart`.

## 83. Notifiche (24 dicembre 2026)

- **Cosa:** ricorrenti da confermare (una notifica al giorno, con i nomi) e consenso di una banca, 7 giorni prima della scadenza e il giorno stesso. Alle 9. Con l'importo dalla banca la notifica arriva 5 giorni dopo la scadenza, cioè solo se la banca non ha portato il movimento.
- **Solo Android, spente di partenza,** per telefono: interruttore in Altro. Sui computer l'app chiusa non può mostrare niente e, aperta, ha già gli avvisi nel Budget.
- **Niente lavoro in background:** un budget con password non si può leggere ad app chiusa. L'app consegna al telefono i promemoria dei prossimi 60 giorni quando apre un budget, quando torna in primo piano e quando ne esce. Una volta confermata altrove (un altro dispositivo) la notifica può arrivare lo stesso, finché il telefono non riapre l'app.
- **Budget con password:** i testi non dicono nomi di ricorrenti né di banche, perché si leggono senza aprire il budget. Mai importi, in nessun caso. Il piano sta nelle `SharedPreferences` «notifiche», escluse dal backup.
- **Sveglia non esatta** (`setAndAllowWhileIdle`): può tardare di qualche minuto ma non chiede il permesso delle sveglie esatte. Si rimette dopo riavvio, aggiornamento dell'app e cambio di ora o fuso.
- **Scartato `flutter_local_notifications`:** bastano poche righe native, senza dipendenze in più. Codice in `Notifiche.kt`, `lib/ui/notifiche.dart` e `lib/core/promemoria.dart`.
