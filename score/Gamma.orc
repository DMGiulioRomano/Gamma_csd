; ============================================================================
; score/Gamma.orc — partitura "Gamma", sezione I
; ============================================================================
; Traduzione diretta di yaml/Gamma.yaml (sezione I) nel DSL Csound.
;
; Corrispondenza con il YAML:
;   nome_sezione/durata/ratio_temporale/offset_inizio -> gammaSezione(...)
;   nome_layer/lifespan/num_attivazioni/timing_model  -> gammaCfg(...)
;   stato_iniziale / stato_finale                     -> due maschere iMs/iMe
;   stato_unico                                       -> una sola maschera,
;                                                        passata due volte
;
; ATTENZIONE alla tipizzazione dei range. Nel Python, `range: [24, 32]` con
; due interi produceva random.randint (valori INTERI), mentre `range: [0.8, 4]`
; produceva random.uniform (valori continui): la distribuzione dipendeva dal
; tipo letterale scritto nel YAML. Qui la scelta e' esplicita:
;   $MRANGEI  -> intero, estremi inclusi   (ex randint)
;   $MRANGE   -> continuo                  (ex uniform)
; ============================================================================

; --- tabelle della partitura ------------------------------------------------
; pattern ritmico esplicito condiviso da piu' layer
gi_rit_gamma  ftgen 0, 0, 0, -2, 3, 2, 4, 5, 3, 2, 4, 1, 3, 2, 4
gi_rit_campana ftgen 0, 0, 0, -2, 1, 2, 1, 2, 1

; nonlinear_mode: choices [1, 0] con pesi diversi fra stato iniziale e finale
gi_nl_vals    ftgen 0, 0, 0, -2, 1, 0
gi_nl_w_82    ftgen 0, 0, 0, -2, 0.8, 0.2
gi_nl_w_46    ftgen 0, 0, 0, -2, 0.4, 0.6

