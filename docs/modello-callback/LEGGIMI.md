# Modello di callback

`callback.html` è la pagina di ritorno di Enable Banking: legge `code`, `state` ed `error` dall'indirizzo e mostra il codice da copiare, senza inviare né salvare nulla (nessuna dipendenza).

1. Mettila su un hosting statico https (GitHub Pages: pubblica il file in un repository, attiva Pages, l'indirizzo è `https://<utente>.github.io/<repository>/callback.html`).
2. Registra quell'indirizzo come redirect URL in Enable Banking.
3. Inseriscilo in DuckySaving, «Banche», «Indirizzo di ritorno».

---

`callback.html` is the Enable Banking return page: it reads `code`, `state` and `error` from the address and shows the code to copy, sending and saving nothing (no dependencies). Host it on static https hosting (GitHub Pages: publish the file in a repository, enable Pages, the address is `https://<user>.github.io/<repository>/callback.html`), register that address as redirect URL in Enable Banking, then enter it in DuckySaving under «Banks», «Return address».
