# Collegamento alle banche con Enable Banking

[English version](en/BANKS.md)

Ricerca e proposta del 30 novembre 2026; nel codice ING, Webank, N26 e HYPE su desktop (`DECISIONI.md` voci 41-43) e, dal 18 dicembre 2026, su Android in prova (voce 75); scarico automatico all'apertura non ancora fatto. Fonti: documentazione ufficiale su enablebanking.com/docs (reference API, Control Panel, quick start, linked accounts, pagina Italia dei mercati).

## Cosa dice la documentazione

- **Uso personale gratuito per sé:** si registra un'app in ambiente PRODUCTION e si usa "Activate by linking accounts": l'app diventa attiva in modalità *restricted* (solo i conti collegati e autorizzati), prevista per uso individuale non commerciale, senza contratto. Costi e limiti di richieste **non** compaiono nelle pagine lette: da controllare nel Control Panel e nei termini (enablebanking.com/terms, "Restriction of Use").
- **Autenticazione:** chiave RSA (openssl, 4096 bit) e certificato pubblico caricato alla registrazione. Ogni richiesta porta un JWT firmato RS256: header `kid` = id dell'app; claim `iss` = `enablebanking.com`, `aud` = `api.enablebanking.com`, `iat`, `exp` (massimo 24 ore). Il JWT si genera nell'app; la chiave privata non lascia mai il dispositivo.
- **Flusso:** `GET /aspsps?country=IT` (elenco banche, con la durata massima del consenso) → `POST /auth` (banca, `valid_until`, `redirect_url`, `state`) → si apre l'`url` nel browser → ritorno sul `redirect_url` con `code` → `POST /sessions` (restituisce `session_id` e conti con `uid` e IBAN; alcuni dati si vedono una volta sola, da salvare subito) → `GET /accounts/{uid}/balances` e `/transactions` (con `date_from`, `date_to`, `continuation_key` per le pagine).
- **Movimenti:** `entry_reference`, `transaction_amount` (importo come testo decimale), `credit_debit_indicator` (CRDT/DBIT), `status` (BOOK = contabilizzato), `booking_date`, `value_date`, `creditor`/`debtor` (nome), `remittance_information` (righe di causale), `bank_transaction_code`.
- **Consenso:** `valid_until` non può superare il massimo della banca (esempio nella reference: 180 giorni); il valore reale si legge da `/aspsps`. Per rinnovare si ripete l'autorizzazione (`/auth` + `/sessions`). Storico oltre 90 giorni: può richiedere un consenso aggiuntivo (`transactions_extended_history`).
- **Verifiche sulla reference (30 novembre), correzioni a quanto sopra:** l'IBAN del conto è in `account_id.iban`, non in un campo a sé; la chiave per movimenti e saldi è `uid`, che vale solo finché la sessione è attiva e cambia a ogni nuova sessione, mentre `identification_hash` resta uguale (è la chiave del collegamento nell'app). `entry_reference` è unico per conto, non tra conti; `transaction_id` può cambiare tra uno scarico e l'altro. `transaction_amount.amount` è un testo senza segno: il segno lo dà `credit_debit_indicator`. Stati del movimento: `BOOK`, `PDNG`, `HOLD`, `CNCL`, `RJCT`, `SCHD`, `OTHR` (si importa solo `BOOK`). `maximum_consent_validity` di `/aspsps` è in secondi. `DELETE /sessions/{id}` chiude la sessione. Errori utili: `EXPIRED_SESSION`, `REVOKED_SESSION`, `ASPSP_RATE_LIMIT_EXCEEDED`.
- **Non verificato:** limite giornaliero di accessi senza utente presente, rate limit (esiste solo il codice 429). Chiedere a support.api@enablebanking.com o provare nel form di registrazione.

## Copertura in Italia

| Banca | Esito |
|---|---|
| **ING** | **Presente** ("ING": conto corrente Arancio, Conto Arancio, carte). Nome esatto da leggere da `/aspsps?country=IT`. |
| Webank | **Presente** ("Webank", BIC WEBNITMMXXX, solo privati, in beta, consenso massimo 180 giorni). Collegabile dall'app. |
| N26 | **Presente e collegata** ("N26"), funziona dal 30 novembre. |
| Hype | **Presente e collegata** ("HYPE", in beta), funziona dal 30 novembre. |

**N26 e HYPE.** Le prime prove davano sessione `AUTHORIZED` e 0 conti; sistemato il consenso, il 30 novembre funzionano. Se una banca dà conti senza `uid`, l'app rilegge la sessione (`GET /sessions/{id}`) e, se ancora mancano, dice lo stato della sessione e quanti conti la banca ha dato senza accesso. Il codice di ritorno vale una volta sola (`ALREADY_AUTHORIZED`): si preme di nuovo «Collega banca». Beneficiari: stesse regole delle altre banche; da correggere dopo i primi scarichi veri se le descrizioni sono lunghe.

