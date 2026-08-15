; ============================================================================
; 11-mask.udo — maschere di tendenza: interpolazione e campionamento
; ============================================================================
; Porta in Csound:
;   GenerativeComposer._interpolate_mask()      -> gMaskLerp
;   GenerativeComposer._generate_params_from_mask() (parte generica) -> gMaskSample
;
; Il Python trattava ogni combinazione (range/mean/value/choices) con un
; blocco `if` dedicato. Qui la maschera ha un layout uniforme (vedi
; 00-config.orc) e la logica e' una sola, valida per tutti i parametri.
; ============================================================================

; ---------------------------------------------------------------------------
; gMaskLerp — maschera intermedia fra iA e iB al progresso iProg (0..1).
;
; Regole (le prime due replicano la "gestione dei parametri asimmetrici"
; del Python: un parametro definito in un solo stato resta valido per tutto
; il layer, non e' un errore):
;   1. A assente          -> si usa B
;   2. B assente          -> si usa A
;   3. shape              -> preso dallo stato di ARRIVO, come nel Python
;   4. modi numerici uguali        -> interpolazione lineare degli operandi
;   5. CHOICE su stessa lista      -> crossfade dei pesi ($MODE_CHOICE_X)
;   6. VALUE/VALUE categoriale     -> crossfade probabilistico ($MODE_VALUE_X)
;   7. tutto il resto              -> scalino al 50%
; ---------------------------------------------------------------------------
opcode gMaskLerp, i[], i[]i[]i
  iA[], iB[], iProg xin
  iOut[] init $MASK_LEN

  iProg = limit(iProg, 0, 1)
  ip = 0
  while ip < $NPAR do
    ibase = ip * $STRIDE
    imA = iA[ibase]
    imB = iB[ibase]

    if imA == $MODE_UNSET && imB == $MODE_UNSET then
      ; nulla da fare: iOut resta a zero (UNSET)
      ik = 0
      while ik < $STRIDE do
        iOut[ibase + ik] = 0
        ik += 1
      od

    elseif imA == $MODE_UNSET || imB == $MODE_UNSET then
      ; un solo stato definisce il parametro: si copia quello
      isrc = (imA == $MODE_UNSET) ? 1 : 0
      ik = 0
      while ik < $STRIDE do
        iOut[ibase + ik] = (isrc == 1) ? iB[ibase + ik] : iA[ibase + ik]
        ik += 1
      od

    else
      ishape = iB[ibase + 5]
      ishape = (ishape <= 0) ? 1 : ishape
      ipr = iProg ^ ishape
      icat = tab_i(ip, gi_par_categorical)

      if imA == imB && imA >= $MODE_VALUE && imA <= $MODE_NORMAL && icat == 0 then
        ; --- caso 4: interpolazione lineare degli operandi ---
        iOut[ibase + 0] = imA
        iOut[ibase + 1] = iA[ibase + 1] + (iB[ibase + 1] - iA[ibase + 1]) * ipr
        iOut[ibase + 2] = iA[ibase + 2] + (iB[ibase + 2] - iA[ibase + 2]) * ipr
        iOut[ibase + 3] = 0
        iOut[ibase + 4] = 0
        iOut[ibase + 5] = ishape

      elseif imA == $MODE_CHOICE && imB == $MODE_CHOICE && iA[ibase+1] == iB[ibase+1] then
        ; --- caso 5: stessa lista di valori, pesi in crossfade ---
        iOut[ibase + 0] = $MODE_CHOICE_X
        iOut[ibase + 1] = iA[ibase + 1]
        iOut[ibase + 2] = iA[ibase + 2]
        iOut[ibase + 3] = iB[ibase + 2]
        iOut[ibase + 4] = ipr
        iOut[ibase + 5] = ishape

      elseif imA == $MODE_VALUE && imB == $MODE_VALUE && icat == 1 then
        ; --- caso 6: due etichette diverse, transizione probabilistica ---
        if iA[ibase + 1] == iB[ibase + 1] then
          iOut[ibase + 0] = $MODE_VALUE
          iOut[ibase + 1] = iA[ibase + 1]
        else
          iOut[ibase + 0] = $MODE_VALUE_X
          iOut[ibase + 1] = iA[ibase + 1]
          iOut[ibase + 2] = iB[ibase + 1]
          iOut[ibase + 4] = ipr
        endif
        iOut[ibase + 3] = 0
        iOut[ibase + 5] = ishape

      else
        ; --- caso 7: scalino ---
        ik = 0
        while ik < $STRIDE do
          iOut[ibase + ik] = (ipr < 0.5) ? iA[ibase + ik] : iB[ibase + ik]
          ik += 1
        od
      endif
    endif

    ip += 1
  od
  xout iOut
endop

; ---------------------------------------------------------------------------
; gMaskGet — campiona UN parametro dalla maschera.
; Se il parametro e' $MODE_UNSET restituisce iDefault.
; ---------------------------------------------------------------------------
opcode gMaskGet, i, i[]ii
  iM[], iPar, iDefault xin
  ibase = iPar * $STRIDE
  imode = iM[ibase]
  ia = iM[ibase + 1]
  ib = iM[ibase + 2]
  ic = iM[ibase + 3]
  id = iM[ibase + 4]

  if imode == $MODE_UNSET then
    iOut = iDefault
  elseif imode == $MODE_VALUE then
    iOut = ia
  elseif imode == $MODE_UNIFORM then
    iOut = (ib <= ia) ? ia : random:i(ia, ib)
  elseif imode == $MODE_UNIFORM_I then
    iOut = gRandInt(ia, ib)
  elseif imode == $MODE_NORMAL then
    iOut = gNormal(ia, ib)
  elseif imode == $MODE_CHOICE then
    iOut = gChoiceT(ia, ib)
  elseif imode == $MODE_CHOICE_X then
    iOut = gChoiceX(ia, ib, ic, id)
  elseif imode == $MODE_VALUE_X then
    iOut = (random:i(0, 1) < id) ? ib : ia
  else
    iOut = iDefault
  endif
  xout iOut
endop

; ---------------------------------------------------------------------------
; gMaskIsSet — 1 se il parametro e' definito nella maschera, 0 altrimenti.
; Serve alla gerarchia offset / arrivo assoluto / statico dei glissandi.
; ---------------------------------------------------------------------------
opcode gMaskIsSet, i, i[]i
  iM[], iPar xin
  xout (iM[iPar * $STRIDE] == $MODE_UNSET) ? 0 : 1
endop

; ---------------------------------------------------------------------------
; gMaskScale — moltiplica gli operandi numerici di un parametro per iFactor.
; Usata per applicare `ratio_temporale` a durata_armonica, come faceva
; _process_layer() riscalando il range prima di generare l'evento.
; ---------------------------------------------------------------------------
opcode gMaskScale, i[], i[]ii
  iM[], iPar, iFactor xin
  iOut[] = iM
  ibase = iPar * $STRIDE
  imode = iOut[ibase]
  if imode >= $MODE_VALUE && imode <= $MODE_NORMAL then
    iOut[ibase + 1] = iOut[ibase + 1] * iFactor
    iOut[ibase + 2] = iOut[ibase + 2] * iFactor
  endif
  xout iOut
endop

; ---------------------------------------------------------------------------
; gMaskMaxNum — estremo superiore plausibile di un parametro numerico.
; Replica il calcolo del "cuscinetto di sicurezza", che nel Python leggeva
; direttamente `mask['durata_armonica']['range'][1]` e il massimo di
; `moltiplicatore_durata['choices']`.
; ---------------------------------------------------------------------------
opcode gMaskMaxNum, i, i[]ii
  iM[], iPar, iDefault xin
  ibase = iPar * $STRIDE
  imode = iM[ibase]

  if imode == $MODE_UNSET then
    iOut = iDefault
  elseif imode == $MODE_VALUE then
    iOut = iM[ibase + 1]
  elseif imode == $MODE_UNIFORM || imode == $MODE_UNIFORM_I then
    iOut = iM[ibase + 2]
  elseif imode == $MODE_NORMAL then
    iOut = iM[ibase + 1] + 2 * iM[ibase + 2]
  elseif imode == $MODE_CHOICE || imode == $MODE_CHOICE_X then
    iT = iM[ibase + 1]
    iN = ftlen(iT)
    iOut = tab_i(0, iT)
    ii = 1
    while ii < iN do
      iv = tab_i(ii, iT)
      iOut = (iv > iOut) ? iv : iOut
      ii += 1
    od
  elseif imode == $MODE_VALUE_X then
    iOut = max(iM[ibase + 1], iM[ibase + 2])
  else
    iOut = iDefault
  endif
  xout iOut
endop
