; ============================================================================
; 01-tables.orc — f-table statiche (ex yaml/tables.yaml)
; ============================================================================
; Nel Python queste tabelle venivano lette da tables.yaml e riemesse come
; f-statement nello score generato. Qui sono ftgen dell'header: numeri di
; tabella identici, quindi lo score resta compatibile.
;
; NOTA: eventoSonoro distingue inviluppo di evento da inviluppo di sezione
; con il test `i_ifn_section_env > 20`. I numeri sotto rispettano il vincolo.
; ============================================================================

; --- tavola sinusoidale di servizio ---
gi_sine ftgen 1, 0, 4096, 10, 1

; ---------------------------------------------------------------------------
; INVILUPPI DI EVENTO (2..9)
; ---------------------------------------------------------------------------
#define ENV_lineare             #2#
#define ENV_triangolo           #3#
#define ENV_impulsivo_ease      #4#
#define ENV_impulsivo           #5#
#define ENV_lento               #6#
#define ENV_sostenuto           #7#
#define ENV_mega_impulsivo      #8#
#define ENV_impulsivo_fiodena   #9#

gi_env_lineare           ftgen 2, 0, 4096, 6, 0.001, 2048, 0.5, 2048, 1
gi_env_triangolo         ftgen 3, 0, 4096, 7, 0, 2048, 1, 2048, 0
gi_env_impulsivo_ease    ftgen 4, 0, 4096, 6, 0.001, 512, 1, 3584, 0.001
gi_env_impulsivo         ftgen 5, 0, 4096, 5, 0.001, 512, 1, 3584, 0.0001
gi_env_lento             ftgen 6, 0, 4096, 7, 0, 3072, 1, 1024, 0
gi_env_sostenuto         ftgen 7, 0, 4096, 7, 0, 512, 1, 3072, 1, 512, 0
gi_env_mega_impulsivo    ftgen 8, 0, 4096, 5, 0.001, 128, 1, 2048, 1, 1920, 0.0001
gi_env_impulsivo_fiodena ftgen 9, 0, 4096, 5, 0.001, 128, 1, 3968, 0.0001

; ---------------------------------------------------------------------------
; INVILUPPI DI SEZIONE (21..25) — 20 = nessuno / neutro
; ---------------------------------------------------------------------------
#define SENV_nessuno              #0#
#define SENV_continua             #20#
#define SENV_crescendo_lento      #21#
#define SENV_diminuendo_rapido    #22#
#define SENV_plateau_forte        #23#
#define SENV_crescendo_diminuendo #24#
#define SENV_impulso              #25#

gi_senv_continua             ftgen 20, 0, 4096, 7, 1, 4096, 1
gi_senv_crescendo_lento      ftgen 21, 0, 4096, 7, 0, 4096, 1
gi_senv_diminuendo_rapido    ftgen 22, 0, 4096, 7, 1, 4096, 0
gi_senv_plateau_forte        ftgen 23, 0, 4096, 10, 1
gi_senv_crescendo_diminuendo ftgen 24, 0, 4096, 7, 0, 2048, 1, 2048, 0
gi_senv_impulso              ftgen 25, 0, 4096, 6, 1, 4096, 0.001

; ---------------------------------------------------------------------------
; PATTERN RITMICI PREDEFINITI (100..119)
; ---------------------------------------------------------------------------
; Ex _generate_rhythm_pattern(): quattro categorie, ognuna con N varianti.
; La categoria e' una tabella di NUMERI DI TABELLA, pescata con gChoice.
; ---------------------------------------------------------------------------
gi_rit_p1 ftgen 100, 0, 0, -2, 1, 2, 3
gi_rit_p2 ftgen 101, 0, 0, -2, 2, 3, 5
gi_rit_p3 ftgen 102, 0, 0, -2, 3, 4, 2

gi_rit_m1 ftgen 103, 0, 0, -2, 6, 8, 10
gi_rit_m2 ftgen 104, 0, 0, -2, 7, 9, 12
gi_rit_m3 ftgen 105, 0, 0, -2, 8, 12, 8

gi_rit_g1 ftgen 106, 0, 0, -2, 16, 20, 24
gi_rit_g2 ftgen 107, 0, 0, -2, 18, 25, 30
gi_rit_g3 ftgen 108, 0, 0, -2, 20, 28, 20

gi_rit_x1 ftgen 109, 0, 0, -2, 2, 10, 4, 15
gi_rit_x2 ftgen 110, 0, 0, -2, 3, 20, 5, 8

gi_rit_default ftgen 111, 0, 0, -2, 4, 4, 4

; Categorie: tabelle di numeri-di-tabella
#define RIT_PICCOLI #120#
#define RIT_MEDI    #121#
#define RIT_GRANDI  #122#
#define RIT_MISTI   #123#

gi_cat_piccoli ftgen 120, 0, 0, -2, 100, 101, 102
gi_cat_medi    ftgen 121, 0, 0, -2, 103, 104, 105
gi_cat_grandi  ftgen 122, 0, 0, -2, 106, 107, 108
gi_cat_misti   ftgen 123, 0, 0, -2, 109, 110

; ---------------------------------------------------------------------------
; Le tabelle dinamiche (pattern espliciti della partitura, liste di scelte,
; breakpoint) usano `ftgen 0`: Csound assegna il primo numero libero, quindi
; non possono collidere con i numeri fissi definiti sopra.
