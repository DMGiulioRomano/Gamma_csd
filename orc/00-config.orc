; ============================================================================
; 00-config.orc — costanti globali, schema maschera, macro di scrittura
; ============================================================================
; Nessun codice eseguibile: solo #define e ftgen di sistema.
; Incluso per primo da gamma.csd.
; ============================================================================

; ---------------------------------------------------------------------------
; Costanti fisiche / sistema di intonazione
; ---------------------------------------------------------------------------
#define SQRT2         #1.4142135623730951#
#define M_PI          #3.141592653589793#
#define MAX_AMP       #0.999#
#define FONDAMENTALE  #32#
#define OTTAVE        #10#
#define INTERVALLI    #200#
#define REGISTRI      #50#

; Range di clipping (equivalenti a OTTAVE_RANGE / REGISTRI_RANGE nel Python)
#define OTTAVA_MIN    #0#
#define OTTAVA_MAX    #10#
#define REGISTRO_MIN  #1#
#define REGISTRO_MAX  #50#

; ---------------------------------------------------------------------------
; Schema della MASCHERA DI TENDENZA
; ---------------------------------------------------------------------------
; Una maschera e' un i-array piatto di $NPAR * $STRIDE celle.
; Ogni parametro occupa $STRIDE celle contigue:
;
;   [0] mode    modalita' di generazione (vedi $MODE_*)
;   [1] a       primo operando   (value / min / mean / ftab valori)
;   [2] b       secondo operando (max / std / ftab pesi)
;   [3] c       terzo operando   (ftab pesi di arrivo, solo CHOICE_X)
;   [4] d       quarto operando  (progress del crossfade, solo CHOICE_X)
;   [5] shape   esponente di interpolazione (interp_shape del YAML)
;
; Questo layout uniforme sostituisce il branching ad-hoc di
; _generate_params_from_mask() e _interpolate_mask() nel Python:
; ogni parametro segue la stessa identica regola.
; ---------------------------------------------------------------------------

#define STRIDE #6#

; --- modalita' di generazione ---
#define MODE_UNSET    #0#   ; parametro assente: si usa il default del motore
#define MODE_VALUE    #1#   ; a = valore fisso
#define MODE_UNIFORM  #2#   ; uniforme continua in [a, b]
#define MODE_UNIFORM_I #3#  ; uniforme intera in [a, b] estremi inclusi
#define MODE_NORMAL   #4#   ; gaussiana mean=a std=b
#define MODE_CHOICE   #5#   ; a = ftab valori, b = ftab pesi (b<=0 -> uniforme)
#define MODE_CHOICE_X #6#   ; crossfade pesi: a=ftab valori, b=pesi_iniziali,
                            ;                 c=pesi_finali, d=progress
#define MODE_VALUE_X  #7#   ; crossfade fra due valori CATEGORIALI:
                            ;   a=valore iniziale, b=valore finale, d=progress
                            ;   si sorteggia a con prob (1-d), b con prob d

; --- indici dei parametri ---
#define P_OTTAVA        #0#
#define P_REGISTRO      #1#
#define P_OFF_OTTAVA    #2#
#define P_OFF_REGISTRO  #3#
#define P_OTTAVA_ARR    #4#
#define P_REGISTRO_ARR  #5#
#define P_DINAMICA      #6#
#define P_DURATA_ARM    #7#
#define P_MOLT_DURATA   #8#
#define P_DENSITA       #9#
#define P_RITMI         #10#
#define P_NONLINEAR     #11#
#define P_JITTER        #12#
#define P_INV_ATTACCO   #13#
#define P_SENSO         #14#

#define NPAR     #15#
#define MASK_LEN #90#

