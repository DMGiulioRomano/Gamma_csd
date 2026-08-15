# =============================================================================
# Gamma_csd — motore di sintesi interamente in Csound
# =============================================================================
# Nessun Python, nessun passo di generazione: `csound` legge la partitura e
# scrive il pezzo in un solo passaggio.
# =============================================================================

CSOUND ?= csound
SCORE  ?= Gamma
SR     ?= 96000
SEED   ?= 0
DUMP   ?= 0
OUT    ?= render/$(SCORE).wav

MACROS = --omacro:SR=$(SR) --omacro:SEED=$(SEED) --omacro:DUMP=$(DUMP)

.PHONY: all render quick dump check clean dirs

all: render

# Rendering completo alla frequenza di lavoro.
render: dirs
	$(CSOUND) $(MACROS) -o $(OUT) gamma.csd

# Rendering di prova: 48 kHz, seme fisso, dump degli eventi.
# Serve per confrontare due esecuzioni e per alimentare il plotter.
quick: dirs
	$(CSOUND) --omacro:SR=48000 --omacro:SEED=42 --omacro:DUMP=1 \
	          -o render/$(SCORE)_quick.wav gamma.csd

# Solo composizione: scrive render/eventi.csv e non genera audio
#   (DUMP=2 salta lo `schedule`; `-n` da solo sopprime il file, non il calcolo)
dump: dirs
	$(CSOUND) --omacro:SR=$(SR) --omacro:SEED=$(SEED) --omacro:DUMP=2 -n gamma.csd

# Controllo sintattico dell'orchestra, senza generare nulla.
check:
	$(CSOUND) --syntax-check-only gamma.csd

dirs:
	@mkdir -p render/sco

clean:
	rm -rf render
