# Sito ufficiale di ODISPEL

Si pubblica da solo su GitHub Pages, all'indirizzo https://gialloo.github.io/ODISPEL/, con il workflow `.github/workflows/sito.yml`, ogni volta che cambia questa cartella o il gioco V3 sul branch principale (o a mano da Actions).

- `index.html`: la home, con immagini in `img/`.
- `giochi/`: una pagina per ogni gioco (OFFICIAL DEMO, Capitolo 1, OVERLOAD, Test V2, ODISPEL Action, Digital TCG) e l'elenco. Si generano con `python3 sito/strumenti/pagine_giochi.py`, che aggiorna anche le schede dei giochi nella home: per una versione nuova si cambiano i dati in cima allo script e lo si rilancia.
- `gioca/<gioco>/` non sta nel repository: il workflow esporta ogni gioco per il browser (Godot 4.7.2, modello Web senza thread) dal suo branch, con il preset aggiunto da `strumenti/preset_web.py`.
- `download/`: i file dei giochi che non hanno una cartella `releases/` nel repository (Capitolo 1 0.11.0, ODISPEL Action fase B e Digital TCG 1.0).
- Il modulo «Avvisami» non salva ancora le mail: serve un servizio esterno, da scegliere con l'autore.