; --- natura dei parametri: 0 = numerico, 1 = categoriale ---------------------
; Un parametro NUMERICO si interpola linearmente (l'ottava 3 -> 5 passa per 4).
; Un parametro CATEGORIALE no: un numero di f-table o un indice di modalita'
; intermedio non significa nulla, quindi la transizione e' probabilistica
; ($MODE_VALUE_X) o a scalino.
;
; Nel Python questa distinzione era implicita nel tipo Python del valore
; (str -> categoriale, int/float -> numerico), il che rendeva categoriale
; `inviluppo_attacco` ma numerico `nonlinear_mode`, pur essendo entrambi
; etichette. Qui la distinzione e' dichiarata, non dedotta dal tipo.
gi_par_categorical ftgen 902, 0, -$NPAR, -2, \
    0, \  ; 0  ottava
    0, \  ; 1  registro
    0, \  ; 2  offset_ottava
    0, \  ; 3  offset_registro
    0, \  ; 4  ottava_arrivo
    0, \  ; 5  registro_arrivo
    0, \  ; 6  dinamica (indice: interpolabile)
    0, \  ; 7  durata_armonica
    0, \  ; 8  moltiplicatore_durata
    0, \  ; 9  densita_cluster
    1, \  ; 10 tipo_ritmi (numero di f-table)
    1, \  ; 11 nonlinear_mode (etichetta di modalita')
    0, \  ; 12 onset_jitter
    1, \  ; 13 inviluppo_attacco (numero di f-table)
    1     ; 14 senso_movimento (+1 / -1)

; ---------------------------------------------------------------------------
; Macro di scrittura della maschera
; ---------------------------------------------------------------------------
; Separatore argomenti Csound: apostrofo.
;   $MVAL(iM'$P_OTTAVA'5)             ottava fissa a 5
;   $MRANGE(iM'$P_REGISTRO'1'40)      registro uniforme in [1,40]
;   $MRANGEI(iM'$P_DENSITA'2'4)       densita' intera in [2,4]
;   $MNORM(iM'$P_REGISTRO'10'2)       registro gaussiano mean 10 std 2
;   $MCHOICE(iM'$P_NONLINEAR'iTV'iTW) scelta pesata da due ftable
;   $MSHAPE(iM'$P_OTTAVA'2.0)         interp_shape del parametro
; ---------------------------------------------------------------------------

#define MSLOT(ARR'PAR'OFF) #$ARR[$PAR * $STRIDE + $OFF]#

#define MCLEAR(ARR) #
ii_mclear = 0
while ii_mclear < $MASK_LEN do
$ARR[ii_mclear] = 0
ii_mclear += 1
od
#

#define MVAL(ARR'PAR'A) #
$ARR[$PAR * $STRIDE + 0] = $MODE_VALUE
$ARR[$PAR * $STRIDE + 1] = $A
$ARR[$PAR * $STRIDE + 5] = 1
#

#define MRANGE(ARR'PAR'A'B) #
$ARR[$PAR * $STRIDE + 0] = $MODE_UNIFORM
$ARR[$PAR * $STRIDE + 1] = $A
$ARR[$PAR * $STRIDE + 2] = $B
$ARR[$PAR * $STRIDE + 5] = 1
#

#define MRANGEI(ARR'PAR'A'B) #
$ARR[$PAR * $STRIDE + 0] = $MODE_UNIFORM_I
$ARR[$PAR * $STRIDE + 1] = $A
$ARR[$PAR * $STRIDE + 2] = $B
$ARR[$PAR * $STRIDE + 5] = 1
#

#define MNORM(ARR'PAR'MEAN'STD) #
$ARR[$PAR * $STRIDE + 0] = $MODE_NORMAL
$ARR[$PAR * $STRIDE + 1] = $MEAN
$ARR[$PAR * $STRIDE + 2] = $STD
$ARR[$PAR * $STRIDE + 5] = 1
#

#define MCHOICE(ARR'PAR'TVAL'TW) #
$ARR[$PAR * $STRIDE + 0] = $MODE_CHOICE
$ARR[$PAR * $STRIDE + 1] = $TVAL
$ARR[$PAR * $STRIDE + 2] = $TW
$ARR[$PAR * $STRIDE + 5] = 1
#

#define MSHAPE(ARR'PAR'S) #
$ARR[$PAR * $STRIDE + 5] = $S
#

; ---------------------------------------------------------------------------
; Indici della CONFIGURAZIONE DI LAYER (i-array iCfg[])
; ---------------------------------------------------------------------------
#define L_LIFE_START   #0#   ; frazione di sezione in cui il layer nasce
#define L_LIFE_END     #1#   ; frazione di sezione in cui il layer muore
#define L_NUM_ATTIV    #2#   ; num_attivazioni
#define L_TIMING       #3#   ; $TM_*
#define L_TIMING_SHAPE #4#   ; esponente per accelerando/ritardando
#define L_BRK_TAB      #5#   ; ftable dei breakpoint (coppie t,v[,shape])
#define L_LEEWAY       #6#   ; leeway_fine_layer, in secondi
#define L_SAFETY       #7#   ; usa_safety_buffer: 1/0
#define L_CFG_LEN      #8#

#define TM_LINEARE     #0#
#define TM_RITARDANDO  #1#
#define TM_ACCELERANDO #2#
#define TM_BREAKPOINT  #3#
#define TM_STOCHASTIC  #4#

; ---------------------------------------------------------------------------
; Indici del CONTESTO DI SEZIONE (i-array iSec[])
; ---------------------------------------------------------------------------
#define S_START     #0#   ; onset assoluto della sezione, in secondi
#define S_DURATION  #1#   ; durata gia' riscalata per ratio_temporale
#define S_RATIO     #2#   ; ratio_temporale
#define S_ENV_TAB   #3#   ; ftable dell'inviluppo di sezione (0 = nessuno)
#define S_CFG_LEN   #4#

; ---------------------------------------------------------------------------
; Dinamiche: nomi simbolici -> indice (identico a dynamic_to_index nel Python)
; ---------------------------------------------------------------------------
#define DYN_ppp #0#
#define DYN_pp  #1#
#define DYN_p   #2#
#define DYN_mf  #3#
#define DYN_f   #4#
#define DYN_ff  #5#
#define DYN_fff #6#

; ---------------------------------------------------------------------------
; Stato globale del motore
; ---------------------------------------------------------------------------
; RIPARTIZIONE DEI NUMERI DI F-TABLE — da rispettare in ogni partitura:
;   1          onda sinusoidale di servizio
;   2..9       inviluppi di evento
;   20..25     inviluppi di sezione
;   100..123   pattern ritmici predefiniti e categorie
;   900..949   tabelle di sistema del motore
;   auto       tutto il resto, via `ftgen 0`
;
; Le tabelle di sistema hanno numeri ESPLICITI e non `ftgen 0`: l'header
; dell'orchestra si esegue in ordine, quindi una tabella auto-numerata creata
; prima di 01-tables.orc riceverebbe i numeri bassi 1, 2, 3 e verrebbe poi
; sovrascritta silenziosamente dagli inviluppi con numero fisso.
gi_debug        init 1
gi_Index        init 2
gi_eve_attacco  ftgen 900, 0, 2^20, -2, 0
gi_Intonazione  ftgen 901, 0, $OTTAVE*$INTERVALLI+1, -2, 0
gi_id_comp      init 0      ; contatore progressivo di voce (ex id_comp_counter)
gi_dump         init 0      ; 1 = scrive il CSV degli eventi
gSdumpFile      init "render/eventi.csv"
gSdirSco        init "./render/sco/"

; Seme del generatore pseudocasuale.
; Il Python non chiamava mai random.seed(): ogni esecuzione produceva una
; realizzazione diversa e irripetibile. Qui il seme e' esplicito e
; sovrascrivibile da riga di comando con --omacro:SEED=<n>.
; SEED=0 significa "seme dall'orologio di sistema" (comportamento del Python).
#ifndef SEED
#define SEED #0#
#endif
seed $SEED
