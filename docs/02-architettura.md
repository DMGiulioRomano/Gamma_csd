# 02 — Architettura del motore

---

## 1. Principio

Un solo processo, un solo passaggio, una sola sorgente di verita' per ogni
numero.

```
score/Gamma.orc          la partitura, in Csound
  |
  |  csound gamma.csd -o render/Gamma.wav
  v
instr Partitura          init-pass: decide tutta la composizione
  -> gammaSezione        onset assoluto di ogni sezione
  -> gammaLayer          maschere -> parametri -> schedule "Voce"
       |
       v
instr Voce               perf: genera la sequenza ritmica interna
  -> schedule "eventoSonoro"
       |
       v
instr eventoSonoro       DSP: oscillatore, glissando, inviluppi, Mid/Side
  -> outs
```

Non esiste piu' un file intermedio, ne' `.csd` generati, ne' WAV per layer, ne'
una fase di assemblaggio. Il grafo layer -> sezione -> pezzo e' la somma dei
segnali nello stesso motore.

## 2. Struttura dei file

```
gamma.csd                 punto di ingresso: header, include, un evento di score
orc/
  00-config.orc           costanti, schema della maschera, macro, tabelle di sistema
  01-tables.orc           inviluppi e pattern ritmici (ex tables.yaml)
  10-rand.udo             primitive stocastiche
  11-mask.udo             interpolazione e campionamento delle maschere
  12-onsets.udo           modelli temporali (ex TimeScheduler)
  13-rhythm.udo           NonlinearFunc + risoluzione di tipo_ritmi
  14-intonazione.udo      GenPythagFreqs + calcFrequenza
  15-dynamics.orc         ISO 226 -> ampiezza isofonica
  20-eventoSonoro.orc     DSP del singolo evento
  21-voce.orc             sequenza ritmica di una voce
  30-layer.udo            gammaLayer: il generatore
  31-partitura.udo        gammaInit, gammaSezione, gammaCfg
score/
  Gamma.orc               la partitura
```

Il numero iniziale e' l'ordine di inclusione, che e' anche l'ordine di
dipendenza: le UDO vanno definite prima di essere usate.

- `0x` dati e configurazione, nessun codice eseguibile;
- `1x` libreria generica, riusabile fuori da questo pezzo;
- `2x` DSP, ereditato da GAMMA quasi invariato;
- `3x` motore compositivo;
- `score/` l'unico livello che cambia da un pezzo all'altro.

## 3. La maschera di tendenza

Il Python rappresentava una maschera come un dizionario di dizionari, con
quattro forme alternative per parametro (`range`, `mean`/`std`, `value`,
`choices`) e un blocco `if` per ognuna, moltiplicato per ogni punto in cui la
maschera veniva letta. Csound 6 non ha dizionari, e la traduzione letterale
sarebbe stata peggiore dell'originale.

La rappresentazione scelta e' un **i-array piatto a slot fissi**: 15 parametri
x 6 celle.

```
[ mode | a | b | c | d | shape ]   per ogni parametro
```

`mode` dice come leggere `a..d`:

| mode | significato | operandi |
|---|---|---|
| `UNSET` | parametro assente | — |
| `VALUE` | valore fisso | `a` |
| `UNIFORM` | uniforme continua | `a`, `b` |
| `UNIFORM_I` | uniforme intera, estremi inclusi | `a`, `b` |
| `NORMAL` | gaussiana | `a`=media, `b`=std |
| `CHOICE` | scelta pesata | `a`=ftab valori, `b`=ftab pesi |
| `CHOICE_X` | scelta con pesi in crossfade | `a`, `b`=pesi iniziali, `c`=pesi finali, `d`=t |
| `VALUE_X` | transizione probabilistica fra due etichette | `a`, `b`, `d`=t |

