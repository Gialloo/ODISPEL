#!/usr/bin/env python3
"""Genera le pagine dei giochi del sito: sito/giochi/index.html e sito/giochi/<id>/index.html.
Uso: python3 sito/strumenti/pagine_giochi.py   (dalla cartella del repository)
Per aggiornare una versione si cambiano i dati qui sotto e si rilancia lo script."""
import html, pathlib

SITO = pathlib.Path(__file__).resolve().parent.parent
RAW = "https://github.com/Gialloo/ODISPEL/raw/"

GIOCHI = [
    dict(id="v3", nome="OFFICIAL DEMO", sotto="Atto 1 · il gioco ufficiale", colore="#35f2e1",
         versione="0.67.0", data="6 dicembre 2026", stato="Demo ufficiale",
         breve="Il gioco di ruolo 3D a turni, notte urbana e neon. È quello che va su itch.",
         testo=["Si esplora la città di notte, si parla con la squadra e in battaglia si decide chi protegge chi: turni, Break col vetro che si rompe, reazioni, Ultimate, la chat in diretta di Rio. Dalla 0.67.0 il quartiere ha anche musica e voci nei dialoghi.",
                "Questa demo racconta l'atto 1 com'era prima del canone di novembre: Echo, la piazza alle 2:58 e la notte della cupola."],
         punti=["Prologo e primi capitoli, circa 30–40 minuti", "Pensato per il telefono, gira anche su PC", "Battaglie a turni con Break, reazioni e Ultimate"],
         foto=[("battaglia", "Il turno di Saul contro il Distributore"), ("tutti_addosso", "Tutti addosso: fermo immagine e chat in diretta"), ("rosso_fisso", "Capitolo 1, Rosso fisso: verso l'Incrocio Nove"), ("semaforo", "Il Semaforo blocca la strada"), ("echo", "Echo, la telecamera che parla"), ("rio", "Prologo, piazza centrale alle 3:00")],
         file=[("Android", "APK · 58 MB", RAW + "claude/v3-prologo/releases/OFFICIAL%20DEMO%20ODISPEL%20mobile%20v.0.67.0.apk"),
               ("PC Windows", "ZIP · 69 MB", RAW + "claude/v3-prologo/releases/OFFICIAL%20DEMO%20ODISPEL%20pc%20v0.67.0.zip")],
         web="Nel browser: tocca o clicca per iniziare. Sul telefono va meglio l'app."),
    dict(id="capitolo1", nome="Capitolo 1", sotto="Demo in stile Persona", colore="#ff4d5e",
         versione="0.11.0", data="16 novembre 2026", stato="Prova",
         breve="La demo che segue il canone di novembre: Lance in ricognizione, l'incontro con Rio, il nido.",
         testo=["Lance indaga per conto suo e in un vicolo trova Rio, chino tra i resti. Poi il quartiere con il gruppo, il cambio di chi guida, le tracce nascoste e il nido, fino al boss Cuore del Nido.",
                "Interfaccia a ritagli e vignette, scontri in tempo reale con carica, CROLLO e cambio rapido. Il Saul 3D è quello nuovo."],
         punti=["Segue il canone di novembre", "Scontri in tempo reale con carica e CROLLO", "Telefono e PC"],
         foto=[("dialogo", "Saul: «Dico la verità e non mi crede nessuno»"), ("trittico", "Il trittico della squadra"), ("esplorazione", "Esplorazione con il Saul nuovo"), ("scontro", "Scontro: tieni premuto per caricare"), ("titolo", "La schermata del titolo")],
         file=[("Android", "APK · 32 MB", "../../download/ODISPEL_Capitolo1_0.11.0.apk"),
               ("PC Windows", "ZIP · 43 MB", "../../download/ODISPEL_Capitolo1_0.11.0_PC.zip")],
         web="Nel browser: clicca per iniziare. Tieni premuto per caricare il colpo."),
    dict(id="carte", nome="Digital TCG", sotto="Gioco di carte collezionabili", colore="#ffc23d",
         versione="1.3", data="9 dicembre 2026", stato="Prova",
         breve="Gioco di carte digitale a turni: tre Leader, sessanta carte, buste da aprire e mazzi da costruire.",
         testo=["Scegli un Leader tra Razor, Varen e Nyx e sfida la CPU a tre difficoltà. Si gioca con Energia che cresce ogni turno, combattimenti secchi (l'attacco supera la difesa ed elimina), Block coperti, Reazioni e tre Sigilli da rompere per vincere.",
                "Ogni partita dà crediti, i crediti comprano buste da cinque carte con rarità e versioni speciali, e con la collezione si costruiscono mazzi nuovi. Tutto offline, niente soldi veri. Nomi e illustrazioni sono provvisori: il legame con l'universo ODISPEL arriverà dopo."],
         punti=["Tre Leader e tre mazzi iniziali", "Buste, collezione e deck builder", "PC, Android e browser"],
         foto=[("battaglia", "Il tuo turno: mosse disponibili evidenziate e carta ingrandita a sinistra"), ("attacco", "Scegli chi attaccare: l'esito si vede prima"), ("schiera", "La carta scelta si legge ingrandita a sinistra"), ("block", "Un banner al centro spiega ogni fase: qui il Block"), ("menu", "Il menu con i tre Leader"), ("busta", "Una busta appena aperta: tocca per girare le carte"), ("collezione", "La collezione con i filtri"), ("mazzo", "Il deck builder"), ("risultati", "Fine partita: crediti guadagnati")],
         file=[("Android", "APK · 27 MB", "../../download/DigitalTCG_1.3_Android.apk"),
               ("PC Windows", "ZIP · 39 MB", "../../download/DigitalTCG_1.3_PC.zip")],
         web="Nel browser: trascina le carte sul campo e i combattenti sui nemici, oppure tocca. Il primo caricamento pesa circa 40 MB; i salvataggi restano nel browser."),
    dict(id="overload", nome="OVERLOAD", sotto="Laboratorio di combattimento", colore="#2fd27f",
         versione="0.19.0", data="14 novembre 2026", stato="Esperimento",
         breve="Action roguelite in terza persona: un'arena, un'arma che cambia forma, ondate infinite.",
         testo=["Un protagonista, un'arena e un'arma che cambia forma da sola: BLADE, IMPACT e VECTOR. Si fanno punti con abbattimenti e combo, ondata dopo ondata, finché l'indicatore OVERLOAD non esplode.",
                "È un progetto separato da ODISPEL, nato per provare un combattimento d'azione: il gameplay prima di tutto."],
         punti=["Ondate infinite e punteggio", "Tre forme dell'arma", "Telefono prima di tutto"],
         foto=[("ondata", "Prima ondata: l'arma in forma BLADE"), ("menu", "La schermata iniziale nell'arena")],
         file=[("Android", "APK · 26 MB", RAW + "OVERLOAD/releases/OVERLOAD%20mobile%20v0.19.0.apk"),
               ("PC Windows", "ZIP · 36 MB", RAW + "OVERLOAD/releases/OVERLOAD%20pc%20v0.19.0.zip")],
         web="Nel browser: WASD per muoverti, clic per attaccare (tieni premuto per il colpo pesante), SPAZIO, SHIFT o tasto destro, Q e TAB."),
    dict(id="v2", nome="Test V2", sotto="Il gioco a turni 2D", colore="#a85cff",
         versione="0.29.1", data="18 ottobre 2026", stato="Archivio",
         breve="La versione prima della V3: battaglia a turni 2D, mappa da esplorare, storia, PvP e co-op.",
         testo=["Un gioco a turni 2D completo, con la battaglia nuova (HUD a pennellate, turni per velocità, ultimate) e una mappa 2.5D con otto zone e 47 scoperte. Ci sono la storia, il reclutamento, il PvP, il Ciclo infinito e la Spedizione in co-op.",
                "Oggi è un archivio: le sue meccaniche migliori sono passate nella V3. I personaggi non sono quelli del canone attuale."],
         punti=["Storia, PvP, Ciclo infinito, Spedizione", "24 operatori e 18 boss", "Telefono e PC"],
         foto=[("menu", "Il menu delle missioni"), ("intro", "CAM-07, il parcheggio di Park 3")],
         file=[("Android", "APK · 35 MB", RAW + "claude/battaglia-v2/releases/ODISPEL%20mobile%20v.0.29.1.apk"),
               ("PC Windows", "ZIP · 46 MB", RAW + "claude/battaglia-v2/releases/ODISPEL%20pc%20v0.29.1.zip")],
         web="Nel browser il gioco da solo funziona; il multiplayer online potrebbe non collegarsi."),
    dict(id="action", nome="ODISPEL Action", sotto="Prototipo action RPG", colore="#5468ff",
         versione="fase B", data="19 ottobre 2026", stato="Prototipo",
         breve="Un action RPG in terza persona: per ora movimento, salto, schivata e telecamera.",
         testo=["La prima prova di un ODISPEL d'azione in terza persona, pensato per telefono e PC e pronto in futuro per il co-op: corsa, salto, schivata, telecamera e comandi touch in un'arena nel parcheggio.",
                "È un prototipo: il personaggio è ancora una capsula e non c'è ancora il combattimento."],
         punti=["Movimento, salto, schivata e telecamera", "Comandi touch", "Combattimento nella prossima fase"],
         foto=[("parcheggio", "L'arena di prova nel parcheggio")],
         file=[("Android", "APK di prova · 27 MB", "../../download/ODISPEL_Action_faseB_debug.apk")],
         web="Nel browser: WASD per muoverti, SPAZIO salta, SHIFT schiva, clic per la telecamera."),
]

