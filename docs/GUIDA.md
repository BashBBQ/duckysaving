# Guida all'uso di DuckySaving

[English version](en/GUIDE.md)

Una guida breve per cominciare. Le immagini usano i dati di esempio (inventati) di novembre 2026; si rigenerano con `flutter test test_schermate/schermate_guida_test.dart`.

## Novità

1. **Sincronizzazione con Dropbox** su Windows, Linux e Android: condividi un budget con **Sincronizzazione**, aprilo sugli altri dispositivi con **Apri un budget condiviso**; su Android **Sfoglia Dropbox** sceglie la cartella. Se un altro dispositivo elimina il budget dalla cartella, **Condividi di nuovo** lo rimette. Vedi [Sincronizzazione](#sincronizzazione-tra-dispositivi).
2. **Nuovo anno da questo budget**, anche con **Nessun mese (solo riporto)**: si riparte con un budget pulito, portando conti, categorie e il disponibile. Vedi [Più budget](#più-budget).
3. **Banche** (ING, Webank, N26, HYPE; Windows, Linux e Android): movimenti scaricati da soli e **consensi da rinnovare**, con l'avviso «Da rinnovare». Vedi [Banche](#banche).
4. **Budget protetti da password** e copie di sicurezza giornaliere. Vedi [Più budget](#più-budget).

## Primi passi

Tre mosse per cominciare con un budget tuo.

1. **Crea il budget.** Al primo avvio scegli **Inizia da zero**, poi con **«+»** accanto a CONTI aggiungi il tuo conto (nome, tipo e **saldo iniziale**: quello che hai oggi).
2. **Assegna i soldi.** Il saldo iniziale compare in **Da assegnare**, in cima al Budget. Tocca **Assegna**, scegli una categoria (affitto, spesa…) e l'importo; ripeti finché **Da assegnare** arriva a **zero**.
3. **Registra una spesa.** Con **Aggiungi transazione** scegli **Uscita**, scrivi l'importo, il beneficiario e la categoria, poi salva. Il **Disponibile** di quella categoria scende: quello che resta è quello che puoi ancora spendere.

Per provare senza rischi scegli **Prova con i dati di esempio** al primo avvio: conti e spese inventati.

## Il metodo in due righe

DuckySaving segue il **budget a base zero**: ogni euro che hai sui conti riceve un compito. Lo assegni a una categoria (affitto, spesa, vacanze…) finché **"Da assegnare" arriva a zero**. Quando spendi, la spesa riduce il disponibile della sua categoria; quello che avanza resta lì e passa al mese dopo.

La regola che tiene tutto insieme:

> totale dei conti = disponibile nelle categorie + "Da assegnare"

Si assegnano solo soldi che ci sono già: lo stipendio del mese prossimo si assegna quando arriva.

## Installare

I file si scaricano dalla pagina delle release (pulsante **Scarica** nell'app, o <https://github.com/BashBBQ/bashbbq.github.io/releases>). Nessuna versione è firmata da un editore noto, quindi i sistemi mostrano degli avvisi: sono normali.

### Windows

L'eseguibile non è firmato, quindi Windows può mostrare l'avviso di SmartScreen. Il modo più semplice per evitarlo:

1. Prima di estrarre lo zip (`duckysaving-<versione>-windows-x64.zip`), tasto destro sul file e **Proprietà**.
2. Spunta **Sblocca** e premi **Applica**.
3. Estrai lo zip in una cartella e avvia `duckysaving.exe`.

Se l'avviso compare lo stesso («Windows ha protetto il PC»), premi **Ulteriori informazioni** e poi **Esegui comunque**.

### Linux

1. Scarica `duckysaving-<versione>-linux-x64.tar.gz`.
2. Estrailo in una cartella, per esempio `tar -xzf duckysaving-<versione>-linux-x64.tar.gz -C ~/DuckySaving`.
3. Avvia `./duckysaving` dalla cartella (se non parte, `chmod +x duckysaving`).

Non c'è nessun avviso di sicurezza; l'app non si installa nel sistema, basta cancellare la cartella per toglierla.

### Android

1. Scarica `duckysaving-<versione>-android.apk` dal telefono.
2. Aprilo: Android chiede di **consentire l'installazione di app sconosciute** al browser (o al gestore file) che l'ha scaricato. Attiva il permesso, torna indietro e conferma **Installa**.
3. Se compare l'avviso di **Play Protect** («App non verificata» o «Blocca l'installazione»), tocca **Dettagli** e poi **Installa comunque**: l'app non è sul Play Store.
4. Finito, puoi togliere di nuovo il permesso al browser nelle impostazioni.

Gli aggiornamenti non sono automatici: vedi [Aggiornamenti](#aggiornamenti).

## Primo avvio

![Il benvenuto](guida/benvenuto.png)

Al primo avvio scegli fra:

- **Inizia da zero:** crea gruppi e categorie di base; poi aggiungi i tuoi conti.
- **Prova con i dati di esempio:** conti e spese inventati, utili per guardarsi intorno.
- **Importa da YNAB 4:** porta conti, categorie, transazioni e importi assegnati da YNAB classic (vedi [Importare dati](#importare-dati)).

I dati restano sul dispositivo: l'app funziona senza rete.

## Su desktop e sul telefono

Su **desktop** (Windows, Linux) la barra laterale a sinistra ha le sezioni (Budget, Transazioni, Report, Ricorrenti, Importa, Sincronizzazione), l'elenco dei conti con i saldi e il Totale. Il bordo destro della barra si trascina per allargarla; un doppio clic la riporta com'era.

Sul **telefono** (Android) le sezioni sono nella barra in basso: Budget, Conti, Report e Altro. In Altro ci sono I miei budget, Transazioni ricorrenti, Importa e Sincronizzazione.

Dove questa guida dice "tasto destro", sul telefono vale la **pressione lunga**.

## Più budget

Ogni budget ha conti, categorie e transazioni suoi: per esempio quello di casa e quello di un'attività. Da **"I miei budget"** (il nome del budget in cima alla barra laterale, oppure Altro sul telefono) ne crei uno nuovo, apri, rinomini o elimini quelli che hai. All'avvio si riapre l'ultimo usato. Ogni giorno l'app salva una copia del budget (restano le ultime 14): dal menu del budget, **Apri un backup** la riapre come budget nuovo, senza toccare quello attuale. Se la copia non riesce, un messaggio dice l'errore (e lo dice chiaramente quando lo spazio su disco è esaurito), che resta annotato anche nel file `errori.log` nella cartella dei dati dell'app. Aggiornando alla versione che salva le date come giorni di calendario, l'app fa anche una copia del budget com'era prima, `prima-dello-schema-20.sqlite`, nella cartella dei backup del budget: non conta tra le 14 e non si cancella da sola. È in chiaro per un budget senza password e cifrata con la stessa chiave per uno protetto. Si cancella quando metti o togli la password o elimini il budget; cambiando la password resta, perché la chiave dei dati non cambia. Non compare in **Apri un backup**: serve solo per tornare indietro a mano, con la versione di prima dell'app.

**Nuovo anno da questo budget** (menu del budget aperto in "I miei budget"): crea un budget pulito per ripartire. Scegli il nome, il **mese di partenza** (di solito gennaio prossimo) e, se vuoi, un mese da cui copiare gli importi assegnati. Di partenza è "Nessun mese (solo riporto)": assegni quando arriva lo stipendio. Si copiano conti aperti (con il saldo come saldo iniziale), categorie, obiettivi ancora da raggiungere e transazioni ricorrenti; non le transazioni. Con **Riporta il disponibile** quello accumulato nelle categorie si aggiunge all'assegnato del primo mese: per il mese successivo controlla gli importi prima di usare "Come il mese scorso". Le **banche vanno ricollegate** e la condivisione riattivata. Conviene crearlo a conti chiusi: se dopo registri altri movimenti nel budget vecchio, correggi i saldi da "Modifica conto". Il budget vecchio resta com'è.

![La finestra «Nuovo anno da questo budget»](guida/nuovo_anno.png)

**Copie del budget** (menu del budget aperto, o Altro sul telefono): **Salva una copia ora** prima di un cambiamento grosso; **Ripristina** riporta il budget aperto com'era in quella copia, dopo averne salvata una di com'è adesso. Le copie restano finché non le elimini; se il budget è condiviso, il ripristino passa agli altri dispositivi come ogni modifica. Ctrl+Z non annulla un ripristino: si torna indietro dalla copia fatta prima.

### Aspetto

Dalla barra laterale (Altro sul telefono), **Aspetto** cambia colori, navigazione e disposizione di Budget e Transazioni. La scelta vale per questo dispositivo.

1. **Classico:** l'aspetto di partenza.
2. **Paperella:** sfondi caldi, giallo paperella e barra laterale a sinistra.

   ![Aspetto Paperella](immagini/aspetto_paperella.png)
3. **Notte:** tema scuro.

   ![Aspetto Notte](immagini/aspetto_notte.png)
4. **Nebbia:** tinte chiare e verdi, con la navigazione in alto.

   ![Aspetto Nebbia](immagini/aspetto_nebbia.png)

### Proteggere un budget con una password

Dal menu del budget aperto, in "I miei budget", **Proteggi con password** cifra il budget: da quel momento si apre solo scrivendo la password, all'avvio o quando passi a quel budget. Ogni budget ha la sua password; gli altri restano come sono. La password deve avere almeno 8 caratteri.

- **Cambia la password** chiede quella attuale e quella nuova. I dati non cambiano, e la password nuova arriva da sola agli altri dispositivi che condividono il budget.
- **Togli la password** chiede quella attuale e rimette il budget in chiaro. Serve spazio libero pari alla dimensione del budget; se l'app si chiude a metà, il budget si riapre con la password e puoi riprovare.
- **Backup:** quelli di un budget protetto sono cifrati con la stessa chiave e si riaprono con la password del budget. Quando metti o togli la password, i backup e le copie di prima, anche quelle salvate a mano, si eliminano e se ne fa subito uno nuovo.
- **Budget condiviso:** i file nella cartella di Dropbox sono cifrati, anche il nome del budget. Quando metti o togli la password a un budget già condiviso, la cartella condivisa si rifà da capo e i file di prima si cancellano: sugli altri dispositivi il budget va riaperto da **Apri un budget condiviso** (che chiede la password), e intanto la sincronizzazione lì si ferma con un avviso.
- **Sul telefono** (Android) il budget protetto non compare in anteprima nelle app recenti né nelle foto dello schermo. Se l'app resta in background per 5 minuti o più, al ritorno si chiede di nuovo la password.
- **Impronta** (Android 9 e successivi): in "I miei budget", dal menu del budget protetto, **Sblocca con l'impronta**; si attiva scrivendo la password. Da quel momento l'app chiede l'impronta all'avvio, passando a quel budget e dopo il blocco automatico; **Usa la password** resta sempre possibile. Vale solo su quel telefono e per quel budget. Se aggiungi o togli impronte nel telefono si disattiva: scrivi la password e riattivala. Ricorda comunque la password: l'impronta non la sostituisce.

> **Se dimentichi la password, i dati del budget sono persi.** Non è salvata da nessuna parte, nemmeno nell'app, e non esiste un modo per recuperarla o reimpostarla. Scegline una che ricordi, o tienila in un gestore di password.

## Conti

Con il pulsante **"+"** accanto a CONTI nella barra laterale crei un **Nuovo conto**: nome, tipo (conto corrente, conto deposito, contanti, carta di credito), **saldo iniziale** e la data a cui vale. Il saldo iniziale va in "Da assegnare" del mese di quella data; per una carta di credito con un debito scrivilo con il meno.

- **Fuori budget:** per investimenti, prestiti e crediti. Il saldo si segue, ma il conto non conta nel Totale, nel Budget e nel Report (tranne la scheda Patrimonio).
- Un conto **chiuso** non compare più tra i conti scelti quando modifichi una transazione (resta quello già usato, se la transazione è sua); lo storico resta visibile.
- Per cambiare nome, tipo o saldo iniziale di un conto usa **"Modifica conto"** in Transazioni, oppure il tasto destro sul conto nella barra laterale.
- Toccando **Totale** sotto i conti si apre il registro di tutti i conti insieme. Se esistono conti fuori budget, sotto di loro c'è anche **Totalissimo**: la somma di tutti i conti aperti, in budget e fuori budget (i chiusi restano esclusi).

## Il Budget

![Il Budget su desktop](guida/budget.png)

In alto c'è il mese, con le frecce (ferme al loro posto anche con 2 o 3 mesi affiancati) per spostarsi e il calendario per sceglierlo. I gruppi sono in grassetto; il Speso diventa rosso se supera l'assegnato del mese. Le categorie nascoste si aprono sotto il Budget. Su desktop l'intestazione delle colonne resta ferma scorrendo. Accanto, **"Da assegnare"**: i soldi entrati che non hai ancora messo in una categoria. Sotto, le categorie divise per gruppi, con tre colonne:

- **Assegnato:** quanto hai messo nella categoria questo mese;
- **Speso:** le spese del mese (toccando la cifra si vedono le transazioni, dalla più recente; a parità di data prima l'ultima inserita; toccando una spesa la apri e la modifichi);
- **Disponibile:** quanto resta, compreso quello che avanzava dai mesi prima. Blu se positivo, grigio a zero, arancione se sei andato oltre.

Sul telefono il tocco sul nome di una categoria apre le sue spese del mese; il tocco sul disponibile apre la modifica della categoria.

### Assegnare

- Il pulsante **"Assegna"** accanto a "Da assegnare" chiede la categoria e l'importo da aggiungere.
- Toccando una categoria si apre la sua finestra: lì cambi l'assegnato del mese. Nel campo, **Invio** fa il calcolo (`100 + 100` diventa 200,00; `+50` e `-50` aggiungono e tolgono dall'assegnato; per scrivere proprio −50 digita `0-50`) e un secondo Invio salva; senza calcoli Invio salva subito.
- L'icona con l'orologio assegna **"Come il mese scorso"** o con la **"Media degli ultimi 3 mesi"**, per una categoria, per un gruppo o per tutte (con conferma).
- **Promemoria di fine mese:** negli ultimi 5 giorni del mese in corso un avviso nel Budget dice quanto resta da assegnare e quante categorie sono in negativo; la **×** lo chiude per quel mese, su quel dispositivo.
- **Menu sull'assegnato** (tasto destro sulla cifra «Assegnato» di una categoria o di un gruppo; sul telefono pressione lunga sul disponibile): **Come lo speso**, **Come il mese scorso**, **Media degli ultimi 3 mesi**, **Azzera**. Per una categoria vale subito, per un gruppo chiede conferma. «Come lo speso» c'è solo se nel mese si è speso, ed è anche nella finestra della categoria.
- L'icona con la bacchetta, nel riquadro "Da assegnare", è **"Riempi il budget"**: riempie l'assegnato del mese per tutte le categorie. Scegli tra: come il mese scorso, pari alle spese del mese scorso, media delle spese degli ultimi 3 mesi o dell'ultimo anno, spese ricorrenti programmate nel mese, disponibile a zero, azzera tutto. Prima di applicare vedi l'anteprima (cosa cambia e il nuovo "Da assegnare"); dopo, **"Annulla modifica"** riporta tutto com'era.
- **Ctrl+Z** annulla l'ultima modifica in tutta l'app (nei campi di testo annulla la scrittura; con una finestra aperta non fa nulla).
- Su desktop, con **"Mesi"** accanto al titolo si vedono 2 o 3 mesi affiancati, ognuno con il suo "Da assegnare".

### La finestra della categoria

![La finestra di una categoria](guida/categoria.png)

Oltre all'assegnato, qui scegli:

- **Se la categoria chiude il mese in negativo:** lo sforamento si sottrae da "Da assegnare" del mese successivo (di norma) oppure dal disponibile della categoria stessa il mese dopo. In questo secondo caso una piccola freccia compare accanto al nome e, a sinistra, accanto al Disponibile.
- **Spesa fissa:** affitto, rate, bollette; restano fuori dai colori del semaforo nel Report.
- **Obiettivo di risparmio:** un totale da raggiungere, con una scadenza facoltativa. L'app ti dice quanto serve al mese e nel Budget compare la barra di avanzamento.
- **Spese (…):** l'elenco delle transazioni del mese in quella categoria.

### Categorie e gruppi

- **"Nuova categoria"** in fondo al Budget crea una categoria in un gruppo esistente o in un gruppo nuovo.
- Categorie e gruppi si **riordinano trascinandoli** (maniglia a sinistra su desktop, pressione lunga sul telefono). Una categoria lasciata sotto un altro gruppo passa a quel gruppo.

## Transazioni

![Il registro di un conto](guida/transazioni.png)

Toccando un conto nella barra laterale si apre il suo registro, con il saldo **riconciliato** e quello **da riconciliare**, la ricerca (per beneficiario, categoria, nota o importo: «40» trova da 40,00 a 40,99 €, «12,5» da 12,50 a 12,59 €) e le transazioni. Su desktop si ordina toccando l'intestazione di una colonna (un secondo tocco inverte il verso); sul telefono c'è il menu "Ordina".

### Aggiungere una transazione

![Nuova transazione sul telefono](guida/nuova_transazione_telefono.png)

Con il pulsante **"Aggiungi transazione"** scegli **Uscita**, **Entrata** o **Trasferimento**, poi importo, beneficiario, categoria, conto, data e una nota facoltativa. Per un'uscita il modulo mostra il disponibile della categoria prima e dopo la spesa.

- **Invio nell'importo:** il primo Invio fa il calcolo (`12,50 * 3` diventa 37,50), il secondo salva la transazione; senza calcoli Invio salva subito. Nella nota e nel beneficiario il primo Invio conferma il testo (nel beneficiario sceglie il suggerimento evidenziato, se c'è) e un secondo Invio, senza altre modifiche, salva la transazione.
- **Senza importo:** lasciando vuoto l'importo la transazione diventa un promemoria che non conta nei saldi (nel registro "Senza importo").
- **Entrate:** come categoria scegli **"Da assegnare: questo mese"** oppure **"Da assegnare: mese prossimo"**. Con la seconda lo stipendio di fine mese entra nel Budget del mese dopo; sotto il menu leggi in quale mese conta.
- **Trasferimento:** da un conto a un altro. Tra due conti del budget non è una spesa; verso un conto fuori budget conta come uscita.
- **Ripeti:** trasforma la transazione nella prima di una serie ricorrente (vedi sotto). C'è anche in **"Modifica transazione"**, per una spesa già registrata (non per i trasferimenti, le transazioni divise e quelle che fanno già parte di una ricorrente): scegli la frequenza e salva.

### Dividere tra più categorie

Il tasto accanto al menu **Categoria** divide la transazione: per ogni parte scegli categoria e importo (anche con un calcolo). Sotto leggi il **resto da assegnare**; **Aggiungi parte** propone il resto e la freccia in un campo vuoto lo inserisce lì. Si salva solo se la somma delle parti è uguale al totale: se cambi il totale, correggi anche le parti. **Non dividere** (o togliere le parti fino a una sola) torna a una categoria. Nel registro la riga dice **Divisa**, con le parti sotto. Anche un movimento della banca si divide, da **Movimenti scaricati**. Se modifichi la stessa divisione su due dispositivi e le parti non tornano, un avviso in Budget e Transazioni apre l'elenco da correggere.

### Modificare ed eliminare

Tocca una riga del registro per aprire **"Modifica transazione"**. Il tasto destro su una riga la elimina (un trasferimento sparisce da entrambi i conti).

### Riconciliare

La riconciliazione serve a controllare che il registro corrisponda al conto in banca.

- L'icona di stato di una riga la segna come **riconciliata** quando la ritrovi nell'estratto conto.
- Il pulsante **"Riconcilia"** chiede se il saldo indicato dalla banca è quello mostrato: se sì, tutte le transazioni del conto diventano riconciliate. Se no, controlla prima quelle da riconciliare.

## Transazioni ricorrenti

![Le ricorrenti](guida/ricorrenti.png)

Stipendio, affitto, abbonamenti: in **Ricorrenti** (sul telefono in Altro) con **"Nuova ricorrente"** crei un'uscita, un'entrata o un trasferimento che si ripete, da una volta sola a ogni giorno, settimana, mese, fino a ogni 2 anni. Scegli la prima volta e, se vuoi, una data di fine.

- **Inserisci da sola** (acceso di norma): alla scadenza la transazione entra da sola nel registro, anche le volte dei giorni in cui l'app era chiusa.
- Spento, la transazione finisce **"Da confermare"**: in cima a Ricorrenti (accanto alla voce nel menu compare il numero) la confermi (correggendo importo e data se serve), la scarti oppure usi "Conferma tutte". Finché non è confermata non conta nei saldi e nel Budget; nel Budget compare un avviso "N ricorrenti da confermare" che porta a Ricorrenti.
- **Importo variabile:** per le bollette o uno stipendio che cambia. L'importo si scrive alla conferma; se la ricorrente entra da sola, entra come promemoria senza importo da completare.
- **Importo = quello della banca:** con l'importo variabile, per stipendi e bollette collegati a una banca. Alla scadenza non entra nessun promemoria a zero: quando lo scarico porta un movimento dello stesso conto e dello stesso segno (entrata o uscita) entro 5 giorni dalla scadenza, la transazione prende l'importo e la data reali della banca, senza doppioni, e in «Movimenti scaricati» risulta «Abbinato a ricorrente». Se la banca non porta il movimento, la volta resta tra quelle da confermare. Attenzione: conta solo conto, segno e data, quindi per un'uscita il movimento più vicino alla scadenza potrebbe non essere quello giusto; è pensata per entrate (stipendio) e per conti con pochi pagamenti.
- **Se la banca arriva prima:** quando lo scarico porta un movimento dello stesso importo entro 5 giorni dalla scadenza, la volta è fatta e la ricorrente passa alla successiva. Vale anche per un trasferimento tra due conti collegati, quando sono arrivate sia l'uscita sia l'entrata.
- **Notifiche** (solo Android): accendile in **Altro**. Il telefono ti avvisa alle 9 del giorno in cui una ricorrente va confermata, e 7 giorni prima (e il giorno stesso) che scada il consenso di una banca. Con un budget protetto da password il testo non dice nomi. I promemoria si aggiornano quando apri l'app e valgono 60 giorni.
- **Cerca:** il campo in cima filtra per nome, beneficiario, categoria e nota.
- **Metti in pausa** (menu ⋮ della ricorrente): finché è in pausa non entra nel registro e non conta nelle previsioni; con **Riprendi** riparte dalla prossima volta, senza recuperare quelle saltate. Dallo stesso menu **Sposta in un'altra categoria**.

## Importare dati

![La sezione Importa](guida/importa.png)

Nella sezione **Importa** (sul telefono in Altro) ci sono due strade.

### Da YNAB 4 (YNAB classic)

1. In YNAB 4 scegli File > Export: nascono `Register.csv` (le transazioni) e `Budget.csv` (gli importi assegnati).
2. In DuckySaving tocca **"Scegli i file…"** e seleziona i due file. Aggiungi anche **`Budget.yfull`** (si trova nella cartella del budget di YNAB) se vuoi le transazioni programmate: diventano ricorrenti.
3. Guarda il riepilogo e conferma.

Si importano conti (anche quelli fuori budget), gruppi e categorie, transazioni, trasferimenti e importi assegnati mese per mese. Se il budget aperto ha già dei dati puoi importare in un **budget nuovo** oppure sostituire quelli presenti.

### Da foglio di calcolo

Con **"Da foglio di calcolo"** leggi un file Excel (`.xlsx`), un CSV (anche l'estratto della banca) o il link di un **foglio Google** condiviso con "Chiunque abbia il link". Poi:

1. scegli il foglio e se contiene **Transazioni** o il **Piano del budget**;
2. controlla le colonne proposte (data, beneficiario, importo, categoria…);
3. guarda l'anteprima: righe nuove, già presenti e scartate.

Le transazioni già nel registro vengono riconosciute e non si duplicano. Il piano del budget (una riga per categoria con l'importo mensile, i gruppi in una colonna) crea le categorie mancanti e assegna gli importi nel mese scelto.

**"Scarica il modello da compilare"** salva un `.xlsx` con i fogli Budget e Transazioni già pronti: compilalo e importalo.

## Report

![Il Report](guida/report.png)

Il Report riguarda il periodo che finisce nel mese scelto: **Mese singolo**, **Tre mesi**, **Sei mesi**, **Da inizio anno** o **Dodici mesi**. Le schede:

- **Dove vanno i soldi:** entrate, uscite e differenza; la barra delle entrate divisa per gruppi; i diagrammi a flusso delle entrate (verso gruppi e categorie) e delle uscite (dai conti alle categorie), con **Schermo intero** (sul telefono ruotato in verticale, con zoom a due dita) e **Condividi immagine** (telefono) o **Salva immagine** (desktop, PNG); le categorie voce per voce: toccando una categoria si vedono le sue transazioni del periodo. L'interruttore **Assegnato/Speso** cambia la misura. Con Assegnato in alto c'è anche **speso nelle categorie**, per confrontare le due cifre. Con Assegnato, senza filtri, contano anche i soldi **già disponibili** (avanzo dei mesi prima e saldi iniziali) e il resto è il «Da assegnare» del Budget.
- **Beneficiari:** a chi vanno i soldi; toccando un beneficiario si vedono le transazioni.
- **Andamento:** la spesa mese per mese in colonne divise per gruppo, con la media.
- **Entrate e uscite:** tabella mese per mese con media, totale e netto; i gruppi si aprono nelle categorie.
- **Patrimonio:** la somma di tutti i conti a fine mese, anche fuori budget. I saldi iniziali sono soldi che c'erano già: non contano come variazione.
- **Previsione** (immagine qui sotto): quanto ci sarà nei conti del budget a fine mese e nei mesi dopo (tre, sei o dodici), contando solo ciò che è già programmato: ricorrenti, scadenze da confermare e transazioni con una data futura. Le spese di tutti i giorni non ci sono, quindi il saldo vero sarà di solito più basso. Per ogni conto si vede il punto più basso e quando ci arriva. Una ricorrente a **importo variabile** conta con la media delle ultime tre volte; se non ha volte precedenti non conta, e in fondo c'è scritto quale. Mese, periodo e filtri qui non servono: si parte sempre da oggi.
- **Da dove viene la cifra:** nella Previsione tocca un conto per vedere ogni movimento contato (già nel registro, da confermare o ricorrente) con il saldo che lascia. Il giorno del punto più basso è evidenziato.
- **Avviso «va sotto zero»:** se un conto scende sotto zero entro la fine del mese prossimo, il Budget lo dice con il giorno e l'importo; toccando l'avviso si apre la Previsione. Le carte di credito non fanno scattare l'avviso. La **×** lo nasconde fino al prossimo avvio.

![La Previsione](guida/previsione.png)

Con la barra **Filtri** in cima scegli conti, categorie e beneficiari: valgono per tutte le schede.

I filtri **Conti**, **Categorie** e **Beneficiari** limitano il Report alle voci scelte; nelle categorie e nei beneficiari il campo **Cerca** filtra l'elenco mentre scrivi (per le categorie anche col nome del gruppo).

Il pulsante **Esporta in Excel** (la freccia verso il basso, accanto al periodo; sul telefono in alto a destra) salva un file `.xlsx` con tre fogli: tutte le transazioni, il Budget di ogni mese del periodo e la tabella Entrate e uscite dello stesso periodo, con i filtri. Il periodo è quello scelto nella scheda aperta: con «Da inizio anno» a novembre i fogli vanno da gennaio a novembre e le medie si dividono per 11. Importi e date sono numeri e date veri: in Excel si sommano e si ordinano.

### Esportare tutto il budget

**Esporta in Excel** (barra laterale su desktop, Altro sul telefono) salva tutto il budget in un `.xlsx`, utile anche da far leggere a un altro programma: transazioni, budget per mese, conti, categorie, ricorrenti e una pagina di informazioni. Scegli il periodo (**Tutto** o da una data a un'altra) e, se vuoi, **Anonimizza beneficiari e note**: i beneficiari diventano «Beneficiario 1», «Beneficiario 2»… e le note spariscono. Il file si salva nella cartella che scegli, senza rete.

### Il semaforo

- Nel **calendario dei mesi** (il pulsante con il calendario accanto al mese) ogni mese è verde, giallo o rosso secondo lo speso rispetto all'assegnato, con la percentuale.
- Nel Report, il **calendario giorno per giorno** colora ogni giorno secondo la spesa variabile rispetto alla media del mese: verde fino alla media, giallo fino al doppio, rosso oltre. Le categorie segnate come spesa fissa non contano. Toccando un giorno si vedono le sue transazioni.

## Sul telefono

![Il Budget sul telefono](guida/budget_telefono.png)

Sul telefono il Budget mostra il mese singolo con "Da assegnare" in alto e le categorie con il disponibile; il pulsante in basso aggiunge una transazione. Tutto il resto funziona come su desktop.

## Sincronizzazione tra dispositivi

La sincronizzazione passa da **Dropbox** e funziona su **Windows, Linux e Android**. Tutti usano la stessa cartella di Dropbox, per esempio `Dropbox/DuckySaving`. Ogni dispositivo tiene i suoi dati e funziona anche **senza rete**.

![La schermata Sincronizzazione con un budget condiviso](guida/sincronizzazione.png)

### Su Windows e Linux

Serve il programma di Dropbox installato.

**Sul primo computer:**

1. Apri il budget da condividere e vai in **Sincronizzazione**.
2. Tocca **Sincronizza "…"** e scegli una cartella dentro Dropbox, per esempio `Dropbox/DuckySaving` (creala se non c'è).

**Sugli altri computer:**

1. Aspetta che Dropbox abbia scaricato la cartella.
2. Apri **I miei budget → Apri un budget condiviso** e scegli la stessa cartella. Il budget compare con tutti i suoi dati. Se è già su questo dispositivo si apre quello, senza farne una copia.

### Su Android

Sul telefono non c'è una cartella di Dropbox da scegliere: DuckySaving si collega a Dropbox con il tuo permesso, senza mai chiederti la password. La chiave dell'app Dropbox di DuckySaving è già nell'app: basta toccare **Collega Dropbox** (finché l'app Dropbox è in sviluppo, può collegarsi solo il proprietario o gli utenti da lui abilitati in Impostazioni → Attiva utenti aggiuntivi, fino a 50).

Solo se vuoi usare una **tua** app Dropbox, registrala una volta (gratis):

1. Da un computer o dal telefono apri <https://www.dropbox.com/developers/apps> e accedi con il tuo account.
2. Tocca **Create app**, scegli **Scoped access**, poi **Full Dropbox**, dai un nome all'app (deve essere unico, per esempio "DuckySaving di Mario") e conferma.
3. Nella scheda **Permissions** attiva `files.metadata.read`, `files.content.read` e `files.content.write`, poi **Submit**.
4. Nella scheda **Settings** copia la **App key** (la "App secret" non serve e non va data a nessuno).

Poi nell'app:

Per indicare la cartella (in **Sincronizzazione** o in **Apri un budget condiviso**) tocca **Sfoglia Dropbox**: entra nelle cartelle e tocca **Scegli questa cartella**. Quelle che contengono budget condivisi sono evidenziate. Serve la rete; senza, puoi scrivere il percorso a mano.

![Sincronizzazione sul telefono](guida/sincronizzazione_telefono.png)
![Sfoglia Dropbox sul telefono](guida/sfoglia_dropbox_telefono.png)

1. Vai in **Sincronizzazione** (se usi una tua app, sostituisci la chiave) e tocca **Collega Dropbox**.
2. Nel browser tocca **Consenti**, copia il codice che Dropbox mostra, torna in DuckySaving, incollalo e tocca **Conferma**.
3. Scrivi il nome della cartella (di norma `DuckySaving`, la stessa dei computer) e tocca **Sincronizza "…"**. Per aprire sul telefono un budget già condiviso da un computer, usa **Apri un budget già condiviso**.

Il telefono tiene la chiave e il permesso di Dropbox in un file privato dell'app. **Scollega Dropbox** li cancella (i budget restano sul telefono).

Un budget protetto da password si apre su un altro dispositivo allo stesso modo: tra i budget della cartella compare come "Budget protetto da password" e, scritta la password, prende il suo nome.

### Come funziona

Ogni dispositivo scrive le sue modifiche nella cartella e legge quelle degli altri all'apertura, ogni mezzo minuto sui computer (ogni minuto sul telefono) e poco dopo ogni modifica. All'apertura il Budget di un budget condiviso mostra "Aggiornamento dei dati in corso…" al posto degli importi finché non sono arrivate le modifiche degli altri; dopo 10 secondi, o senza rete, mostra i dati salvati sul dispositivo con un avviso. Un budget rinominato scrive subito il nuovo nome nella cartella; "Quale budget?" mostra anche l'ultimo aggiornamento (non per i budget protetti). Aprendo un budget condiviso la ricerca nella cartella mostra "Cerco i budget nella cartella…", con "Riprova" se fallisce. Se modifichi la stessa cosa su due dispositivi prima che si siano allineati, vale la modifica più recente; una transazione eliminata resta eliminata.

**Nomi delle cartelle:** dentro la cartella condivisa ogni budget sta in una sottocartella che porta il suo nome dopo l'id (per esempio `…_prova_generale`) e lo segue se lo rinomini. Succede solo quando **tutti i dispositivi** hanno l'app aggiornata: **aggiorna prima l'app su ogni dispositivo**, altrimenti uno vecchio non ritrova la cartella e il budget si divide. I budget protetti da password restano col solo id.

Accanto al nome del budget (barra laterale; sul telefono in **Altro**) un pallino dice come va un budget condiviso: **verde** aggiornato, **giallo** in attesa di caricare o scaricare, **rosso** errore. Toccandolo si apre la schermata Sincronizzazione.

Nella schermata Sincronizzazione vedi quando è avvenuto l'ultimo allineamento e gli altri dispositivi collegati; **Sincronizza ora** forza un giro, **Smetti di sincronizzare** scollega il budget (i dati restano sul dispositivo).

**Eliminare un budget condiviso:** in "I miei budget", eliminandone uno condiviso (non aperto) puoi spuntare **Elimina anche dalla cartella condivisa**; di norma la spunta è vuota. I dati del budget vengono cancellati dalla cartella (resta solo un segnaposto senza dati) e gli altri dispositivi smettono di sincronizzarlo, tenendo la copia che hanno già. Non si annulla dall'app; Dropbox può però conservare per un po' i file cancellati. Se la cartella non è raggiungibile, il budget resta e puoi riprovare. Per un budget protetto la spunta compare sempre e chiede la password.

**Chiudere l'app sul computer:** premendo la X le ultime modifiche vengono scritte nella cartella prima di chiudere. Se la scrittura non riesce compare **Modifiche non sincronizzate**: **Annulla** lascia l'app aperta, **Chiudi comunque** chiude (le modifiche restano sul computer e si riprova alla prossima apertura). Il caricamento su Dropbox lo fa il programma di Dropbox: lascialo acceso.

> Non copiare a mano i file `.sqlite` del budget tra i dispositivi: usa la sincronizzazione, che unisce le modifiche invece di sovrascriverle.

## Banche

Il collegamento alle banche è **facoltativo**: l'app funziona benissimo senza, scrivendo i movimenti a mano o importandoli da file. Con la sezione **Banche** l'app può scaricare da sola i movimenti di **ING**, **Webank**, **N26** e **HYPE** tramite Enable Banking, su Windows, Linux e Android. **HYPE, Webank, N26 e ING sono provate e funzionanti.** Le **altre banche** dipendono da Enable Banking e **non sono verificate** (vedi «Provare un'altra banca» sotto).

**Cosa serve (una volta sola, gratis per uso personale).** L'app DuckySaving non ha un accesso condiviso alle banche: ognuno usa il proprio, perché l'app Enable Banking del progetto è in modalità «restricted», solo per uso personale del suo proprietario. Quindi:

1. Registrati su [enablebanking.com](https://enablebanking.com/sign-in/) con la tua email.
2. Nel Control Panel (Applications) premi **Register**: ambiente **PRODUCTION**, un nome a piacere. Come indirizzo di ritorno (redirect URL) inserisci `https://bashbbq.github.io/duckysaving/callback`, lo stesso che usa l'app. Fatto questo il browser scarica un file `.pem` col nome uguale all'**Application ID**: è la tua chiave privata, **non condividerla** e non metterla in nessun repository.
3. Premi **Activate by linking accounts** e collega una tua banca: l'app resta attiva solo per i conti tuoi.
4. In DuckySaving, sezione **Banche**, scrivi l'**Application ID** e premi **Salva**, poi **Importa chiave .pem** e scegli il file scaricato (se il file ha come nome l'Application ID, l'app lo legge da sola). Dopo l'importazione il file `.pem` si può togliere dal computer.

1. **Credenziali:** il passo 4 qui sopra (Application ID e chiave `.pem`). Restano nel portachiavi di questo computer, non nel budget né su Dropbox: su un altro computer vanno inserite di nuovo. Per non rifare il consenso su ogni computer, in **Banche** puoi accendere **Condividi la sessione tra i miei dispositivi** (spenta di default, vale per tutti i dispositivi del budget, serve la sincronizzazione): la sessione di ogni conto va in un file nella cartella condivisa, cifrato se il budget ha una password, **in chiaro** se non ce l'ha (l'app ti avvisa e chiede «Ho capito»). Spegnendola i file vengono cancellati.
2. **Collega banca:** scegli la banca; si apre il browser, accedi e autorizza. Una pagina di DuckySaving mostra un codice: copialo e incollalo nell'app (va bene anche l'indirizzo intero; vale una sola volta, se è già usato premi di nuovo «Collega banca»). Poi scegli a quale conto dell'app corrisponde ogni conto della banca; anche un conto fuori budget va bene, e il collegamento si cambia dopo da «Cambia conto dell'app…» nel menu del conto.
3. **Aggiorna dalla banca:** scarica i movimenti contabilizzati. Prima del primo scarico scegli **Tutto** o **Dal** una data; la data si cambia dal menu del conto («Data di partenza…»). Un movimento già scaricato non si ripete. Lo stesso scarico, per tutte le banche insieme, parte dall'icona di aggiornamento accanto al nome DuckySaving (sul telefono, nella barra in alto): finito, compare «Aggiornato alle 9:40, 3 nuovi movimenti», che apre «Movimenti scaricati».
4. **Spese scritte a mano:** un movimento con lo stesso importo di una tua spesa, nello stesso giorno o entro 5 giorni, la conferma invece di duplicarla (icona della banca nel registro). Se i candidati sono più d'uno, il movimento va in **Da abbinare**, che mostra il movimento e i candidati con tutti i dettagli: scegli «Stesso movimento» o «Nuovo», oppure **Ignora** per lasciarlo fuori. Le transazioni arrivate dalla banca, nuove o abbinate, sono già **riconciliate**; in quelle abbinate il testo della banca si aggiunge in coda alla tua nota. **Cerca doppioni** propone le coppie già importate due volte: confermi ogni coppia e puoi annullare. **Vedi i movimenti scaricati** mostra ogni movimento della banca e dove è finito: abbinato a una tua spesa o a una ricorrente, aggiunto come nuovo (con la categoria), da abbinare o ignorato; tocca una riga per aprire la transazione. In alto la **ricerca** cerca su tutto lo storico (anche «Da abbinare») per testo (beneficiario, causale, conto, banca), per importo (dalla prima cifra: «3» trova 3,50, 32 e 300, non 13) e per intervallo di date; con le date scelte il periodo non conta. Una transazione eliminata o spostata su un altro conto non viene ricreata dagli scarichi successivi: se serve, riscrivila a mano. I movimenti in una valuta diversa dall'euro non si importano.

![Banche: un collegamento «Da rinnovare»](guida/banche.png)
5. **Trasferimenti:** un'uscita su un conto collegato e un'entrata uguale su un altro, entro 3 giorni, diventano un trasferimento.
6. **Categorie:** regole («se il testo contiene … allora categoria …») o l'ultima categoria data allo stesso beneficiario. Le uscite senza categoria sono in **Da categorizzare**; le entrate restano in "Da assegnare".
7. **Consenso:** vale circa 180 giorni. Una settimana prima l'app lo segnala e mostra **Rinnova**; nel Budget compare un avviso rosso che porta a «Banche» e che la ✕ nasconde fino al prossimo avvio. **Scollega** toglie il collegamento; i conti collegati si riordinano a mano trascinando la maniglia a sinistra di ogni riga; le transazioni restano. Per chiudere un conto collegato va prima scollegato.
8. **Errori:** si aprono in una finestra che resta aperta, con il testo selezionabile e **Copia**.

9. **Confronto dei saldi:** dopo lo scarico «Banche» confronta il saldo della banca con quello del conto in DuckySaving e mostra la differenza, senza correggere nulla. Se il saldo contabile non torna ma quello disponibile sì (risparmi impegnati, come in HYPE), confronta il disponibile e lo dice. N26 non fornisce il saldo: per N26 il confronto non c'è. Il saldo della banca resta solo su questo computer. Sotto il conto, «In sospeso in banca» elenca i movimenti che la banca non ha ancora contabilizzato: non vengono importati finché non lo sono.

Senza rete l'app funziona come sempre: solo lo scarico ha bisogno della connessione.

### Provare un'altra banca

Per una banca non elencata sopra, non verificata:

1. Collegala da **Collega banca**.
2. Leggi saldo e movimenti con **Aggiorna dalla banca**.
3. Controlla importi, date e beneficiari confrontandoli con l'app o il sito della banca.
4. Alla scadenza del consenso rinnova la sessione con **Rinnova**.
5. Segnala l'esito con una issue su [GitHub](https://github.com/BashBBQ/duckysaving/issues).

### Usare il tuo callback (facoltativo)

Di norma l'app usa la pagina ospitata dal progetto. Se preferisci una tua pagina (o un tuo redirect):

1. **Ospita la pagina.** Copia `docs/modello-callback/callback.html` (nessuna dipendenza) su GitHub Pages o su un altro hosting statico https: l'indirizzo finale, per esempio `https://tuonome.github.io/callback.html`, è il tuo redirect.
2. **Registralo in Enable Banking**, nella tua applicazione, come redirect URL: deve coincidere **esattamente** con quello che userà l'app.
3. **Inseriscilo nell'app:** «Banche», «Indirizzo di ritorno», poi **Salva**. **Ripristina predefinito** torna a quello del progetto. Accetta solo `https://`; resta su questo dispositivo, non nel budget né su Dropbox.

In alternativa va bene qualunque redirect https che possa mostrarti l'indirizzo: dopo l'accesso alla banca copia l'indirizzo **intero** dalla barra del browser (contiene `?code=…`) e incollalo nell'app al posto del codice.

## Dati e privacy

1. **I dati restano sul tuo dispositivo.** Ogni budget è un file sul dispositivo; l'app funziona senza rete e non ha un suo server né un account. Nessuna statistica o telemetria.
2. **Cosa passa da Dropbox** (solo se condividi un budget): le modifiche del budget, in una cartella del *tuo* Dropbox. Su Android l'app ottiene il permesso con l'autorizzazione di Dropbox, senza conoscere la tua password. Con **Proteggi con password** i file nella cartella sono cifrati, anche il nome. Se non condividi nulla, Dropbox non c'entra.
3. **Cosa passa dalle banche** (solo se usi **Banche**): i movimenti e i saldi dei conti che colleghi arrivano dalla tua banca tramite Enable Banking e finiscono nel budget del dispositivo. La chiave e le sessioni restano nel portachiavi del computer, non nel budget né su Dropbox (le sessioni vanno nella cartella condivisa solo se accendi «Condividi la sessione», vedi sopra). Scollegando, le transazioni già scaricate restano.
4. **Aggiornamenti:** l'app legge solo un piccolo file pubblico con il numero dell'ultima versione e non invia dati.
5. **Backup:** ogni giorno l'app salva una copia del budget (le ultime 14), e con **Salva una copia ora** ne fai una tu. Sono sullo stesso dispositivo: per proteggerti da un guasto o da un furto tieni anche una copia altrove, con **Esporta in Excel** o condividendo il budget con un secondo dispositivo.
6. **Esportare e cancellare:** **Esporta in Excel** porta fuori tutti i dati (con **Anonimizza** se devi mostrarli). Eliminare un budget da «I miei budget» lo cancella dal dispositivo.

## Aggiornamenti

All'avvio e quando torni nell'app, DuckySaving controlla se è uscita una versione nuova. Se c'è, in alto compare «È disponibile la versione …» con due pulsanti:

- **Scarica** apre nel browser la pagina della release, da cui si scarica lo zip per Windows (vedi [Installare](#installare)), l'APK per Android o il pacchetto per Linux. L'app non si installa da sola.
- **Più tardi** nasconde l'avviso fino al giorno dopo.

Senza rete non compare nessun messaggio. Per non fare il controllo, in **Altro** spegni **Controlla aggiornamenti**; lì vedi anche la versione installata. L'app legge solo un piccolo file pubblico con il numero dell'ultima versione e non invia dati.

## Domande frequenti

1. **Dopo aver condiviso un budget ho due copie uguali sullo stesso dispositivo, o doppie nella cartella.** Di solito è un budget condiviso due volte (da due dispositivi, o rifatto dopo un'eliminazione). Tieni quello giusto (di solito il più recente): in **I miei budget** elimina l'altro **senza** la spunta «Elimina anche dalla cartella condivisa», così la cartella non cambia. Poi, sugli altri dispositivi, usa **Apri un budget condiviso**: se il budget c'è già si apre quello, senza farne un'altra copia.
2. **Ho eliminato un budget e sull'altro dispositivo è comparso «eliminato dalla cartella condivisa».** Con la spunta **Elimina anche dalla cartella condivisa** i dati spariscono dalla cartella e gli altri dispositivi smettono di sincronizzarlo, tenendo la copia che hanno. Se non volevi: dal dispositivo che ha la copia giusta tocca **Condividi di nuovo** (da un dispositivo solo, per non creare doppioni) e sugli altri riapri il budget con **Apri un budget condiviso**. Se vuoi invece liberarti della copia, **Elimina da questo dispositivo**. L'eliminazione dalla cartella non si annulla dall'app.
   ![L'avviso sul telefono con «Condividi di nuovo»](guida/eliminato_altrove.png)
   ![La finestra di eliminazione con la spunta «Elimina anche dalla cartella condivisa»](guida/elimina_budget.png)
3. **Voglio togliere un budget da un dispositivo ma tenerlo sugli altri.** Eliminalo da «I miei budget» lasciando la spunta **vuota** (di norma lo è): la cartella condivisa non si tocca.
4. **La sincronizzazione sembra ferma.** Controlla la rete, poi in **Sincronizzazione** premi **Sincronizza ora** e guarda l'orario dell'ultimo allineamento. Se hai messo o tolto la password a un budget condiviso, sugli altri dispositivi va riaperto da **Apri un budget condiviso**. Non copiare a mano i file del budget tra i dispositivi.
5. **Un'app aggiornata e una vecchia non si trovano più.** Aggiorna l'app su **tutti** i dispositivi prima di continuare a usare il budget condiviso e di scaricare dalle banche, altrimenti alcuni movimenti possono comparire due volte (vedi i nomi delle cartelle in [Sincronizzazione](#come-funziona)).
6. **Banche: compare «Da rinnovare» o «Consenso scaduto».** Il consenso con la banca vale circa 180 giorni; su un altro computer la sessione manca e va rifatta. Apri **Banche** e premi **Rinnova**: accedi di nuovo alla banca, le transazioni già scaricate non cambiano.
7. **Banche: manca la chiave o c'è «Problema con la banca».** La chiave `.pem` e l'Application ID restano su ogni computer: sul nuovo vanno importati di nuovo. Il testo dell'errore si copia dalla finestra e aiuta a capire il motivo.
8. **Un movimento della banca compare due volte.** Apri **Banche** e usa **Cerca doppioni**: confermi ogni coppia e puoi annullare.
9. **Ho dimenticato la password di un budget.** Non si può recuperare: vedi [Proteggere un budget con una password](#proteggere-un-budget-con-una-password). Se hai un'altra copia del budget non protetta (sincronizzata o esportata), riparti da quella.
10. **Ho sbagliato una modifica grossa.** **Ctrl+Z** annulla l'ultima modifica; per quelle più grandi, **Ripristina** da una copia del budget (anche quelle automatiche, ogni giorno).

## In arrivo

- Collegamento alle banche su Android e scarico automatico all'apertura.
