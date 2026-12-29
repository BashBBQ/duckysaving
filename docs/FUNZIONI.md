# Funzioni e schermate

[English version](en/FEATURES.md)

## Il metodo

DuckySaving segue il budget a base zero: il denaro presente nei conti viene assegnato alle categorie finché la voce "Da assegnare" arriva a zero. Ogni spesa riduce il disponibile della sua categoria; ciò che avanza resta nella categoria e passa al mese successivo.

La regola di controllo è:

> totale dei conti = somma del disponibile nelle categorie + "Da assegnare"

## Funzioni della prima versione

- **Conti:** conto corrente, deposito, contanti, carta di credito, ciascuno con il suo saldo.
- **Budget mensile:** gruppi di categorie con importo assegnato, speso e disponibile; evidenza delle categorie sforate (Speso in rosso oltre l'assegnato); "Riempi il budget" dal riquadro "Da assegnare" (DECISIONI 39); il Speso si apre sulle transazioni, dalla più recente, e toccandone una si modifica (anche dalla spesa per beneficiario nei Report); "Previste fino a fine mese" somma le uscite ricorrenti ancora da addebitare nel mese e, toccandola, apre l'elenco di quelle spese (data, beneficiario, conto, categoria, importo; totale uguale alla cifra mostrata).
- **Copri eccesso:** con «Da assegnare» negativo, l'icona accanto a «Assegna» apre la finestra con le categorie a disponibile positivo, importi suggeriti (prima quelle con più disponibile) e modificabili, «Da coprire» e «Preso» sempre visibili; conferma toglie dall'assegnato del mese e riporta l'importo in «Da assegnare». Su una categoria in rosso, tenendo premuto (o tasto destro) sul suo assegnato, «Copri sforamento» fa lo stesso aggiungendo la somma a quella categoria. Un'unica operazione annullabile; copertura parziale ammessa.
- **Calcoli nei campi importo:** in ogni campo importo si scrive anche un calcolo (`200+50`, `12,50*3`, `(100-20)/3`); nell'Assegnato `+50` e `-50` partono dal valore già scritto. Nell'Assegnato e nell'importo di una transazione Invio prima calcola, poi salva. Nel beneficiario e nella nota della transazione il primo Invio conferma (o sceglie il suggerimento) e il secondo salva. Sul telefono un tasto calcolatrice accanto al campo apre un tastierino dell'app con gli operatori (`DECISIONI.md`, voce 27).
- **Obiettivi:** importo da raggiungere, con eventuale scadenza e barra di avanzamento.
- **Gruppi di categorie:** dal menu ⋮ del gruppo nel Budget si rinomina e si elimina; eliminandolo i movimenti vanno in una categoria di un altro gruppo (DECISIONI 52). Su desktop, trascinando una categoria vicino al bordo il Budget scorre da solo. I campi importo selezionano tutto il testo quando ricevono il focus.
- **Transazioni:** uscite, entrate e trasferimenti tra conti, con beneficiario, categoria, nota e data. Nel modulo si legge «Disponibile in categoria (mese)», con il nome della categoria e del mese; «dopo la modifica», «dopo questa spesa» o «dopo questa entrata» compare solo se il valore cambia. Il registro è una lista pigra (costruisce solo le righe visibili). Nei dettagli delle spese (beneficiario nei Report, categoria nel Budget) si ordina per «Data» o «Importo»: un secondo tocco inverte, «Importo» parte dalla spesa più alta (DECISIONI 51).
- **Transazioni divise:** un'uscita o un'entrata si divide tra più categorie con il tasto accanto al menu «Categoria»: ogni parte ha categoria e importo (anche con calcoli), si aggiungono e si tolgono parti, il resto da assegnare è mostrato e si salva solo se la somma è uguale al totale. Nel registro resta una riga «Divisa» con le parti sotto; nelle spese di una categoria conta la sua parte. Si divide anche da «Movimenti scaricati» (il movimento della banca resta uno). Se dopo la sincronizzazione le parti non tornano (somma diversa, parti doppie), Budget e Transazioni mostrano un avviso con l'elenco da correggere. Non si dividono trasferimenti, saldi iniziali e conti fuori budget (`DECISIONI.md`, voci 60 e 61).
- **Riconciliazione:** distinzione tra movimenti riconciliati e da riconciliare.
- **Transazioni ricorrenti:** uscite, entrate e trasferimenti che si ripetono (da ogni settimana a ogni anno); alla scadenza entrano da soli nel registro (anche le volte dei giorni in cui l'app è rimasta chiusa) oppure, spegnendo "Inserisci da sola", l'app li propone tra quelli da confermare e, confermati, entrano nel registro. Nella schermata Ricorrenti sono divise per conto; dal registro di un conto si vedono solo le sue. Se la banca ha già scaricato il movimento (stesso importo, entro 5 giorni anche prima della scadenza, sul conto della ricorrente; per i trasferimenti, sugli stessi due conti), la ricorrente si lega a quella transazione invece di crearne un doppione (DECISIONI 53). Con l'importo variabile si può scegliere «Importo = quello della banca»: il movimento della banca (stesso conto e segno, entro 5 giorni dalla scadenza) diventa la volta della ricorrente con il suo importo reale; senza movimento resta da confermare (DECISIONI 72). Si creano dalla schermata Ricorrenti o con "Ripeti" nel modulo della nuova transazione o in "Modifica transazione" di una già registrata. Si mettono in pausa e si spostano di categoria dal menu della riga; un campo di ricerca filtra per nome, beneficiario, categoria e nota.
- **Report:** dove vanno le entrate del periodo, per gruppi e categorie (assegnato o speso; con «Assegnato» in alto si vede anche il totale speso), con la percentuale di ognuno sul totale; calendario dei giorni con il semaforo della spesa; spesa per beneficiario, andamento della spesa mese per mese, entrate e uscite in tabella e patrimonio a fine mese. L'assegnato si confronta con le entrate più i soldi già disponibili, e nel patrimonio i saldi iniziali sono la partenza, non un guadagno (DECISIONI 69). Filtri per conti, categorie e beneficiari, con ricerca nell'elenco delle categorie (anche per gruppo) e dei beneficiari. Esportazione in Excel di transazioni, Budget ed Entrate e uscite del periodo scelto. I diagrammi a flusso si aprono a schermo intero e si condividono o salvano come PNG.
- **Previsione del saldo:** scheda «Previsione» del Report con il saldo dei conti nel budget a fine mese e nei mesi dopo (3, 6 o 12), da ricorrenti, scadenze da confermare e transazioni future; conto per conto il punto più basso. Nel Budget un avviso dice quale conto va sotto zero entro la fine del mese prossimo, e quando (DECISIONI 81).
- **Sblocco con l'impronta** (Android 9+): facoltativo, per ogni budget protetto da password, dal suo menu in «I miei budget» (DECISIONI 82).
- **Notifiche** (Android): facoltative, da Altro, per le ricorrenti da confermare e i consensi bancari in scadenza (DECISIONI 83).
- **Esporta in Excel (tutto il budget):** da Altro sul telefono e dalla barra laterale su desktop, offline, nella cartella scelta: fogli Transazioni, Budget per mese (una riga per categoria e mese), Conti, Categorie, Ricorrenti e Info; importi in euro con due decimali, date aaaa-mm-gg, nessuna cella unita; periodo «Tutto» o da data a data; beneficiari e note anonimizzabili («Beneficiario N», note tolte).
- **Importazione** dai file esportati da YNAB 4 e da foglio di calcolo (`.xlsx`, CSV, foglio Google dal link): transazioni, anche dagli estratti delle banche, oppure il piano del budget (categorie con l'importo di ogni mese); c'è un modello `.xlsx` da compilare.
- **Uscite senza categoria:** nel conto «Come si arriva a Da assegnare» compaiono a parte («Spese senza categoria (N)»), toccabili per aprire il registro filtrato sul mese; il registro le segnala con icona di avviso e ha il chip «Solo senza categoria» (DECISIONI 54).
- **Gestione:** categorie rinominabili e nascondibili (ripristinabili da "Categorie nascoste"; con ricorrenti attive l'avviso «Ci sono N ricorrenti attive» porta all'elenco con il totale al mese, e quelle in pausa o concluse non impediscono di nasconderla); conti chiudibili con trasferimento del saldo; "Conti chiusi" è un elenco scorrevole, dal più recente per data di chiusura (quelli senza data in fondo), da cui si riapre un conto, e "Riapri conto" c'è anche nel registro del conto chiuso.
- **Conti fuori budget** (investimenti, prestiti, crediti): il saldo si segue, ma non toccano il budget; la riga "Totalissimo" somma tutti i conti aperti, dentro e fuori budget.
- **Più budget** sullo stesso dispositivo, ognuno con i suoi dati (per esempio quello di casa e quello di un'attività): si creano, si aprono, si rinominano e si eliminano da "I miei budget" (un budget condiviso, se lo si sceglie, anche dalla cartella condivisa: l'opzione compare solo per i budget condivisi; sugli altri dispositivi un avviso permette di eliminare la copia rimasta). Ogni giorno se ne salva un backup (ultimi 14), che si riapre come budget nuovo; se il backup del giorno fallisce, un avviso lo segnala. «Copie del budget» salva a mano una copia (resta finché non si elimina) e la ripristina sul budget aperto, dopo aver salvato lo stato attuale. Ogni budget si può proteggere con una sua password (database, backup e file condivisi cifrati). «Nuovo anno da questo budget» ne crea uno nuovo da quello aperto, senza transazioni: conti con il saldo come saldo iniziale, categorie, obiettivi ancora aperti, ricorrenti, a scelta il disponibile accumulato e l'assegnato di un mese modello (di partenza nessuno: solo riporto).
- **Annulla:** dopo ogni modifica l'avviso mostra il pulsante "Annulla" e Ctrl+Z, attivo in tutta l'app, torna indietro (DECISIONI 31); l'avviso sparisce dopo 6 secondi, Ctrl+Z resta; il registro tiene le modifiche recenti.
- **Aggiornamento:** a ogni avvio e quando torna visibile, l'app scarica il file pubblico `versione.json` e, se c'è una versione più nuova, mostra «È disponibile la versione X» con «Scarica» (apre la pagina di download) e «Più tardi» (fino al giorno dopo); senza rete non dice nulla. I download pubblici stanno nelle release di `BashBBQ/bashbbq.github.io` (dalla 0.1.2). Si spegne in Altro con «Controlla aggiornamenti» (DECISIONI 30, passi di release in `RELEASE.md`).
- **Promemoria di fine mese** nel Budget (ultimi 5 giorni): da assegnare e categorie in negativo, chiudibile per quel mese.
- **Luce di sincronizzazione** accanto al nome del budget condiviso (verde, giallo in attesa, rosso errore), che apre la schermata Sincronizzazione.
- **Sincronizzazione** con Dropbox (cartella su desktop, API su Android, dove la cartella si sceglie sfogliando Dropbox o scrivendone il percorso) o con una cartella condivisa; il nome del budget e la data dell'ultimo aggiornamento viaggiano con la cartella. La sottocartella di ogni budget porta il suo nome dopo l'id (`<id>_prova_generale`) e lo segue se il budget si rinomina, quando tutti i dispositivi hanno l'app aggiornata; i budget protetti restano col solo id. Aprendo un budget condiviso l'elenco mostra l'id accanto ai nomi uguali e, se esiste già un budget locale con lo stesso nome, un avviso precede la copia «(2)»; una finestra mostra la ricerca e poi lo scarico («Scarico il budget…»), con errore chiaro e Riprova se manca la rete. All'apertura di un budget sincronizzato righe grigie al posto degli importi finché non finisce il primo giro; dopo 10 secondi, o se fallisce, i dati salvati con un avviso (DECISIONI 64).
- **Finestra ricordata (Windows e Linux):** l'app si riapre con la posizione, la grandezza e il tutto schermo dell'ultima volta; se lo schermo non c'è più, torna nella posizione predefinita.
- **Cambio mese con lo scorrimento (layout telefono):** nel Budget, col dito, verso destra si va al mese precedente e verso sinistra al successivo, con una breve animazione; servono 80 punti, o 30 con un gesto rapido. Il trascinamento di categorie e gruppi parte dalla pressione lunga; su desktop nulla cambia.
- **Riga TOTALE** nel Budget, fissa sotto l'intestazione: somma di Assegnato, Speso e Disponibile delle categorie visibili del mese (conti esclusi).

- **Banche (ING, Webank, N26 e HYPE con Enable Banking, desktop e Android, su Android in prova):** credenziali nel portachiavi del dispositivo, opzione «Condividi la sessione tra i miei dispositivi» (spenta di default, avviso e «Ho capito»; file `.banca` cifrati o, senza password, in chiaro; voce 74), collegamento nel browser con il codice da incollare, tasto di aggiornamento sempre raggiungibile (icona accanto a DuckySaving nella barra laterale, in alto o a destra del selettore del mese nelle finestre strette; anche su Android) che aggiorna tutte le banche e mostra «Aggiornato alle HH:MM, N nuovi movimenti» (solo manuale, DECISIONI 50), scarico dei movimenti nel conto scelto (anche fuori budget, cambiabile dal menu ⋮) senza doppioni, con data di partenza ("Tutto" o da una data); le spese scritte a mano con stesso importo entro 5 giorni diventano "confermate dalla banca" (icona nel registro), i casi dubbi vanno in "Da abbinare" (movimento della banca per intero, spese candidate con categoria, nota e giorni di differenza, «Abbina a questa» e «Nuovo movimento», la più probabile evidenziata), "Cerca doppioni" unisce quelli già importati; «Ignora» lascia fuori un movimento; "Movimenti scaricati" elenca ogni movimento con conto, banca ed esito (abbinato a mano o a ricorrente, nuovo con categoria, da abbinare, ignorato), ricerca su tutto lo storico (anche «Da abbinare») per testo (beneficiario, causale, conto, banca), importo (cerca dalla prima cifra: «3» trova 3,50, 32 e 300, non 13) e intervallo di date, con le date scelte il periodo non conta; filtri per esito (anche «Senza categoria»: uscite senza categoria, trasferimenti esclusi), banca e periodo, tocco per aprire la transazione; bonifici tra conti collegati uniti in trasferimento; categoria da regole o dall'ultimo uso del beneficiario, elenco "Da categorizzare"; confronto del saldo della banca con quello del conto, dopo lo scarico (verde «I saldi coincidono.», in blu «In attesa di addebito» o «accredito», eventuale «Differenza»; N26 non fornisce il saldo, voce 63); i movimenti ancora in sospeso non si importano, ma compaiono sotto il conto come «In sospeso in banca» con importo e nome, aggiornati a ogni scarico riuscito (voce 71); avviso e "Rinnova" alla scadenza del consenso, «Da rinnovare» resta in rosso anche dopo l'aggiornamento e il riavvio, e a ogni «Aggiorna banche» una finestra «Banche da rinnovare» elenca le banche con il tasto «Rinnova»; una riga rossa anche nel Budget porta a «Banche» e si può nascondere fino al prossimo avvio; la schermata Banche ha la barra laterale sempre visibile su desktop e la freccia indietro su telefono; i conti collegati si riordinano trascinandoli per la maniglia a sinistra (ordine salvato e sincronizzato; i nuovi vanno in fondo); i conti di accantonamento (HYPE) entrano nel confronto del saldo, e una riga «Saldo disponibile» (saldo della banca meno «In sospeso in banca» meno accantonamenti) compare quando differisce dal saldo della banca; errori in una finestra con "Copia"; le transazioni nuove o abbinate da un movimento della banca sono riconciliate e nelle abbinate il testo della banca va in coda alla nota (`BANCHE.md`, `DECISIONI.md` voci 41-43, 45, 46).

## Funzioni escluse dalla prima versione

- **Indirizzo di ritorno delle banche:** in «Banche» si può usare un proprio redirect https (predefinito quello del progetto, ripristinabile), salvato sul dispositivo; modello in `docs/modello-callback/`.
- Scarico automatico all'apertura.

## Schermate

I mockup non sono nel repository.

| Schermata | Piattaforma | Contenuto |
|---|---|---|
| Budget | Desktop | Mese, "Da assegnare" con il suo conto a scomparsa (voce 26 di `DECISIONI.md`), tabella delle categorie per gruppo, obiettivi |
| Transazioni | Desktop | Il pulsante apre i movimenti di tutti i conti del mese scelto (frecce del mese, «Tutti i mesi», menu «Filtra per conto»); un conto singolo si apre dai Conti nella barra laterale. Registro con saldi riconciliato e da riconciliare, ricerca (anche per importo: «40» trova da 40,00 a 40,99, «12,5» da 12,50 a 12,59); toccando una riga si modifica la transazione |
| Importa da foglio | Desktop e Android | Origine (file, link di Google Fogli, modello da scaricare), foglio, transazioni o piano del budget, abbinamento delle colonne, conto o mese, anteprima con righe nuove, già presenti e scartate |
| Report | Desktop | Entrate, uscite, differenza; uscite per categoria (primo mockup; l'app oggi segue il modello "Budget mensile", vedi `DECISIONI.md` voce 13) |
| Ricorrenti | Desktop e Android | Volte da confermare (segnalate anche da un avviso nel Budget), elenco delle transazioni ricorrenti per conto, con frequenza e prossima data; modulo per crearle e modificarle, con l'interruttore "Inserisci da sola" (non c'era nei mockup) |
| Sincronizzazione | Desktop | Scelta del servizio e della cartella, dispositivi collegati |
| Banche | Desktop e Android (in prova) | Application ID e chiave `.pem`, conti collegati con scadenza del consenso, Aggiorna/Rinnova/Cambia conto/Scollega, "Movimenti scaricati", "Da abbinare", "Da categorizzare", regole beneficiario → categoria, "Cerca doppioni" |
| Budget | Android | Elenco delle categorie con il disponibile. Tocco sul nome: le spese del mese; tocco sul disponibile: modifica della categoria (`DECISIONI.md`, voce 58). Pulsante per aggiungere una transazione |
| Nuova transazione | Android | Importo (facoltativo: senza importo è un promemoria), tipo, beneficiario, categoria, conto, data, nota; lo stesso modulo serve per modificare; se si cambia il giorno, la transazione successiva parte da quel giorno finché l'app resta aperta |

La barra laterale del desktop mostra le sezioni, i conti con i saldi (si trascinano per riordinarli, e l'ordine vale anche per Ricorrenti) e lo stato della sincronizzazione. La versione installata, con il numero di build, è in fondo alla barra laterale; sul telefono è in Altro, sotto «Controlla aggiornamenti».

## Aspetto

Dalla voce **«Aspetto»**, accanto a «Lingua» (in Altro sul telefono), si sceglie tra **Classico** (predefinito), **Paperella** (chiaro e caldo), **Notte** (scuro, accento lime) e **Nebbia** (chiaro, accento verde acqua). Funzioni e dati sono gli stessi; la scelta resta sul dispositivo. Oltre a colori e angoli cambiano:

1. **Paperella:** Budget a carte per gruppo, con barre; Transazioni a schede con l'iniziale del beneficiario.
2. **Notte:** barra laterale a icone; Budget a riquadri sul desktop (con un solo mese) e a schede sul telefono; importi in etichette nelle Transazioni (schede sul telefono).
3. **Nebbia:** barra in alto al posto di quella laterale; Budget con barre sotto il nome; Transazioni senza riquadro.

 Anteprime in `immagini/aspetto_*.png`.

Il Classico:

- **Colori:** fondo grigio chiaro `#F5F6F8`, barra laterale blu scuro `#16202E`, un solo colore d'accento blu `#1F5FD1`; arancione per le categorie sforate.
- **Caratteri:** Inter per il testo, Space Grotesk per titoli e importi in evidenza.
- **Stati del disponibile:** blu se positivo, grigio se zero, arancione se negativo.

## Dati di esempio usati nei mockup

Mese di novembre 2026, importi in euro. Sono dati inventati, utili anche come base per i test.

**Conti** (totale 8.578,97):

| Conto | Saldo |
|---|---|
| Conto corrente | 2.806,37 |
| Conto deposito | 6.000,00 |
| Contanti | 85,00 |
| Carta di credito | −312,40 |

**Budget** (assegnato 2.115,00 · speso 1.446,03 · disponibile 8.438,97 · da assegnare 140,00):

| Gruppo | Categoria | Assegnato | Speso | Disponibile |
|---|---|---|---|---|
| Spese fisse | Affitto | 750,00 | 750,00 | 0,00 |
| Spese fisse | Bollette | 140,00 | 96,40 | 43,60 |
| Spese fisse | Internet e telefono | 45,00 | 44,90 | 0,10 |
| Spese fisse | Abbonamenti | 30,00 | 27,98 | 2,02 |
| Vita quotidiana | Spesa alimentare | 400,00 | 268,35 | 131,65 |
| Vita quotidiana | Trasporti | 90,00 | 104,50 | −14,50 |
| Vita quotidiana | Ristoranti e bar | 120,00 | 87,00 | 33,00 |
| Vita quotidiana | Casa e igiene | 50,00 | 21,90 | 28,10 |
| Obiettivi | Fondo emergenze | 200,00 | 0,00 | 6.200,00 |
| Obiettivi | Vacanze estate | 150,00 | 0,00 | 1.350,00 |
| Obiettivi | Assicurazione auto | 60,00 | 0,00 | 480,00 |
| Obiettivi | Regali di Natale | 80,00 | 45,00 | 185,00 |

**Obiettivi:** Fondo emergenze 9.000,00; Vacanze estate 2.400,00 entro giugno; Assicurazione auto 720,00 entro marzo.
