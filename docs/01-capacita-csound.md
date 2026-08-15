# 01 — Cosa Csound sa e non sa fare

Verifiche eseguite su **Csound 6.18 (double)**. Ogni riga della prima tabella
e' stata provata con un `.csd` minimo prima di scrivere il motore: nessuna
voce e' un'ipotesi.

---

## 1. Capacita' necessarie al motore

| Serve per | Meccanismo Csound | Esito |
|---|---|---|
| Strutture dati per le maschere | i-array + indici da macro | OK |
| Matrici | `iM[][] init r, c` | OK |
| Liste di lunghezza variabile | f-table GEN2 con `size 0` (differita), `ftlen` esatta | OK |
| Allocazione dinamica di tabelle | `ftgen 0, ...` dentro `instr`/UDO, numero libero assegnato | OK |
| Ordinamento (`np.sort`) | `sorta` / `sortd` | OK |
| Scelta pesata (`random.choices`) | UDO su tabelle cumulative — [`gChoiceT`](../orc/10-rand.udo) | OK |
| Gaussiana (`np.random.normal`) | `gauss:i`, normalizzata in [`gNormal`](../orc/10-rand.udo) | OK |
| Interi uniformi (`random.randint`) | `random:i` + correzione, [`gRandInt`](../orc/10-rand.udo) | OK |
| `np.clip` | `limit` | OK |
| Generare migliaia di eventi a init | `schedule` in un ciclo `while` a i-rate | OK, 50 000 eventi provati |
| Passare array a funzioni | UDO con firma `i[]` in ingresso e in uscita | OK |
| Stringhe come dati | `S`-array, `sprintf`, `strindex`, `strsub` | OK |
| Parametrizzare da riga di comando | `--omacro:NOME=valore` + `#ifndef` | OK, con la riserva del punto 2.1 |
| Riproducibilita' | opcode `seed` | OK |
| Esportare dati per strumenti esterni | `fprints` su file | OK |
| Leggere numeri da file di testo | GEN23 (`ftgen 0,0,0,-23,"file.txt"`) | OK |
| Leggere testo riga per riga | `readfi` | OK, ma vedi 2.3 |
| Durata di un file audio | `filelen` | OK, nativo |

## 2. Trappole trovate, e come il motore le evita

Queste sono le cose che hanno fatto fallire i primi tentativi. Sono
documentate qui perche' ognuna e' costata una diagnosi e nessuna e' ovvia.

### 2.1 Le macro non si espandono in `<CsOptions>`

```
<CsOptions>
-o $OUT
</CsOptions>
```

Csound scrive un file chiamato letteralmente `$OUT`. Nessun avviso: il log dice
`writing 2048-byte blks of floats to $OUT (WAV)` e il file compare sul disco.

L'espansione delle macro avviene nel preprocessore dell'**orchestra**, non
nelle opzioni. Il file di uscita si passa quindi con `-o` da riga di comando,
che ha comunque la precedenza su `<CsOptions>`. Vedi il commento in
[`gamma.csd`](../gamma.csd) e il target `render` del [`Makefile`](../Makefile).

### 2.2 Una UDO senza uscite viene compilata a k-rate

```csound
opcode gammaInit, 0, 0     ; corpo rieseguito a ogni ciclo di controllo
  ...
  tabw_i ...               ; -> "PerfError in wrong mode 1"
endop
```

Una UDO dichiarata con zero uscite gira anche nel perf-pass, dove gli opcode
i-rate come `tabw_i` falliscono. Il messaggio d'errore non nomina il problema
vero e si ripete a ogni k-cycle, riempiendo il log.

Rimedio adottato: **ogni UDO del motore dichiara almeno un'uscita a i-rate**,
anche quando il valore non serve al chiamante. `gammaInit` restituisce 1/0.

### 2.3 `strtod` e' intollerante e uccide la nota

```csound
prints "%f", strtod("3.5")     ; 3.500000
prints "%f", strtod("3.5 6")   ; nota cancellata, "1 errors in performance"
```