instr Partitura
    gi_dump = $DUMP
    iInitOk = gammaInit()

    iVoci = 0
    iPrevEnd = 0

    ; ========================================================================
    ; I. Nascita Lenta di Cluster        durata 154s, inviluppo 'continua'
    ; ========================================================================
    iSec[] gammaSezione iPrevEnd, 154, 1, 0, $SENV_continua
    prints "\n=== Sezione I  inizio %.2fs  durata %.2fs ===\n", iSec[$S_START], iSec[$S_DURATION]

    ; ------------------------------------------------------------------------
    ; layer "salita di gamma"
    ; ------------------------------------------------------------------------
    prints "  -- salita di gamma --\n"
    iCfg[] gammaCfg 0, 0.76, 20, $TM_ACCELERANDO, 2.0, 0, 0, 1

    iA[] init $MASK_LEN
    $MRANGEI(iA'$P_OTTAVA'0'2)
    $MRANGEI(iA'$P_REGISTRO'1'3)
    $MRANGEI(iA'$P_DURATA_ARM'24'32)
    $MRANGEI(iA'$P_DENSITA'2'4)
    $MRANGE(iA'$P_JITTER'0'0)
    $MVAL(iA'$P_DINAMICA'$DYN_ff)
    $MVAL(iA'$P_RITMI'gi_rit_gamma)
    $MCHOICE(iA'$P_NONLINEAR'gi_nl_vals'gi_nl_w_82)
    $MVAL(iA'$P_INV_ATTACCO'$ENV_lineare)

    iB[] init $MASK_LEN
    $MVAL(iB'$P_DINAMICA'$DYN_mf)
    $MRANGEI(iB'$P_OTTAVA'3'8)
    $MSHAPE(iB'$P_OTTAVA'2.0)
    $MRANGEI(iB'$P_REGISTRO'1'20)
    $MRANGEI(iB'$P_DURATA_ARM'12'24)
    $MRANGEI(iB'$P_DENSITA'4'9)
    $MCHOICE(iB'$P_NONLINEAR'gi_nl_vals'gi_nl_w_46)

    iVoci += gammaLayer(iCfg, iA, iB, iSec)

    ; ------------------------------------------------------------------------
    ; layer "scintillii"
    ; ------------------------------------------------------------------------
    prints "  -- scintillii --\n"
    iCfg2[] gammaCfg 0.5, 0.74, 50, $TM_STOCHASTIC, 0, 0, 5, 0

    iC[] init $MASK_LEN
    $MVAL(iC'$P_DINAMICA'$DYN_ppp)
    $MRANGEI(iC'$P_OTTAVA'5'8)
    $MRANGEI(iC'$P_REGISTRO'1'8)
    $MRANGE(iC'$P_DURATA_ARM'0.8'4)
    $MRANGEI(iC'$P_OFF_REGISTRO'-3'3)
    $MRANGEI(iC'$P_DENSITA'5'10)
    $MRANGE(iC'$P_JITTER'2.3'6.6)
    $MCHOICE(iC'$P_NONLINEAR'gi_nl_vals'gi_nl_w_46)
    $MVAL(iC'$P_INV_ATTACCO'$ENV_lineare)
    $MVAL(iC'$P_RITMI'gi_rit_gamma)

    iD[] init $MASK_LEN
    $MVAL(iD'$P_DINAMICA'$DYN_ff)
    $MSHAPE(iD'$P_DINAMICA'2.0)
    $MRANGEI(iD'$P_OTTAVA'5'8)
    $MRANGEI(iD'$P_REGISTRO'1'50)
    $MRANGE(iD'$P_DURATA_ARM'0.72'2.4)
    $MRANGEI(iD'$P_OFF_REGISTRO'-10'10)
    $MRANGE(iD'$P_JITTER'0.6'1.6)
    $MRANGEI(iD'$P_DENSITA'10'40)
    $MCHOICE(iD'$P_NONLINEAR'gi_nl_vals'gi_nl_w_46)
    $MVAL(iD'$P_INV_ATTACCO'$ENV_impulsivo)
    $MVAL(iD'$P_RITMI'gi_rit_gamma)

    iVoci += gammaLayer(iCfg2, iC, iD, iSec)

    ; ------------------------------------------------------------------------
    ; layer "scampanello"
    ; ------------------------------------------------------------------------
    prints "  -- scampanello --\n"
    iCfg3[] gammaCfg 0.76, 1, 30, $TM_RITARDANDO, 2.4, 0, 0, 1

    iE[] init $MASK_LEN
    $MRANGEI(iE'$P_OTTAVA'2'8)
    $MRANGEI(iE'$P_REGISTRO'1'20)
    $MRANGEI(iE'$P_DURATA_ARM'9'12)
    $MRANGEI(iE'$P_DENSITA'40'60)
    $MRANGE(iE'$P_JITTER'0'0.01)
    $MVAL(iE'$P_DINAMICA'$DYN_ff)
    $MVAL(iE'$P_RITMI'gi_rit_campana)
    $MCHOICE(iE'$P_NONLINEAR'gi_nl_vals'gi_nl_w_82)
    $MVAL(iE'$P_INV_ATTACCO'$ENV_impulsivo_fiodena)
    $MVAL(iE'$P_SENSO'-1)

    iF[] init $MASK_LEN
    $MVAL(iF'$P_DINAMICA'$DYN_f)
    $MRANGE(iF'$P_JITTER'0.3'1.6)
    $MRANGEI(iF'$P_OTTAVA'3'7)
    $MRANGEI(iF'$P_REGISTRO'1'20)
    $MRANGE(iF'$P_DURATA_ARM'4.5'9)
    $MRANGEI(iF'$P_DENSITA'1'7)
    $MSHAPE(iF'$P_DENSITA'0.1)
    $MCHOICE(iF'$P_NONLINEAR'gi_nl_vals'gi_nl_w_46)

    iVoci += gammaLayer(iCfg3, iE, iF, iSec)

    iPrevEnd = iSec[$S_START] + iSec[$S_DURATION]

    prints "\n=== %d voci schedulate, fine partitura a %.2fs ===\n", iVoci, iPrevEnd
    turnoff
endin
