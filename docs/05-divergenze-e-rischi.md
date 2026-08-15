# 05 — Divergenze dal Python e rischi

---

## 1. Divergenze volute

Punti in cui il motore Csound **non** riproduce il comportamento del Python,
per scelta. Ognuno cambia il suono: vanno ascoltati prima di considerarli
acquisiti.

### 1.1 I parametri categoriali non si interpolano piu' a valori intermedi

Nel Python un `value` numerico veniva sempre interpolato linearmente, anche
quando il numero era un'etichetta. Conseguenze reali su `Gamma.yaml`:

- `nonlinear_mode` da 1 a 0 produceva 0.4, 0.7, ... `NonlinearFunc` confronta
  con `==` e faceva quindi cadere tutto nel ramo di default (modo 3, caos
  vero), che non era nessuno dei due modi chiesti;
- `senso_movimento` da -1 a +1 passava per 0, e
  [`eventoSonoro`](../orc/20-eventoSonoro.orc) mappa 0 su 1.

Ora questi parametri transiscono con probabilita' crescente fra i due valori
dichiarati ([02-architettura](02-architettura.md#numerico-contro-categoriale)).
**La texture ritmica dei layer con `nonlinear_mode` interpolato cambiera'.**

### 1.2 `usa_safety_buffer: false` ha effetto

Nel Python il p-field `p20` di `Voce` valeva sempre 1, per un bug
([00-analisi punto 4](00-analisi-python.md#4-bug-e-fragilita-trovati-leggendo)):
il troncamento degli eventi a fine sezione era sempre attivo, anche nei layer
che avevano chiesto esplicitamente di non averlo.

Ora il flag arriva. I layer di `Gamma.yaml` con `usa_safety_buffer: false`
("scintillii", "Nubi sparsissime", "Nubi Sparse", "sciame") **suoneranno piu'
lunghi**, sconfinando nella sezione successiva come la partitura chiedeva.

### 1.3 La distribuzione dei range e' dichiarata, non dedotta dal tipo

Nel Python `range: [24, 32]` dava interi e `range: [0.8, 4]` continui, perche'
il codice guardava `isinstance(min_val, int)`. Scrivere `[24.0, 32]` invece di
`[24, 32]` cambiava la distribuzione senza che nulla lo segnalasse.

Ora si sceglie: `$MRANGEI` intero, `$MRANGE` continuo. La traduzione di
`Gamma.yaml` in `score/Gamma.orc` conserva il comportamento originale caso per
caso, ma **e' un punto da verificare a ogni sezione tradotta**.

### 1.4 `rallentando` non e' piu' silenziosamente ignorato

`Gamma.yaml:384` usa `timing_model: rallentando`, che il Python non conosce e
tratta come lineare. Il DSL Csound ha `$TM_RITARDANDO` e non ha un modo di
scrivere un nome inesistente senza errore di compilazione. Quel layer va
tradotto decidendo cosa si intendeva: lineare (com'e' suonato finora) o
ritardando (come sembra scritto).

### 1.5 Il seme e' esplicito

`--omacro:SEED=n` rende una realizzazione ripetibile. `SEED=0` mantiene il
comportamento del Python (seme dall'orologio).

## 2. Divergenze non volute — da sorvegliare

### 2.1 La gaussiana non e' la stessa

`np.random.normal(loc, scale)` e' una normale vera, senza limiti.
`gauss:i(k)` di Csound genera valori in circa `[-k, k]`.
[`gNormal`](../orc/10-rand.udo) usa `gauss:i(std*3)/3`, che approssima una
normale con deviazione `std` troncata a circa 3 sigma.

Effetto: le code sono tagliate. Su `registro: { mean: 25, std: 25 }`
(`Gamma.yaml:193`) il Python produceva occasionali valori estremi poi clippati
a [1, 50]; qui gli estremi sono meno frequenti.

**Da misurare nella fase 5**, confrontando gli istogrammi. Se la differenza
conta musicalmente, la soluzione e' una Box-Muller in UDO — quattro righe.

### 2.2 L'ordine delle chiamate al PRNG e' diverso

Anche a parita' di distribuzioni, la *sequenza* dei sorteggi non coincide con
quella del Python. Non e' un problema di correttezza — nessuno dei due ordini
e' quello giusto — ma significa che **non esiste un confronto A/B evento per
evento**. Il confronto e' statistico, per questo la fase 5 e' scritta in
termini di distribuzioni e non di diff.

### 2.3 Le stesse UDO su tutti i layer

Nel Python ogni layer veniva generato da un'istanza `GenerativeComposer`
diversa in `execute_layer_rendering_and_collect_data`, ognuna con il proprio
`id_comp_counter` che ripartiva da 1. Qui `gi_id_comp` e' globale e cresce per
tutto il pezzo, quindi gli `id_comp` non coincidono con quelli dei log di
GAMMA. E' solo un identificativo di debug, ma i log non sono confrontabili
riga per riga.

## 3. Rischi aperti

| Rischio | Probabilita' | Impatto | Mitigazione |
|---|---|---|---|
| Il DSL Csound risulta troppo scomodo per comporre | media | alto: si torna a un preprocessore | Fase 5 su tutta `Gamma.yaml` prima di decidere. Se scomodo, fase 6 (external YAML) |
| Il suono divergerà in modo udibile per 1.1 e 1.2 | alta | medio | Sono correzioni di bug, non regressioni: vanno ascoltate e accettate o annullate esplicitamente |
| Csound 7 rompe la compatibilita' | media | medio | Bersaglio dichiarato: 6.18. Verifica prima di migrare, non dopo |
| Il pezzo intero satura la memoria | bassa | alto | 50 000 eventi provati senza degrado; `Gamma` completa ne avra' qualche decina di migliaia |
| Perdita del plot PDF | certa nel breve | medio | `render/eventi.csv` contiene tutto il necessario. Il plotter diventa uno script esterno che legge un CSV, non piu' accoppiato al composer |
| `GenPythagFreqs` con bubble sort O(n²) | bassa | basso | 200 000 confronti una volta sola all'avvio. Riscrivibile con `sorta` quando dara' fastidio |

## 4. Cosa NON e' stato migrato, e non lo sara'

- **Il plot PDF multipagina** (`CompositionDebugger`, ~470 righe). Csound non
  fa PDF. Sostituito dal dump CSV.
- **`visual_cache.json`** e tutta la logica di merge fra dati freschi e in
  cache. Esisteva per non ricalcolare i layer non modificati; ora il calcolo
  costa un secondo.
- **L'assemblaggio multilivello** (layer -> sezione -> pezzo con `diskin2`).
  In un passaggio unico e' la somma dei segnali.
- **`generate_silent_wav`.** Un layer senza eventi non schedula nulla.
- **Apertura automatica del file finale** (`open` / `xdg-open`). Non e'
  lavoro del motore.
