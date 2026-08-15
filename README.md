# Gamma_csd

Motore di composizione e sintesi interamente in Csound. Migrazione di
[GAMMA](https://github.com/DMGiulioRomano/GAMMA), dove lo stesso lavoro era
diviso fra un composer Python di 1911 righe e sette processi Csound
concatenati da file WAV intermedi.

Una dipendenza: `csound` (6.18+).

## Uso

```bash
make quick     # prova: 48 kHz, seme fisso 42, dump degli eventi in CSV
make render    # pezzo completo a 96 kHz -> render/Gamma.wav
make dump      # sola composizione, nessun audio -> render/eventi.csv
make check     # controllo sintattico dell'orchestra
make clean
```

Parametri:

```bash
make render SR=48000 SEED=1234 OUT=render/prova.wav
```

`SEED=0` prende il seme dall'orologio (il comportamento di GAMMA);
qualunque altro valore rende la realizzazione ripetibile.

## Com'e' fatto

```
gamma.csd            punto di ingresso
orc/00-config.orc    costanti, schema della maschera, macro
orc/01-tables.orc    inviluppi e pattern ritmici (ex tables.yaml)
orc/1x-*.udo         libreria: caso, maschere, onset, ritmi, intonazione, dinamiche
orc/2x-*.orc         DSP: eventoSonoro, Voce (ereditati da GAMMA)
orc/3x-*.udo         motore: gammaLayer, gammaSezione
score/Gamma.orc      la partitura
```

Dettagli in [docs/02-architettura.md](docs/02-architettura.md).

## Stato

Fasi 0-3 della [roadmap](docs/04-roadmap.md) completate e verificate: il
motore genera e renderizza la sezione I di `Gamma.yaml` in un solo passaggio.

| | |
|---|---|
| Voci generate | 1312 |
| Durata | 154 s |
| Tempo della sola composizione (`make dump`) | 0.11 s |
| Picco L/R | 0.727 / 0.618 |
| Errori | 0 |
| Riproducibilita' | `eventi.csv` identico a parita' di seme |

Mancano le sezioni II-VI della partitura, il rendering parziale
(`solo`), e il confronto statistico con la pipeline Python: fasi 4 e 5.

## Documentazione

| | |
|---|---|
| [00 — Analisi del Python](docs/00-analisi-python.md) | inventario funzione per funzione, destino di ognuna, sette bug trovati nell'originale |
| [01 — Capacita' di Csound](docs/01-capacita-csound.md) | cosa e' stato verificato, sette trappole e come sono state aggirate |
| [02 — Architettura](docs/02-architettura.md) | schema della maschera, generatore, partitura come DSL |
| [03 — UDO, macro, external](docs/03-udo-macro-external.md) | criteri di scelta, e quando conviene scrivere opcode in C |
| [04 — Roadmap](docs/04-roadmap.md) | sette fasi con criteri di accettazione |
| [05 — Divergenze e rischi](docs/05-divergenze-e-rischi.md) | dove il suono cambiera' rispetto a GAMMA, e perche' |

## Cosa cambia rispetto a GAMMA

| | GAMMA | Gamma_csd |
|---|---|---|
| Dipendenze | Python 3.11, numpy, pyyaml, matplotlib, seaborn, csound, soxi | csound |
| Processi per rendering | 1 Python + N Csound (uno per layer, uno per sezione, uno finale) | 1 |
| File intermedi | `.csd` generati, WAV per layer, WAV per sezione, `visual_cache.json` | nessuno |
| Serializzazione degli eventi | parametri -> stringa di score tabulata -> riparsing | `schedule` diretto |
| Partitura | YAML | Csound (`score/*.orc`) |
| Riproducibilita' | nessuna | seme esplicito |
| Plot PDF | integrato | fuori dal motore, alimentato da `render/eventi.csv` |

Il costo di questa migrazione e' la partitura in YAML, che diventa codice
Csound. La valutazione di quando e come riaverla — un external in C — sta in
[docs/03](docs/03-udo-macro-external.md#4-external-in-c) ed e' opzionale.

## Autore

Giulio Romano De Mattia