**Conti fuori budget.** ING può dare più conti (per esempio conto corrente e Conto Arancio): ognuno si collega a un conto dell'app, anche fuori budget, al collegamento o con «Cambia conto dell'app…» nel menu ⋮. I movimenti dei conti fuori budget restano senza categoria e non toccano il budget; un bonifico verso un conto nel budget diventa un trasferimento, con la categoria sulla metà nel budget (`DECISIONI.md` voce 43).

**Da abbinare.** Per ogni movimento della banca con più spese scritte a mano possibili (stesso importo, entro 5 giorni) si vedono il movimento (data, beneficiario, importo, conto, testo della banca) e le spese candidate (data, beneficiario, categoria, nota, importo, giorni di differenza) con «Abbina a questa»; la più probabile è evidenziata. «Nuovo movimento» lo aggiunge com'è, «Ignora» lo lascia fuori.

**Dicitura e riconciliazione.** Le transazioni nuove o abbinate da un movimento della banca sono riconciliate; nelle abbinate il testo della banca va in coda alla nota (`DECISIONI.md` voce 46).

**Movimenti scaricati.** In Banche, «Vedi i movimenti scaricati» elenca ogni movimento arrivato dalle banche con data, importo, beneficiario, conto, banca ed esito (abbinato a una spesa scritta a mano, a una ricorrente, nuova transazione con categoria, da abbinare, ignorato). Filtri per esito, banca e periodo; un tocco apre la transazione collegata, o ripristina un ignorato (`DECISIONI.md` voce 45).

Verifica del 30 novembre sull'elenco pubblico `https://enablebanking.com/api/aspsps?country=IT` (391 voci; ci sono anche Banco BPM, Banca Sella e illimity).

**Collegare Webank:** nella sezione Banche premere "Collega banca", scegliere Webank, accedere con le credenziali Webank e autorizzare, incollare il codice e scegliere il conto dell'app. Con l'app attivata in modalità *restricted* ("Activate by linking accounts") può servire autorizzare Webank anche dal Control Panel di Enable Banking, come fatto per ING, se la prima autorizzazione dall'app viene rifiutata.

## Architettura proposta