Non restituisce un valore parziale come la `strtod` del C e non segnala un
errore recuperabile: interrompe l'inizializzazione dello strumento. Basta uno
spazio di troppo dopo il numero.

Questo e' il motivo tecnico per cui **non** si scrive un parser YAML in Csound
puro (vedi [03-udo-macro-external](03-udo-macro-external.md#4-external-in-c)).

### 2.4 `ftgen 0` assegna il primo numero libero, e i numeri bassi sono contesi

L'header dell'orchestra si esegue in ordine. Una tabella di sistema creata con
`ftgen 0` prima delle tabelle a numero fisso riceve 1, 2, 3... e viene poi
**sovrascritta in silenzio** dagli inviluppi dichiarati come `ftgen 2, ...`.
Il sintomo era 2000 `PerfError` consecutivi su una `tabw_i` corretta.

Rimedio: ripartizione esplicita dei numeri, dichiarata in
[`orc/00-config.orc`](../orc/00-config.orc):

```
1        sinusoide di servizio
2..9     inviluppi di evento
20..25   inviluppi di sezione
100..123 pattern ritmici
900..949 tabelle di sistema del motore
auto     tutto il resto
```

### 2.5 Una UDO ammette un solo `xout`

Niente uscita anticipata: il pattern "trova e restituisci" va riscritto con una
variabile di accumulo e una guardia nel `while`. Tutte le UDO del motore
seguono questa forma.

### 2.6 GEN2 con `size` maggiore del numero di valori riempie di zeri

`ftgen 100, 0, 4, -2, 1, 2, 3` produce `[1, 2, 3, 0]` e `ftlen` 4. Con un
pattern ritmico, lo zero finale entrerebbe nel calcolo dei ritmi. Usare sempre
`size 0` (dimensione differita), che da' `ftlen` esatta.

### 2.7 La sintassi funzionale richiede l'assegnazione esplicita

`ig gauss:i(2.0)` e' un errore di sintassi; serve `ig = gauss:i(2.0)`.

## 3. Cosa Csound non puo' fare

| Funzione del Python | Stato |
|---|---|
| Parsing YAML | Impossibile in modo affidabile in Csound puro (2.3). Alternative in [03](03-udo-macro-external.md) |
| Dizionari / record con campi nominati | Csound 6 non ha struct. Emulati con i-array a slot fissi. Csound 7 introduce le struct: vedi [04-roadmap](04-roadmap.md#fase-7--opzionale-csound-7) |
| Grafici PDF | Fuori portata e fuori scopo. Il motore esporta un CSV degli eventi |
| Ricorsione profonda | Le UDO sono ricorsive, ma senza garanzie di profondita'. Il motore usa solo cicli |
| Gestione degli errori recuperabile | Un errore di init cancella la nota. Nessun `try`. Il motore valida prima di schedulare |

## 4. Prestazioni misurate

Partitura di prova: sezione I di `Gamma.yaml`, tre layer, 154 secondi.

| Grandezza | Valore |
|---|---|
| Voci generate (`instr Voce`) | 1312 |
| Tempo della sola composizione (`make dump`) | 0.11 s |
| Rendering completo a 48 kHz stereo | circa 5 min |
| Picco di ampiezza L/R | 0.727 / 0.618 |
| Errori | 0 |

La composizione vera e propria costa un decimo di secondo: il resto e' tutto
sintesi, esattamente come nella pipeline Python.

Va notato che `-n` **non** basta a misurarlo: sopprime la scrittura del file
audio, non il calcolo del segnale. Per questo il motore ha `--omacro:DUMP=2`,
che scrive il CSV degli eventi e salta lo `schedule`. Il flusso di eventi
prodotto e' identico a quello di un rendering completo con lo stesso seme
(stesso md5 di `render/eventi.csv`), quindi la misura e' onesta.

Rispetto alla pipeline Python la differenza non e' di velocita' ma di
struttura: non ci sono piu' sette processi Csound, tre livelli di file WAV
intermedi e un rimontaggio con `diskin2`.

Il test di carico separato ha schedulato **50 000 eventi** da un singolo
init-pass senza degrado, quindi il margine sopra le 1312 voci attuali e' ampio.
