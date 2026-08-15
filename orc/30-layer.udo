; ============================================================================
; 30-layer.udo — generatore di layer
; ============================================================================
; Cuore della migrazione. Porta in un'unica UDO:
;
;   GenerativeComposer._process_layer()             (lifespan, buffer, onset)
;   GenerativeComposer._generate_params_from_mask() (clipping, glissandi,
;                                                    derivati, default)
;   GenerativeComposer._valida_parametri()          (rifiuto e ritentativo)
;   la costruzione della riga di score `i "Voce" ...` in generate_csd()
;
; Nel Python questi quattro passaggi erano separati da una serializzazione su
; file: parametri -> stringa di score -> riparsing da parte di Csound. Qui
; `schedule` li collega direttamente, quindi il formato di score non esiste
; piu' come superficie di errore.
; ============================================================================

; default di moltiplicatore_durata: random.choice([1, 1.25, 1.6])
gi_molt_default ftgen 903, 0, -3, -2, 1, 1.25, 1.6

; ---------------------------------------------------------------------------
; gTabMinPos — minimo valore strettamente positivo di una f-table.
; Ex `min(r for r in params['ritmi'] if r > 0)`.
; ---------------------------------------------------------------------------
opcode gTabMinPos, i, i
  iT xin
  iN = ftlen(iT)
  iOut = 0
  ii = 0
  while ii < iN do
    iv = tab_i(ii, iT)
    if iv > 0 && (iOut == 0 || iv < iOut) then
      iOut = iv
    endif
    ii += 1
  od
  xout iOut
endop