e = html.escape
TESTA = """<!doctype html>
<html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>{titolo}</title><meta name="description" content="{desc}"><meta name="theme-color" content="#060a16">
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'%3E%3Crect width='32' height='32' fill='%23060a16'/%3E%3Crect x='10' y='10' width='12' height='12' fill='%2335f2e1' transform='rotate(45 16 16)'/%3E%3C/svg%3E">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Dela+Gothic+One&display=swap" rel="stylesheet">
<link rel="stylesheet" href="{base}giochi/giochi.css"></head><body>
<header class="top"><div class="in"><a class="logo" href="{base}"><i></i>ODISPEL</a><nav><a href="{base}">Home</a><a href="{base}giochi/">Giochi</a></nav></div></header>
"""
FONDO = """<footer><div class="in"><a class="logo" href="{base}"><i></i>ODISPEL</a><nav><a href="{base}">Home</a><a href="{base}giochi/">Tutti i giochi</a><a href="https://github.com/Gialloo/ODISPEL">Codice</a></nav><span>Un'opera di Gianluca</span></div></footer>
</body></html>
"""


def carta(g, base):
    return (f'<a class="card" href="{base}giochi/{g["id"]}/" style="--c:{g["colore"]}">'
            f'<img src="{base}img/{g["id"]}/{g["foto"][0][0]}.webp" alt="" loading="lazy" width="1280" height="720">'
            f'<span class="stato">{e(g["stato"])}</span><h3>{e(g["nome"])}</h3><p>{e(g["breve"])}</p>'
            f'<span class="ver">{e(g["versione"])} · {e(g["data"])}</span></a>')


