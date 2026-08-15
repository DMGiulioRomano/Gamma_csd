<CsoundSynthesizer>
<CsOptions>
; ATTENZIONE: le macro `$NOME` NON vengono espanse dentro <CsOptions>.
; Csound scriverebbe letteralmente su un file chiamato "$OUT".
; Il file di uscita si sceglie da riga di comando, che ha la precedenza:
;     csound -o render/Gamma.wav gamma.csd
-W -d -m0 --format=float -o render/gamma.wav
</CsOptions>
<CsInstruments>
; ============================================================================
; gamma.csd — punto di ingresso del motore
; ============================================================================
; Tutto il lavoro che generative_composerYaml2.py faceva in Python
; (parsing, campionamento, scrittura dello score, orchestrazione dei render)
; avviene qui, in un solo processo Csound e in un solo passaggio di rendering.
;
; Macro sovrascrivibili da riga di comando (valide solo in <CsInstruments>):
;   --omacro:SEED=42                   seme del PRNG (0 = orologio di sistema)
;   --omacro:DUMP=1                    scrive render/eventi.csv
;   --omacro:SR=48000                  frequenza di campionamento
; Il file di uscita si sceglie con l'opzione `-o`, non con una macro.
; ============================================================================

#ifndef SR
#define SR #96000#
#endif

#ifndef DUMP
#define DUMP #0#
#endif

sr     = $SR
ksmps  = 32
nchnls = 2
0dbfs  = 1

#include "orc/00-config.orc"
#include "orc/01-tables.orc"
#include "orc/10-rand.udo"
#include "orc/11-mask.udo"
#include "orc/12-onsets.udo"
#include "orc/13-rhythm.udo"
#include "orc/14-intonazione.udo"
#include "orc/15-dynamics.orc"
#include "orc/20-eventoSonoro.orc"
#include "orc/21-voce.orc"
#include "orc/30-layer.udo"
#include "orc/31-partitura.udo"

; La partitura e' l'unico file che cambia da un pezzo all'altro.
#include "score/Gamma.orc"

</CsInstruments>
<CsScore>
i "Partitura" 0 1
e
</CsScore>
</CsoundSynthesizer>
