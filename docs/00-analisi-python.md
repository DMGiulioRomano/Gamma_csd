# 00 — Analisi di `generative_composerYaml2.py`

Inventario completo delle 1911 righe del composer Python di
[GAMMA](https://github.com/DMGiulioRomano/GAMMA), con il destino di ogni
funzione nella migrazione. Riferimenti nella forma `file:riga`.

---

## 1. Cosa fa davvero il Python

Il file mescola quattro responsabilita' che il linguaggio non tiene separate:

| # | Responsabilita' | Righe indicative | Migrabile in Csound |
|---|---|---|---|
| A | Lettura e normalizzazione della partitura YAML | 24-76, 193-206 | No, non nel formato attuale |
| B | Motore generativo (maschere, campionamento, timing) | 78-802 | Si', per intero |
| C | Orchestrazione dei render (csd, subprocess, assemblaggio) | 1359-1912 | Si', ma perche' sparisca |
| D | Visualizzazione PDF della partitura | 958-1357 | No |

La quota di codice che riguarda la **musica** e' B: circa 720 righe.
Tutto il resto e' impalcatura resa necessaria dall'aver messo il generatore
fuori da Csound.

## 2. Il ciclo di vita di un evento, oggi

```
yaml/Gamma.yaml
  -> yaml.safe_load_all                      (dizionari Python)
  -> _normalize_mask                         (maschere in forma canonica)
  -> _interpolate_mask(start, end, progress) (maschera istantanea)
  -> _generate_params_from_mask              (numeri concreti)
  -> _valida_parametri                       (accetta o ritenta, max 10 volte)
  -> stringa 'i "Voce" 0.4271 32.500 ...'    (SERIALIZZAZIONE)
  -> file .csd su disco
  -> subprocess csound
  -> parser dello score di Csound            (DESERIALIZZAZIONE)
  -> instr Voce
  -> schedule "eventoSonoro" x N
  -> audio
```

I due passaggi in maiuscolo sono lavoro puro: gli stessi numeri vengono
formattati in testo tabulato e subito riparsati. La riga di score e' costruita
a mano con f-string e tabulazioni
([generative_composerYaml2.py:845-853](https://github.com/DMGiulioRomano/GAMMA/blob/main/generative_composerYaml2.py#L845-L853)),
con l'ordine dei venti p-field mantenuto in sincrono con `voce.orc` solo per
disciplina. E' la superficie di errore piu' grande dell'intero sistema, ed e'
anche quella che la migrazione elimina per costruzione: `schedule` passa i
valori direttamente.

## 3. Inventario funzione per funzione

### 3.1 Caricamento (A)

| Funzione | Riga | Ruolo | Destino |
|---|---|---|---|
| `load_yaml_file` | 24 | carica `tables.yaml` | Sostituita: le tabelle diventano `ftgen` in [`orc/01-tables.orc`](../orc/01-tables.orc) |
| `load_all_compositions_from_yaml` | 44 | carica la partitura multi-documento | Sostituita: la partitura diventa un `.orc` (vedi [02-architettura](02-architettura.md#5-la-partitura)) |
| `_normalize_mask` | 193 | promuove `dinamica: 'p'` a `dinamica: {value: 'p'}` | Non serve: il DSL Csound e' gia' canonico, non ha una forma abbreviata da normalizzare |

### 3.2 Motore generativo (B) — il cuore

| Funzione | Riga | Ruolo | Porting |
|---|---|---|---|
| `TimeScheduler.generate_onsets` | 80 | 5 modelli di distribuzione degli onset | [`gGenOnsets`](../orc/12-onsets.udo) |
| `GenerativeComposer.__init__` | 137 | carica tabelle, costruisce mappe nome->numero | [`gammaInit`](../orc/31-partitura.udo) + macro `$ENV_*` |
| `_valida_parametri` | 179 | scarta i parametri in cui la voce dura meno del suo evento piu' breve | inline in [`gammaLayer`](../orc/30-layer.udo) |
| `_generate_rhythm_pattern` | 208 | 4 categorie ritmiche, scelta casuale fra 3 varianti | [`gRhythmTab`](../orc/13-rhythm.udo) + tabelle 100-123 |
| `_generate_params_from_mask` | 220 | 215 righe: campiona ogni parametro, applica clipping, risolve la gerarchia dei glissandi, calcola i derivati | [`gMaskGet`](../orc/11-mask.udo) + [`gammaLayer`](../orc/30-layer.udo) |
| `_interpolate_mask` | 437 | 107 righe: interpola due maschere, sei blocchi `if` per tipo | [`gMaskLerp`](../orc/11-mask.udo) |
| `_process_layer` | 546 | lifespan, cuscinetto di sicurezza, cluster, jitter, leeway | [`gammaLayer`](../orc/30-layer.udo) |
| `process_composition` | 707 | itera sezioni e layer, gestisce `solo` | `instr Partitura` nel file di partitura |
| `generate_csd` | 804 | costruisce f-statement e righe di score | Eliminata |
| `get_csd_template` | 882 | template del `.csd` | Sostituita da [`gamma.csd`](../gamma.csd), che e' statico |

#### Il punto piu' delicato: `_generate_params_from_mask`

215 righe con un `SKIPPED_KEYS` (riga 230) che elenca sei parametri esclusi
dal ciclo generico perche' trattati da blocchi speciali piu' sotto. Ogni
parametro speciale ripete la stessa struttura a mano:

```python
mov_mask = mask.get('senso_movimento')
if mov_mask:
    if 'value' in mov_mask:      params['senso_movimento'] = mov_mask['value']
    elif 'choices' in mov_mask:  params['senso_movimento'] = random.choices(...)
    else:                        params['senso_movimento'] = 1
else:                            params['senso_movimento'] = 1
```

Questo schema compare per intero quattro volte (`nonlinear_mode` 272-288,
`senso_movimento` 291-305, `inviluppo_attacco` 308-320, `dinamica` 327-354) e
si differenzia solo per il default. Nel motore Csound e' una sola chiamata:

```csound
iSenso = gMaskGet(iMev, $P_SENSO, 1)
```

Il guadagno non e' estetico. Il codice Python ha almeno tre incoerenze
prodotte proprio da questa duplicazione, elencate in
[05-divergenze](05-divergenze-e-rischi.md).

#### `_interpolate_mask` e la tipizzazione implicita

Il blocco 4 (riga 503) decide come interpolare un `value` guardando il **tipo
Python** del valore:

```python
if isinstance(s_value, (int, float)) and isinstance(e_value, (int, float)):
    i_value = s_value + (e_value - s_value) * shaped_progress   # interpola
else:
    interp_mask[key] = {'choices': [s_value, e_value],
                        'weights': [1 - shaped_progress, shaped_progress]}
```

Conseguenza: `inviluppo_attacco` (stringa) transisce probabilisticamente,
`nonlinear_mode` (intero) viene interpolato a valori frazionari come 1.4 —
che `NonlinearFunc` confronta con `==` e quindi fa cadere sempre nel ramo
`else`. La stessa cosa vale per `senso_movimento`, dove un valore interpolato
fra -1 e +1 passa per 0, e `eventoSonoro` lo reinterpreta come 1
([eventoSonoro.orc:41](../orc/20-eventoSonoro.orc)).

Il motore Csound dichiara la natura di ogni parametro invece di dedurla dal
tipo: vedi `gi_par_categorical` in [`orc/00-config.orc`](../orc/00-config.orc).

#### Il doppio calcolo dei tempi di sezione

L'onset assoluto di una sezione viene calcolato due volte, con due formule
scritte a mano che devono restare uguali:

- `plan_render_jobs` riga 1518: `absolute_section_onset = max(0.0, end_time_of_last_section + offset)`
- `_prepare_plot_data` riga 1142: `section_start_abs = max(0.0, end_time_of_last_section_calc + section.get('offset_inizio', 0.0))`

E una terza volta, in modo **diverso**, in `process_composition` riga 788, che
ignora del tutto `offset_inizio` (`current_time_offset += scaled_section_duration`).
Nel motore Csound il calcolo esiste una volta sola, in
[`gammaSezione`](../orc/31-partitura.udo).

### 3.3 Orchestrazione dei render (C)

| Funzione | Riga | Ruolo | Destino |
|---|---|---|---|
| `generate_silent_wav` | 1359 | scrive un WAV di silenzio per i layer vuoti | Eliminata: un layer senza eventi semplicemente non schedula nulla |
| `sanitize_filename` | 1405 | nome di file sicuro | Eliminata: non ci sono piu' file intermedi |
| `run_csound_process` | 1412 **e 1481** | lancia Csound; **definita due volte, identica** | Eliminata |
| `_get_wav_duration` | 1424 | durata di un WAV via `wave` o `soxi` | Eliminata: era necessaria solo per l'assemblaggio. `filelen` fa lo stesso nativamente |
| `generate_assembler_csd` | 1435 | csd che rimonta i WAV con `diskin2` | Eliminata |
| `plan_render_jobs` | 1495 | pianifica job di layer/sezione/finale | Solo la parte di calcolo dei tempi sopravvive, in `gammaSezione` |
| `_sanitize_data_for_json` | 1570 | rende serializzabili numpy e Path | Eliminata |
| `execute_layer_rendering_and_collect_data` | 1599 | genera, lancia Csound per ogni layer, raccoglie dati di plot | Eliminata |
| `execute_section_assembly` | 1797 | rimonta i layer in sezioni | Eliminata |
| `execute_final_assembly` | 1820 | rimonta le sezioni nel pezzo | Eliminata |

Cinque delle nove funzioni di questa sezione esistono solo per rimettere
insieme file che il sistema stesso ha frammentato. Con un rendering a
passaggio unico, il grafo layer -> sezione -> pezzo e' semplicemente la somma
dei segnali nello stesso motore, che e' il mestiere di Csound.

Sopravvivono in altra forma solo due esigenze reali:

1. **rendering parziale** (`veteranMode`, `solo`): serve davvero, per lavorare
   su un layer senza aspettare l'intero pezzo. In Csound si ottiene con
   `--omacro:` e un test nel file di partitura, senza cache su disco
   (vedi [02-architettura](02-architettura.md#7-rendering-parziale));
2. **`offset_inizio` negativo**: sovrapposizione fra sezioni. Nel motore
   e' aritmetica sull'onset, non un montaggio di WAV.

### 3.4 Visualizzazione (D)

`CompositionDebugger` (958-1357) e `generate_composition_plot` (1681):
matplotlib, ~470 righe. Csound non produce PDF e non ha senso che lo faccia.

Il plot pero' non ha bisogno del composer: ha bisogno degli **eventi
generati**. Il motore Csound li scrive in `render/eventi.csv` quando
`--omacro:DUMP=1` (vedi [`orc/30-layer.udo`](../orc/30-layer.udo)), e il
plotter diventa uno script indipendente che legge un CSV — nessuna
dipendenza sul motore, nessuna `visual_cache.json`, nessun
`_sanitize_data_for_json`.

## 4. Bug e fragilita' trovati leggendo

Tutti presenti nel `main` di GAMMA al momento dell'analisi.

1. **`process_composition` e' codice morto e non compilerebbe.**
   Riga 758: `for layer_idx,layer in layers_to_process:` itera una lista di
   dizionari cercando di spacchettarli in due nomi. Solleverebbe
   `TypeError: cannot unpack non-sequence dict`. La funzione non viene mai
   chiamata dal `main`, che usa `plan_render_jobs` +
   `execute_layer_rendering_and_collect_data`.

2. **La modalita' `solo` non funziona.**
   E' implementata solo dentro `process_composition` (righe 718-769), cioe'
   nel codice morto. Il percorso attivo (`plan_render_jobs` riga 1548) guarda
   solo `veteranMode`. Il flag documentato in
   [`guida.yaml:111`](https://github.com/DMGiulioRomano/GAMMA/blob/main/yaml/guida.yaml#L111)
   non ha effetto.

3. **`run_csound_process` e' definita due volte** (1412 e 1481). La seconda
   vince. Sono identiche, quindi e' innocuo, ma indica che il file non e' piu'
   letto per intero da tempo.

4. **`usa_safety_buffer` non arriva mai a Csound.**
   Lo score scrive `p20` da `p.get("usa_safety_buffer", True)` (riga 853), ma
   quella chiave non viene mai inserita in `params`: `_process_layer` legge il
   flag dal *layer* (riga 611) e lo usa solo per il proprio calcolo locale.
   Quindi `p20` vale sempre 1, e il ramo di troncamento in
   [`voce.orc:96`](../orc/21-voce.orc) e' sempre attivo anche per i layer che
   hanno chiesto `usa_safety_buffer: false`.

5. **`timing_model: "rallentando"` non esiste.**
   `Gamma.yaml:384` lo usa; `generate_onsets` conosce solo `ritardando`, quindi
   cade nel default lineare in silenzio. Anche `type: lineare` di
   `guida.yaml` non e' fra i nomi riconosciuti (il codice cerca `linear`), ma
   il default coincide, quindi l'errore non si vede.

6. **`_valida_parametri` puo' sollevare `ValueError`.**
   Riga 185: `min(r for r in params['ritmi'] if r > 0)` su un pattern di soli
   zeri solleva invece di restituire un falso. La riga dopo, `if not min_ritmo`,
   e' irraggiungibile.

7. **Nessun seme.** `random.seed()` non viene mai chiamato: due esecuzioni
   della stessa partitura danno due pezzi diversi e non c'e' modo di
   riottenere una realizzazione che era piaciuta.

Il punto 7 e' quello che pesa di piu' dal punto di vista compositivo, ed e'
gratis da risolvere in Csound: `seed $SEED`, con `--omacro:SEED=n`.

## 5. Dipendenze che spariscono

| Dipendenza | Perche' c'era | Dopo |
|---|---|---|
| `pyyaml` | parsing partitura | — |
| `numpy` | `linspace`, `clip`, `random.normal`, `sort` | `random:i`, `limit`, `sorta` |
| `subprocess` | lanciare csound N volte | un solo processo |
| `wave`, `soxi` | durata dei WAV intermedi | `filelen`, se mai servisse |
| `json` | `visual_cache.json` | — |
| `matplotlib`, `seaborn` | plot | opzionale, fuori dal motore |
| Python 3.11 | tutto | — |

Il motore migrato ha una sola dipendenza: `csound`.