; ---------------------------------------------------------------------------
; gammaLayer — genera e schedula tutte le voci di un layer.
;
;   iCfg[]  configurazione del layer  (indici $L_*)
;   iMs[]   maschera dello stato iniziale
;   iMe[]   maschera dello stato finale (== iMs per un layer statico)
;   iSec[]  contesto della sezione     (indici $S_*)
;
; Restituisce il numero di voci schedulate.
; ---------------------------------------------------------------------------
opcode gammaLayer, i, i[]i[]i[]i[]
  iCfg[], iMs[], iMe[], iSec[] xin

  iLifeStart = iCfg[$L_LIFE_START]
  iLifeEnd   = iCfg[$L_LIFE_END]
  iNumAttiv  = iCfg[$L_NUM_ATTIV]
  iTiming    = iCfg[$L_TIMING]
  iTShape    = iCfg[$L_TIMING_SHAPE]
  iBrkTab    = iCfg[$L_BRK_TAB]
  iLeeway    = iCfg[$L_LEEWAY]
  iSafety    = iCfg[$L_SAFETY]
  iSafetyFlag = (iSafety != 0) ? 1 : 0

  iSecStart = iSec[$S_START]
  iSecDur   = iSec[$S_DURATION]
  iRatio    = iSec[$S_RATIO]
  iSecEnv   = iSec[$S_ENV_TAB]

  ; --- 1. finestra di attivita' del layer --------------------------------
  iLayerStart = iSecStart + iLifeStart * iSecDur
  iLayerDur   = (iLifeEnd - iLifeStart) * iSecDur
  iVoci = 0

  if iLayerDur <= 0 then
    prints "  ! layer con durata nulla o negativa: saltato\n"
  else
    ; --- 2. cuscinetto di sicurezza -------------------------------------
    ; Calcolato sulla maschera di ARRIVO, come nel Python: e' li' che i
    ; valori sono tipicamente piu' grandi e il rischio di sbordare massimo.
    iMaxHarm = gMaskMaxNum(iMe, $P_DURATA_ARM, 1) * iRatio
    iMaxMult = gMaskMaxNum(iMe, $P_MOLT_DURATA, 1.6)
    iBuffer  = (iSafety != 0) ? iMaxHarm * iMaxMult : 0
    iGenDur  = iLayerDur - iBuffer

    if iGenDur <= 0 then
      prints "  ! cuscinetto (%.2fs) >= finestra layer (%.2fs): nessun evento\n", iBuffer, iLayerDur
    else
      iOnsets[] gGenOnsets iTiming, iTShape, iBrkTab, iGenDur, iNumAttiv
      iNOn = (iNumAttiv < 1) ? 0 : int(iNumAttiv)

      ; --- 3. per ogni attivazione --------------------------------------
      io = 0
      while io < iNOn do
        iOnRel = iOnsets[io]
        iAbsOnset = iLayerStart + iOnRel
        iProg = (iGenDur > 0) ? iOnRel / iGenDur : 0

        iCM[] gMaskLerp iMs, iMe, iProg

        iDens = round(gMaskGet(iCM, $P_DENSITA, 1))
        iDens = max(0, iDens)

        ; --- 4. cluster di eventi simultanei ----------------------------
        ic = 0
        while ic < iDens do

          ; ritentativi: identico al `for attempt in range(10)` del Python
          iTry = 0
          iOk = 0
          while iTry < 10 && iOk == 0 do

            ; durata_armonica scalata da ratio_temporale
            iMev[] gMaskScale iCM, $P_DURATA_ARM, iRatio

            iOttava   = round(limit(gMaskGet(iMev, $P_OTTAVA, 5), $OTTAVA_MIN, $OTTAVA_MAX))
            iRegistro = int(gMaskGet(iMev, $P_REGISTRO, 5))

            ; --- gerarchia del glissando: offset > arrivo assoluto > statico
            if gMaskIsSet(iMev, $P_OFF_OTTAVA) == 1 || gMaskIsSet(iMev, $P_OFF_REGISTRO) == 1 then
              iOttavaArr   = iOttava   + gMaskGet(iMev, $P_OFF_OTTAVA, 0)
              iRegistroArr = iRegistro + gMaskGet(iMev, $P_OFF_REGISTRO, 0)
            elseif gMaskIsSet(iMev, $P_OTTAVA_ARR) == 1 || gMaskIsSet(iMev, $P_REGISTRO_ARR) == 1 then
              iOttavaArr   = gMaskGet(iMev, $P_OTTAVA_ARR, iOttava)
              iRegistroArr = gMaskGet(iMev, $P_REGISTRO_ARR, iRegistro)
            else
              iOttavaArr   = iOttava
              iRegistroArr = iRegistro
            endif
            iOttavaArr   = round(limit(iOttavaArr, $OTTAVA_MIN, $OTTAVA_MAX))
            iRegistroArr = int(limit(iRegistroArr, $REGISTRO_MIN, $REGISTRO_MAX))

            iDyn     = gMaskGet(iMev, $P_DINAMICA, $DYN_mf)
            iDurArm  = gMaskGet(iMev, $P_DURATA_ARM, 1)
            if gMaskIsSet(iMev, $P_MOLT_DURATA) == 1 then
              iMolt = gMaskGet(iMev, $P_MOLT_DURATA, 1)
            else
              iMolt = gChoiceT(gi_molt_default, 0)
            endif
            iRitTab  = gRhythmTab(gMaskGet(iMev, $P_RITMI, $RIT_MEDI))
            iNonlin  = gMaskGet(iMev, $P_NONLINEAR, 3)
            iJitterS = gMaskGet(iMev, $P_JITTER, 0.05)
            iInvAtt  = gMaskGet(iMev, $P_INV_ATTACCO, $ENV_lineare)
            iSenso   = gMaskGet(iMev, $P_SENSO, 1)

            iDurTot = iDurArm * iMolt

            ; --- validazione: la voce deve durare piu' del suo evento piu' breve
            iMinRitmo = gTabMinPos(iRitTab)
            iMinEvDur = (iMinRitmo > 0) ? iDurArm / iMinRitmo : 0

            if iMinRitmo > 0 && iDurTot > iMinEvDur then
              iOk = 1

              ; --- 5. tempo reale dell'evento, jitter incluso -------------
              iJit = (iJitterS > 0) ? gNormal(0, iJitterS) : 0
              iEvTime = iAbsOnset + iJit

              iBonus = (iLeeway > 0) ? random:i(0, iLeeway) : 0
              iDesired = iDurTot + iBonus
              iLayerEnd = iLayerStart + iLayerDur + iLeeway
              iAvail = max(0, iLayerEnd - iEvTime)
              iFinalDur = min(iDesired, iAvail)

              gi_id_comp += 1

              if iFinalDur > 0 then
                ; gi_dump == 2: si scrive il CSV degli eventi ma non si
                ; schedula nulla. `-n` non basta per misurare il solo costo
                ; compositivo: sopprime la scrittura del file audio, non il
                ; calcolo del segnale.
                if gi_dump != 2 then
                  schedule "Voce", max(0.001, iEvTime), iFinalDur, \
                      iRitTab, iDurArm, iDyn, iOttava, iRegistro, \
                      iOttavaArr, iRegistroArr, 0, gi_id_comp, iNonlin, \
                      iSenso, iInvAtt, iSecEnv, iSecStart, iSecDur, \
                      iLeeway, iSafetyFlag
                endif
                iVoci += 1

                if gi_dump != 0 then
                  fprints gSdumpFile, "%.4f,%.4f,%d,%.4f,%.6f,%d,%d,%d,%d,%d,%d,%d,%d,%.4f,%.4f\n", \
                      max(0.001, iEvTime), iFinalDur, iRitTab, iDurArm, iDyn, \
                      iOttava, iRegistro, iOttavaArr, iRegistroArr, \
                      gi_id_comp, iNonlin, iSenso, iInvAtt, iSecStart, iSecDur
                endif
              endif
            endif

            iTry += 1
          od

          if iOk == 0 then
            prints "  ! impossibile generare parametri validi dopo 10 tentativi\n"
          endif

          ic += 1
        od

        io += 1
      od
    endif
  endif

  xout iVoci
endop

