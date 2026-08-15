# 03 — UDO, macro, o external in C

Csound offre tre livelli di astrazione. Sceglierne uno a caso e' il modo piu'
rapido per ottenere codice illeggibile. Questi sono i criteri usati nel motore,
e la valutazione della quarta strada — scrivere una libreria di opcode in C.

---

## 1. Criterio

| Serve... | Strumento |
|---|---|
| calcolare un valore, con logica e cicli | **UDO** |
| dare un nome a una costante o a un indice | **macro senza argomenti** |
| scrivere piu' statement con la stessa forma, variandone i pezzi | **macro con argomenti** |
| generare audio o essere schedulato nel tempo | **instr** |
| quello che Csound non sa fare, o fa male | **external in C** |

La regola operativa: una macro con argomenti che contiene logica va
riscritta come UDO. Una macro puo' solo *espandersi*, non decidere; se il
corpo ha bisogno di un `if`, quel codice sta nel posto sbagliato.

## 2. UDO — il caso normale

Nel motore sono UDO tutte le funzioni pure:
[`gRandInt`](../orc/10-rand.udo), [`gChoiceT`](../orc/10-rand.udo),
[`gMaskLerp`](../orc/11-mask.udo), [`gMaskGet`](../orc/11-mask.udo),
[`gGenOnsets`](../orc/12-onsets.udo), [`gammaLayer`](../orc/30-layer.udo),
[`gammaSezione`](../orc/31-partitura.udo).

