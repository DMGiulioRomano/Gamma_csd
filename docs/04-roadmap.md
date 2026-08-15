# 04 — Roadmap

Sette fasi. Le prime tre sono fatte e verificate; dalla quarta in poi e'
lavoro previsto. Ogni fase ha un criterio di accettazione verificabile, non
una descrizione.

Le fasi 1-5 portano alla parita' funzionale con GAMMA. Le fasi 6 e 7 sono
opzionali e vanno decise dopo aver usato il motore su un pezzo intero.

---

## Fase 0 — Ricognizione — FATTA

Verificare che Csound sappia fare le cose necessarie, prima di progettarci
sopra. Sedici capacita' provate con `.csd` minimi; sette trappole trovate.

Esito in [01-capacita-csound](01-capacita-csound.md).

**Accettazione:** ogni riga della tabella delle capacita' e' stata eseguita. OK

## Fase 1 — Fondamenta — FATTA

Schema della maschera, primitive stocastiche, interpolazione, modelli
temporali, ripartizione dei numeri di f-table, seme.

File: `orc/00-config.orc`, `orc/01-tables.orc`, `orc/10-rand.udo`,
`orc/11-mask.udo`, `orc/12-onsets.udo`, `orc/13-rhythm.udo`.

**Accettazione:** `make check` passa; `gChoiceT` su pesi `[0.1, 0.1, 0.8]`
restituisce il terzo valore nell'80% di 1000 estrazioni. OK (misurato 80.2%)

## Fase 2 — DSP ereditata — FATTA

Portare da GAMMA `eventoSonoro`, `Voce`, `initIsoAmp`, `GenPythagFreqs`,
`calcFrequenza`, `NonlinearFunc`. Una sola modifica: `Voce` calcola le
posizioni dal pattern ritmico invece di leggerle da una seconda f-table,
eliminando `rhythm_table_map` e la convenzione `pos_tab = ritmi_tab + 1`.

**Accettazione:** il suono e' quello di GAMMA. Da verificare all'ascolto —
il confronto A/B automatico e' la fase 5.

## Fase 3 — Verticale completa — FATTA

`gammaLayer`, `gammaSezione`, `gammaInit`, `gammaCfg`, e la sezione I di
`Gamma.yaml` tradotta in `score/Gamma.orc`.

**Accettazione:** `make quick` produce un WAV non silenzioso senza errori, e
due esecuzioni con lo stesso seme danno lo stesso `render/eventi.csv`.

OK: 1312 voci, 154 s, picco 0.727/0.618, 0 errori, md5 identico con `SEED=42`
e diverso con `SEED=7`.

## Fase 4 — Parita' di funzioni

Quello che GAMMA fa e il motore ancora non fa.

1. **`offset_inizio` fra sezioni**: gia' implementato in `gammaSezione`, mai
   esercitato — la sezione I ha offset 0. Serve una partitura con offset
   negativo (le sezioni II-VI di `Gamma.yaml` ne hanno).
2. **`timing_model: breakpoint`**: `gOnsetsBrk` e' scritto ma non ha ancora
   una partitura che lo usi.
3. **`solo` / `veteranMode`**: da implementare come macro `$SOLO` nel file di
   partitura ([02-architettura](02-architettura.md#7-rendering-parziale)).
   Nota: nel Python `solo` non funziona affatto, vive in codice morto
   ([00-analisi](00-analisi-python.md#4-bug-e-fragilita-trovati-leggendo)).
4. **`ottava_arrivo` / `registro_arrivo` assoluti**: il ramo esiste in
   `gammaLayer`, nessuna partitura lo esercita.
5. **`usa_safety_buffer: false`** deve arrivare davvero a `Voce`. Nel Python
   `p20` vale sempre 1 per un bug; qui il valore e' quello vero, quindi il
   comportamento cambierà rispetto a GAMMA — è una correzione, e va ascoltata.

**Accettazione:** una partitura di prova esercita tutti e cinque i percorsi e
`render/eventi.csv` mostra i valori attesi.

## Fase 5 — Porting di Gamma e confronto

Tradurre le sei sezioni di `Gamma.yaml` (attualmente c'e' solo la I) e
confrontare il risultato con la pipeline Python.

Il confronto non puo' essere sull'audio: i due sistemi sorteggiano in modo
diverso e non c'e' un seme condiviso. Si confrontano le **distribuzioni**, su
qualche centinaio di realizzazioni per parte:

| Grandezza | Tolleranza |
|---|---|
| numero di voci per layer | ±5% sulla media |
| istogramma di `ottava`, `registro` | Kolmogorov-Smirnov, p > 0.05 |
| media e varianza di `durata_armonica` | ±2% |
| durata totale del pezzo | ±0.1 s |
| onset della prima e ultima voce per layer | ±0.1 s |

Il Python emette gia' dati confrontabili: le righe `i "Voce"` dei `.csd`
generati sotto `composizioni_generate/csd/layers/`. Il motore emette
`render/eventi.csv`. Serve uno script di confronto, che vive fuori dal motore
e non e' una dipendenza del rendering.

**Accettazione:** tutte le righe della tabella entro tolleranza; le divergenze
attese di [05-divergenze](05-divergenze-e-rischi.md) sono le uniche a
comparire.

## Fase 6 — opzionale — Partiture in YAML

Solo se, dopo aver scritto `Gamma.orc` per intero, il DSL Csound risulta
scomodo abbastanza da giustificare un binario da compilare.

External in C che parsifica YAML e riempie gli i-array del motore:
firma e costi in
[03-udo-macro-external 4.2](03-udo-macro-external.md#42-dove-conviene-e-solo-li).
Il motore non cambia: cambia solo chi riempie le maschere.

**Accettazione:** `yaml/Gamma.yaml` di GAMMA, invariato, produce lo stesso
`eventi.csv` di `score/Gamma.orc` a parita' di seme.

## Fase 7 — opzionale — Csound 7

Csound 7 introduce le **struct**, che eliminerebbero lo schema a slot: una
maschera diventerebbe un tipo con campi nominati, e le macro `$MRANGE` e
compagnia sparirebbero a favore di assegnazioni dirette.

Da valutare quando Csound 7 sara' la versione installata di default sulle
macchine di lavoro. Il motore attuale ha come bersaglio **Csound 6.18**; la
compatibilita' con la 7 va verificata prima, non assunta.

**Accettazione:** stesso `eventi.csv` a parita' di seme fra 6.18 e 7.

---

## Stato

| Fase | Stato |
|---|---|
| 0 Ricognizione | fatta |
| 1 Fondamenta | fatta |
| 2 DSP ereditata | fatta, ascolto comparativo da fare |
| 3 Verticale completa | fatta |
| 4 Parita' di funzioni | da fare |
| 5 Porting e confronto | da fare |
| 6 YAML via external | opzionale, da decidere |
| 7 Csound 7 | opzionale, da decidere |