def elenco():
    base = "../"
    corpo = (TESTA.format(titolo="Giochi · ODISPEL", desc="Tutti i giochi di ODISPEL: da scaricare o da giocare nel browser.", base=base)
             + '<main class="band"><div class="in"><div class="kick">Giochi</div><h1>Tutti i giochi di ODISPEL</h1>'
             + '<p class="lead">Sei giochi, sei prove dello stesso mondo. Si scaricano per Android e PC, e si giocano anche qui nel browser.</p>'
             + '<div class="grid">' + "".join(carta(g, base) for g in GIOCHI) + '</div>'
             + '</div></main>'
             + FONDO.format(base=base))
    (SITO / "giochi" / "index.html").write_text(corpo, encoding="utf-8")


def pagina(g):
    base = "../../"
    foto = "".join(f'<figure><img src="{base}img/{g["id"]}/{f}.webp" alt="{e(c)}" loading="lazy" width="1280" height="720"><figcaption>{e(c)}</figcaption></figure>' for f, c in g["foto"])
    file = "".join(f'<a class="btn g" href="{u}">{e(n)}<small>{e(s)}</small></a>' for n, s, u in g["file"])
    altri = "".join(carta(x, base) for x in GIOCHI if x is not g)
    corpo = (TESTA.format(titolo=f'{g["nome"]} · ODISPEL', desc=g["breve"], base=base)
             + f'<main style="--c:{g["colore"]}"><section class="hero band"><div class="in">'
             + f'<div><div class="kick">{e(g["sotto"])}</div><h1>{e(g["nome"])}</h1><p class="lead">{e(g["breve"])}</p>'
             + f'<div class="row"><a class="btn p" href="{base}gioca/{g["id"]}/">Gioca nel browser</a>{file}</div>'
             + f'<p class="meta">{e(g["stato"])} · versione {e(g["versione"])} · {e(g["data"])}</p><p class="meta">{e(g["web"])}</p></div>'
             + f'<img class="shot" src="{base}img/{g["id"]}/{g["foto"][0][0]}.webp" alt="{e(g["foto"][0][1])}" width="1280" height="720"></div></section>'
             + '<section class="band"><div class="in two"><div>' + "".join(f"<p>{e(t)}</p>" for t in g["testo"]) + '</div>'
             + '<ul class="feat">' + "".join(f"<li>{e(p)}</li>" for p in g["punti"]) + '</ul></div></section>'
             + f'<section class="band"><div class="in"><h2>Schermate</h2><div class="gal">{foto}</div></div></section>'
             + f'<section class="band"><div class="in"><h2>Gli altri giochi</h2><div class="grid">{altri}</div></div></section></main>'
             + FONDO.format(base=base))
    d = SITO / "giochi" / g["id"]
    d.mkdir(parents=True, exist_ok=True)
    (d / "index.html").write_text(corpo, encoding="utf-8")


def home():
    p = SITO / "index.html"
    s = p.read_text(encoding="utf-8")
    a, b = "<!--GIOCHI-->", "<!--/GIOCHI-->"
    i, j = s.index(a) + len(a), s.index(b)
    p.write_text(s[:i] + "".join(carta(g, "") for g in GIOCHI) + s[j:], encoding="utf-8")


if __name__ == "__main__":
    home()
    elenco()
    for g in GIOCHI:
        pagina(g)
    print("pagine create:", 1 + len(GIOCHI))
