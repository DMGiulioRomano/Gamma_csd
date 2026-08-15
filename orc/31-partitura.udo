; ============================================================================
; 31-partitura.udo — inizializzazione e timeline delle sezioni
; ============================================================================
; Porta in Csound:
;   GenerativeComposer.__init__()      -> gammaInit
;   plan_render_jobs()  (solo la parte di calcolo dei tempi di sezione)
;                                      -> gammaSezione
;
; Del Python NON viene portato nulla di plan_render_jobs() che riguardi file,
; job, code di processi o assemblaggio: in un rendering a passaggio unico
; quelle strutture non hanno piu' ragione di esistere.
; ============================================================================

; ---------------------------------------------------------------------------
; gammaInit — riempie la tabella di intonazione pitagorica. Restituisce 1/0.
; Ex `instr Init` del template CSD. Come UDO invece che come strumento
; schedulato, elimina la dipendenza dall'ordine degli eventi nello score:
; il chiamante la invoca prima di generare qualunque voce.
;
; L'uscita a i-rate non serve al chiamante ma alla compilazione: una UDO
; dichiarata senza uscite viene trattata come k-rate e il suo corpo rieseguito
; a ogni ciclo di controllo, dove `tabw_i` fallisce con
; "PerfError in wrong mode". Dichiarare un'uscita `i` la vincola all'init pass.
; ---------------------------------------------------------------------------
opcode gammaInit, i, 0
  iRes GenPythagFreqs $FONDAMENTALE, $INTERVALLI, $OTTAVE, gi_Intonazione
  if iRes == 0 then
    prints "ERRORE: inizializzazione del sistema pitagorico fallita\n"
  endif
  if gi_dump != 0 then
    ; intestazione del dump degli eventi
    fprints gSdumpFile, "t,dur,ritmi_tab,durata_armonica,dinamica,ottava,registro,ottava_arr,registro_arr,id_comp,nonlinear,senso,inv_attacco,sez_start,sez_dur\n"
  endif
  xout iRes
endop

; ---------------------------------------------------------------------------
; gammaSezione — calcola l'onset assoluto di una sezione e ne restituisce
; il contesto.
;
;   iPrevEnd  fine della sezione precedente (0 per la prima)
;   iDurata   durata nominale in secondi
;   iRatio    ratio_temporale
;   iOffset   offset_inizio: >0 pausa, <0 sovrapposizione
;   iEnvTab   f-table dell'inviluppo di sezione
;
; Restituisce iSec[] con gli indici $S_*. La fine della sezione si ricava
; come iSec[$S_START] + iSec[$S_DURATION].
;
; Il Python calcolava questi stessi valori due volte, in plan_render_jobs()
; e in _prepare_plot_data(), con il rischio che divergessero.
; ---------------------------------------------------------------------------
opcode gammaSezione, i[], iiiii
  iPrevEnd, iDurata, iRatio, iOffset, iEnvTab xin
  iRatio = (iRatio <= 0) ? 1 : iRatio
  iSec[] init $S_CFG_LEN
  iSec[$S_START]    = max(0, iPrevEnd + iOffset)
  iSec[$S_DURATION] = iDurata * iRatio
  iSec[$S_RATIO]    = iRatio
  iSec[$S_ENV_TAB]  = iEnvTab
  xout iSec
endop

; ---------------------------------------------------------------------------
; gammaCfg — costruisce la configurazione di un layer.
; ---------------------------------------------------------------------------
opcode gammaCfg, i[], iiiiiiii
  iLifeS, iLifeE, iNum, iTiming, iShape, iBrk, iLeeway, iSafety xin
  iCfg[] init $L_CFG_LEN
  iCfg[$L_LIFE_START]   = iLifeS
  iCfg[$L_LIFE_END]     = iLifeE
  iCfg[$L_NUM_ATTIV]    = iNum
  iCfg[$L_TIMING]       = iTiming
  iCfg[$L_TIMING_SHAPE] = iShape
  iCfg[$L_BRK_TAB]      = iBrk
  iCfg[$L_LEEWAY]       = iLeeway
  iCfg[$L_SAFETY]       = iSafety
  xout iCfg
endop