1. **Chiave sicura.** Nel portachiavi di sistema (libreria `flutter_secure_storage`: Keystore su Android, Secret Service su Linux, Credential Manager su Windows), mai nel database né nei budget sincronizzati con Dropbox. Anche id dell'app e sessioni vanno lì, **non** nel budget: il collegamento è per dispositivo. Il budget condiviso riceve solo le transazioni. Unica eccezione, solo se attivi «Condividi la sessione tra i miei dispositivi» in Banche (DECISIONI voce 74): la sessione e l'`uid` di ogni conto si copiano anche in file `.banca` della cartella condivisa (cifrati nei budget con password, **in chiaro** negli altri); Application ID e chiave `.pem` no, mai.
2. **Ritorno dalla banca.** `redirect_url` registrato: `https://bashbbq.github.io/duckysaving/callback`. È una pagina statica (GitHub Pages) che legge `code`, `state` ed eventuale `error` dall'indirizzo e li mostra con un pulsante "Copia", senza inviarli né salvarli. Flusso: l'app chiama `POST /auth` con un `state` casuale e apre l'`url` nel browser; dopo l'accesso alla banca la pagina mostra il codice; l'utente lo copia e lo incolla nell'app, che controlla lo `state` mostrato e chiama `POST /sessions`. Funziona uguale su Windows, Linux e Android, senza server locale. Il codice vale pochi minuti e una sola volta.
3. **Modulo isolato.** `lib/banche/`: `enable_banking.dart` (JWT con il pacchetto `cryptography`/`pointycastle`, chiamate HTTP) e logica pura in `lib/core/` (conversione importi, doppioni, regole), testabile senza rete. Importi: la stringa `"12.34"` si converte in centesimi spostando la virgola sulle cifre, mai con `double` (come per l'importazione dal foglio, voce 23).
4. **Collegamento ai conti.** Nuova tabella `collegamenti_banca` (schema versione 10): `conto_id` esistente, banca, `uid` del conto lato banca, scadenza consenso, data dell'ultimo scarico. Si crea scegliendo, per ogni conto bancario, a quale conto dell'app corrisponde. Gli importi finiscono nei conti già esistenti.
5. **Doppioni.** Ogni movimento scaricato si salva con `id_esterno` (`entry_reference`, altrimenti un hash di data, importo, causale e posizione; il `transaction_id` serve solo a riconoscere i movimenti salvati fino alla 0.1.30). Se l'id c'è già, si salta. Per le transazioni già presenti (inserite a mano o da CSV) si riusa la regola dell'importazione: stessa data e importo sul conto = già presente; importo uguale e data entro 3 giorni = abbinata e marcata con l'id, senza duplicare. Si importano solo i movimenti BOOK. Il contatore dell'hash avanza solo per le righe BOOK, così una riga PDNG identica non cambia l'id di quella contabilizzata (22 dicembre).
6. **Beneficiario e categoria in automatico.** Tabella `regole_beneficiario` (testo contenuto o nome → categoria). Se manca una regola, si usa l'ultima categoria data allo stesso beneficiario (già così nel modulo, voce 35). Senza regola né storico: nessuna categoria (resta in "Da assegnare" / "Senza categoria") e compare in un elenco "Da categorizzare" per creare la regola con un tocco. Il beneficiario è `creditor.name` per le uscite e `debtor.name` per le entrate, altrimenti la prima riga di causale.
7. **Quando.** Pulsante "Aggiorna dalla banca" e uno scarico all'apertura del budget se c'è rete; senza rete l'app funziona come sempre. Prima volta: ultimi 90 giorni. Dopo: dalla data dell'ultimo scarico meno qualche giorno di sovrapposizione. Un avviso 7 giorni prima della scadenza del consenso e un pulsante "Rinnova".
8. **Scadenza del consenso.** Dopo il massimo della banca l'utente deve ripetere l'accesso con la banca; l'app mostra "Consenso scaduto" sul conto, senza perdere i dati.
9. **Piano a tappe.** (a) Prova a mano con uno script e l'app registrata, per leggere `/aspsps?country=IT` e il `redirect_url`; (b) solo ING su desktop: JWT, collegamento, scarico, doppioni; (c) regole beneficiario → categoria e "Da categorizzare"; (d) Android; (e) le altre banche solo se risultano nell'elenco.

## Per chi usa l'app (non il proprietario)

Il collegamento è facoltativo, su desktop e su Android (in prova). L'app Enable Banking del proprietario è «restricted», solo uso personale: ogni utente si registra su Enable Banking, crea la propria applicazione PRODUCTION con redirect `https://bashbbq.github.io/duckysaving/callback`, la attiva con «Activate by linking accounts», poi in «Banche» salva l'Application ID e importa la propria chiave `.pem`. HYPE e Webank sono in beta, provate ma non garantite. Passi nella guida (sezione «Banche»).

## Cosa è stato fatto a mano (registrazione)

1. Su https://enablebanking.com/sign-in/ inserire l'email e aprire il link ricevuto (crea l'account).
2. Nel Control Panel (https://enablebanking.com/cp/applications) premere "Register", ambiente **PRODUCTION**, nome DuckySaving. Lasciare generare la chiave dal browser: scarica un file `.pem` con nome uguale all'id dell'app. **Conservarlo e non condividerlo né metterlo nel repository.** Compilare i campi richiesti (descrizione, email, indirizzi privacy e termini: bastano pagine segnaposto personali).
3. Come redirect è registrato `https://bashbbq.github.io/duckysaving/callback` (fatto; app id `<ID-APP>`, ambiente PRODUCTION, servizio Account Information, attivata collegando ING).
4. Premere "Activate by linking accounts" e autorizzare ING dall'app o dal sito di ING (accesso con le credenziali ING come di consueto).
5. Conservare l'**id dell'app** (non la chiave). La chiave `.pem` si importa solo nell'app, in locale.
6. Webank, N26 e HYPE confermate nell'elenco `/aspsps?country=IT`.

## Rischi

- Consenso a scadenza breve: serve una riautorizzazione periodica.
- Il collegamento "personale" è per i soli conti collegati; non va usato per terzi.
- Limiti giornalieri non verificati.
- La pagina di ritorno dipende da GitHub Pages: se non risponde, il codice si legge comunque dall'indirizzo nella barra del browser (`?code=...`).

## Callback proprio

L'indirizzo di ritorno è modificabile in «Banche» (portachiavi del dispositivo, solo https, ripristinabile; predefinito il callback del progetto). Modello della pagina in `docs/modello-callback/`; passi nella guida, «Usare il tuo callback».

- **Scarico lungo (22 dicembre 2026):** i movimenti si leggono a pagine (`continuation_key`); se dopo 100 pagine ce n'è ancora una, `movimenti` lancia un `ErroreBanca` e lo scarico non risulta riuscito, invece di dare un elenco parziale.
