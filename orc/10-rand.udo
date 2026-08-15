; ============================================================================
; 10-rand.udo — primitive stocastiche
; ============================================================================
; Sostituisce le chiamate a `random`, `numpy.random` e `random.choices`
; sparse in generative_composerYaml2.py.
;
; Tutte a i-rate: la composizione e' interamente decisa a tempo di init.
; ============================================================================

; ---------------------------------------------------------------------------
; gRandInt — intero uniforme in [iLo, iHi], estremi INCLUSI.
; Equivalente di random.randint(). `random:i` e' continuo e mai inclusivo
; sull'estremo alto: serve la correzione esplicita.
; ---------------------------------------------------------------------------
opcode gRandInt, i, ii
  iLo, iHi xin
  if iHi <= iLo then
    iOut = round(iLo)
  else
    iOut = int(random:i(round(iLo), round(iHi) + 0.999999))
    iOut = max(round(iLo), min(round(iHi), iOut))
  endif
  xout iOut
endop

; ---------------------------------------------------------------------------
; gChoiceT — scelta pesata da due f-table.
;   iTVal  tabella dei valori
;   iTW    tabella dei pesi; se <= 0 la scelta e' uniforme
; Equivalente di random.choices(choices, weights=..., k=1)[0].
; ---------------------------------------------------------------------------
opcode gChoiceT, i, ii
  iTVal, iTW xin
  iN = ftlen(iTVal)

  if iN <= 0 then
    iOut = 0
  elseif iTW <= 0 then
    iOut = tab_i(gRandInt(0, iN - 1), iTVal)
  else
    ; somma dei pesi
    iSum = 0
    ii = 0
    while ii < iN do
      iSum += tab_i(ii, iTW)
      ii += 1
    od

    if iSum <= 0 then
      iOut = tab_i(gRandInt(0, iN - 1), iTVal)
    else
      iR = random:i(0, iSum)
      iAcc = 0
      ii = 0
      iOut = tab_i(iN - 1, iTVal)
      iDone = 0
      while ii < iN && iDone == 0 do
        iAcc += tab_i(ii, iTW)
        if iR <= iAcc then
          iOut = tab_i(ii, iTVal)
          iDone = 1
        endif
        ii += 1
      od
    endif
  endif
  xout iOut
endop

; ---------------------------------------------------------------------------
; gChoiceX — scelta pesata con CROSSFADE fra due set di pesi.
; Replica il Blocco 5 di _interpolate_mask(): quando le `choices` dei due
; stati coincidono, i pesi vengono interpolati linearmente. Qui l'interpolazione
; avviene al momento del sorteggio, senza allocare tabelle intermedie.
; ---------------------------------------------------------------------------
opcode gChoiceX, i, iiii
  iTVal, iTWa, iTWb, iT xin
  iN = ftlen(iTVal)
  iT = limit(iT, 0, 1)

  if iN <= 0 then
    iOut = 0
  else
    iSum = 0
    ii = 0
    while ii < iN do
      iWa = (iTWa > 0) ? tab_i(ii, iTWa) : 1
      iWb = (iTWb > 0) ? tab_i(ii, iTWb) : 1
      iSum += iWa * (1 - iT) + iWb * iT
      ii += 1
    od

    if iSum <= 0 then
      iOut = tab_i(gRandInt(0, iN - 1), iTVal)
    else
      iR = random:i(0, iSum)
      iAcc = 0
      ii = 0
      iOut = tab_i(iN - 1, iTVal)
      iDone = 0
      while ii < iN && iDone == 0 do
        iWa = (iTWa > 0) ? tab_i(ii, iTWa) : 1
        iWb = (iTWb > 0) ? tab_i(ii, iTWb) : 1
        iAcc += iWa * (1 - iT) + iWb * iT
        if iR <= iAcc then
          iOut = tab_i(ii, iTVal)
          iDone = 1
        endif
        ii += 1
      od
    endif
  endif
  xout iOut
endop

; ---------------------------------------------------------------------------
; gNormal — gaussiana con media e deviazione standard arbitrarie.
; `gauss:i(x)` restituisce N(0, x/…) centrata in zero: qui si normalizza a
; mean/std espliciti, come np.random.normal(loc, scale).
; ---------------------------------------------------------------------------
opcode gNormal, i, ii
  iMean, iStd xin
  if iStd <= 0 then
    iOut = iMean
  else
    ; gauss:i(k) genera valori in ~[-k, k] con distribuzione normale;
    ; il fattore 1/3 riporta k a una deviazione standard.
    iOut = iMean + gauss:i(iStd * 3) / 3
  endif
  xout iOut
endop

; ---------------------------------------------------------------------------
; gArrToTab — copia un i-array in una nuova f-table (GEN2, size differita).
; Serve per far attraversare i confini di UDO/instr a liste di lunghezza
; variabile, che gli i-array non possono superare via `schedule`.
; ---------------------------------------------------------------------------
opcode gArrToTab, i, i[]
  iA[] xin
  iN = lenarray(iA)
  iT ftgen 0, 0, -iN, -2, 0
  ii = 0
  while ii < iN do
    tabw_i iA[ii], ii, iT
    ii += 1
  od
  xout iT
endop