Il vantaggio non e' la compattezza: e' che campionamento e interpolazione
diventano **due funzioni sole**, `gMaskGet` e `gMaskLerp`, valide per tutti i
parametri. Nel Python `nonlinear_mode`, `senso_movimento`, `inviluppo_attacco`
e `dinamica` avevano ciascuno il proprio blocco copiato-e-incollato, ed e' da
li' che venivano le incoerenze elencate in
[00-analisi](00-analisi-python.md#4-bug-e-fragilita-trovati-leggendo).

Gli ultimi due modi non esistevano nel Python come concetto esplicito: sono la
formalizzazione di quello che il Python faceva per caso, e servono a risolvere
il problema dei parametri categoriali (sotto).

### Numerico contro categoriale

Interpolare `ottava` da 3 a 5 passando per 4 ha senso. Interpolare
`inviluppo_attacco` dalla tabella 2 alla tabella 5 passando per la 3.5 non ne
ha. Il Python distingueva i due casi guardando il **tipo Python** del valore —
stringa contro numero — con l'effetto che `nonlinear_mode: 1 -> 0` veniva
interpolato a 0.4 e `senso_movimento: -1 -> 1` passava per 0.

Qui la natura del parametro e' **dichiarata**, nella tabella
`gi_par_categorical` di [`orc/00-config.orc`](../orc/00-config.orc). Un
parametro categoriale non si interpola: transisce con probabilita' crescente
(`VALUE_X`) o a scalino.

## 4. Il generatore

[`gammaLayer`](../orc/30-layer.udo) e' la traduzione di quattro funzioni
Python in una. La sequenza:

1. finestra di attivita' dal `lifespan`;
2. cuscinetto di sicurezza dalla maschera di arrivo;
3. onset dal modello temporale (`gGenOnsets`);
4. per ogni onset: maschera interpolata al progresso corrente;
5. per ogni elemento del cluster: campionamento, validazione, fino a 10
   tentativi;
6. jitter, leeway, troncamento alla fine del layer;
7. `schedule "Voce"`.

Il passaggio 7 sostituisce la costruzione della riga di score. I venti p-field
di `instr Voce` restano gli stessi di GAMMA — la DSP non e' stata riscritta —
ma non transitano piu' per una stringa tabulata.

## 5. La partitura

E' un file `.orc` con un solo strumento. Le macro di
[`orc/00-config.orc`](../orc/00-config.orc) rendono la scrittura dichiarativa:

```csound
iCfg[] gammaCfg 0, 0.76, 20, $TM_ACCELERANDO, 2.0, 0, 0, 1

iA[] init $MASK_LEN
$MRANGEI(iA'$P_OTTAVA'0'2)
$MRANGEI(iA'$P_DURATA_ARM'24'32)
$MVAL(iA'$P_DINAMICA'$DYN_ff)
$MCHOICE(iA'$P_NONLINEAR'gi_nl_vals'gi_nl_w_82)

iVoci += gammaLayer(iCfg, iA, iB, iSec)
```

contro il YAML corrispondente:

```yaml
- nome_layer: "salita di gamma"
  lifespan: [0, 0.76]
  num_attivazioni: 20
  timing_model: { type: "accelerando", shape: 2.0 }
  stato_iniziale:
      ottava:          {range: [0, 2]}
      durata_armonica: {range: [24, 32]}
      dinamica: 'ff'
      nonlinear_mode:  {choices: [1, 0], weights: [0.8, 0.2]}
```

Piu' rumoroso, e va detto: il YAML e' piu' bello da leggere e da scrivere. Il
DSL Csound compra in cambio tre cose che il YAML non poteva dare:

- **nessun parser**, quindi nessuna classe di errori a runtime;
- **errori a compilazione**: `$P_OTAVA` scritto male non compila, mentre nel
  YAML una chiave sbagliata veniva ignorata in silenzio (era il caso di
  `intershape` a [Gamma.yaml:163](https://github.com/DMGiulioRomano/GAMMA/blob/main/yaml/Gamma.yaml#L163), refuso per `interp_shape`, che non ha mai avuto effetto);
- **espressioni**: la durata di una sezione puo' dipendere da quella
  precedente, un registro puo' essere calcolato. Il YAML e' inerte.

Se la scrittura in YAML resta un requisito, l'unica strada solida e' un
external in C: vedi [03-udo-macro-external](03-udo-macro-external.md).

## 6. Tempi delle sezioni

Il Python calcolava l'onset assoluto di una sezione in tre punti diversi, di
cui uno sbagliato ([00-analisi](00-analisi-python.md#il-doppio-calcolo-dei-tempi-di-sezione)).
Qui c'e' una sola funzione, [`gammaSezione`](../orc/31-partitura.udo), e lo
stato e' una variabile locale della partitura:

```csound
iSec[] gammaSezione iPrevEnd, 154, 1, 0, $SENV_continua
...
iPrevEnd = iSec[$S_START] + iSec[$S_DURATION]
```

`offset_inizio` negativo, cioe' la sovrapposizione fra sezioni, e' aritmetica
su `iPrevEnd`. Nel Python richiedeva di renderizzare le sezioni separatamente e
rimontarle con `diskin2` a un onset calcolato.

## 7. Rendering parziale

`veteranMode` e `solo` esistevano per non aspettare il pezzo intero mentre si
lavora a un layer. La cache su disco che li implementava (`visual_cache.json`,
i WAV per layer, il riassemblaggio) non serve piu': generare la composizione
costa circa un secondo, il costo e' tutto nella sintesi.

Il meccanismo diventa una macro nel file di partitura:

```csound
#ifndef SOLO
#define SOLO #0#
#endif

if $SOLO == 0 || $SOLO == 2 then
    iVoci += gammaLayer(iCfg2, iC, iD, iSec)
endif
```

`csound --omacro:SOLO=2 ...` renderizza il solo layer 2. Nessun file di stato,
nessuna cache da invalidare, nessuna possibilita' che il montaggio finale
contenga un layer vecchio.

Questa parte e' progettata ma non ancora nel codice: e' la
[fase 4](04-roadmap.md#fase-4--parita-di-funzioni) della roadmap.

## 8. Riproducibilita'

`seed $SEED` in [`orc/00-config.orc`](../orc/00-config.orc), con
`--omacro:SEED=n`; `SEED=0` significa seme dall'orologio, che era il
comportamento del Python.

Con lo stesso seme, `render/eventi.csv` e' identico byte per byte. Verificato:
la stessa partitura con `SEED=42` due volte da' lo stesso md5, con `SEED=7`
uno diverso.

E' l'unica differenza funzionale della migrazione che cambia il modo di
lavorare: una realizzazione che piace ora si puo' ritrovare.