Vincoli scoperti sul campo, tutti in
[01-capacita](01-capacita-csound.md#2-trappole-trovate-e-come-il-motore-le-evita):

- **dichiarare sempre almeno un'uscita a i-rate**, anche fittizia, o la UDO
  viene compilata a k-rate e il corpo rieseguito a ogni ciclo di controllo;
- **un solo `xout`**: niente uscite anticipate;
- gli array passano bene sia in ingresso (`i[]`) sia in uscita, e le UDO si
  annidano senza problemi.

Il prefisso `g` (`gMaskGet`, `gRandInt`) distingue le UDO del motore dagli
opcode di Csound. Non e' cosmesi: senza namespace, un nome come `Interp` — che
[`15-dynamics.orc`](../orc/15-dynamics.orc) definisce, ereditato da GAMMA — e'
esposto a collisioni con qualunque libreria di terze parti che si includa.

## 3. Macro — solo forma, mai logica

Le macro nel motore fanno due cose, entrambe innocue.

**Costanti con un nome.** `$P_OTTAVA`, `$MODE_UNIFORM`, `$ENV_impulsivo`,
`$DYN_ff`, `$TM_ACCELERANDO`. Csound 6 non ha `const`; senza macro la partitura
sarebbe piena di numeri nudi. Con esse, un refuso non compila invece di leggere
lo slot sbagliato.

**Blocchi ripetitivi.** Scrivere una maschera significa assegnare sei celle di
un array con la stessa struttura, decine di volte:

```csound
#define MRANGE(ARR'PAR'A'B) #
$ARR[$PAR * $STRIDE + 0] = $MODE_UNIFORM
$ARR[$PAR * $STRIDE + 1] = $A
$ARR[$PAR * $STRIDE + 2] = $B
$ARR[$PAR * $STRIDE + 5] = 1
#
```

Una UDO non puo' sostituirla: dovrebbe ricevere l'array, modificarlo e
restituirlo, costringendo a `iA[] = gMSet(iA, ...)` a ogni riga. La macro
scrive direttamente sulle celle ed e' a costo zero a runtime.

Il separatore degli argomenti e' l'apostrofo, non la virgola:
`$MRANGE(iA'$P_OTTAVA'0'2)`. I corpi multilinea funzionano.

## 4. External in C

La domanda era se convenga scrivere una libreria di opcode
(`libgamma.so`/`.dylib`) e caricarla con `--opcode-lib=`. Csound ha due API per
questo: `csdl.h` con le `OENTRY` (C) e il Csound Plugin Opcode Framework,
`plugin.h` (C++11, header-only, dal 6.10).

### 4.1 Dove NON conviene

Tutto il motore attuale. Nessuna delle UDO scritte finora avrebbe un guadagno
misurabile in C:

- la **generazione completa costa circa un secondo** su 1312 voci; il tempo del
  rendering e' tutto nella sintesi, che gia' gira in C dentro gli opcode di
  Csound;
- ogni opcode in C aggiunge un artefatto binario da compilare per ogni
  piattaforma, e un motivo per cui il pezzo non renderizza sulla macchina di
  qualcun altro. Il valore principale di questa migrazione e' che il repo
  dipende da `csound` e basta;
- il codice in C non e' ispezionabile dal compositore mentre lavora.

L'unico punto dove la complessita' algoritmica preoccupa davvero e'
`GenPythagFreqs`: un bubble sort O(n²) per ottava, 10 x 200²/2 = 200 000
confronti a ogni avvio. Ma e' un costo fisso di frazioni di secondo, pagato una
volta, ed e' molto piu' economico riscriverlo con `sorta` — che e' gia' in
Csound — che scriverlo in C.

### 4.2 Dove conviene, e solo li'

**Il parser della partitura.** E' l'unica funzione che Csound non sa fare
(`strtod` cancella la nota su qualunque stringa non perfettamente numerica,
[01-capacita 2.3](01-capacita-csound.md#23-strtod-e-intollerante-e-uccide-la-nota)),
ed e' anche l'unica cosa che si perde passando al DSL Csound.

Forma minima di un opcode del genere:

```
iHandle          gammaScoreOpen  "score/Gamma.yaml"
iNSez            gammaScoreSize  iHandle
iSec[], iCfg[], iMs[], iMe[]  gammaScoreLayer  iHandle, iSez, iLayer
```

Il parser produce direttamente gli i-array che
[`gammaLayer`](../orc/30-layer.udo) gia' consuma. Il motore non cambia di una
riga: cambia solo chi riempie le maschere.

Costo realistico: 400-600 righe di C, piu' una dipendenza (`libyaml`, oppure
`libfyaml`, oppure vendorare un parser JSON minimale come `jsmn` e accettare
JSON invece di YAML), piu' la compilazione per macOS e Linux, piu' i test.

**Da fare solo se** la scrittura in YAML si rivela un requisito reale dopo aver
provato il DSL Csound su un pezzo intero. E' la
[fase 6](04-roadmap.md#fase-6--opzionale-partiture-in-yaml) della roadmap, ed
e' opzionale per costruzione.

### 4.3 Strade da non prendere

| Idea | Perche' no |
|---|---|
| Opcode `pyrun` / `pycall` per tenere il Python dentro Csound | Deprecati, spesso non compilati nelle build ufficiali, e vanificherebbero l'intero scopo della migrazione |
| `luaCall` | Rimosso da Csound 7 |
| `system_i` per invocare un preprocessore esterno | Reintrodurrebbe il subprocess e la dipendenza esterna che si vogliono eliminare. Nota: GAMMA lo usa gia' per `mkdir`, e anche quello sparisce |
| Riscrivere la DSP in C | La DSP e' gia' C: `poscil3`, `expseg`, `dcblock` sono opcode nativi |

## 5. Riepilogo delle scelte

| Componente | Forma | Perche' |
|---|---|---|
| Costanti, indici, nomi di tabella | macro | nessun costo, errori a compilazione |
| Scrittura delle maschere | macro con argomenti | forma ripetitiva, scrittura diretta sull'array |
| Primitive stocastiche | UDO | logica, riuso |
| Maschere, onset, ritmi | UDO | logica, riuso |
| Generatore di layer | UDO | logica; non deve essere schedulato nel tempo |
| Timeline delle sezioni | UDO + variabile locale | il Python la calcolava in tre punti |
| Voce, eventoSonoro | instr | vivono nel tempo, producono audio |
| Partitura | instr con p3 breve e `turnoff` | e' un init-pass, non un suono |
| Parser YAML | external in C, **rimandato** | unica cosa che Csound non sa fare, ma opzionale |
