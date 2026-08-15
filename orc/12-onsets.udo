; ============================================================================
; 12-onsets.udo — modelli di distribuzione temporale delle attivazioni
; ============================================================================
; Porta in Csound la classe TimeScheduler del Python
; (generative_composerYaml2.py:78-132).
;
; Il progresso base e' np.linspace(0, 1, N, endpoint=False), cioe' i/N:
; l'ultimo evento non cade mai sulla durata esatta.
; ============================================================================

; ---------------------------------------------------------------------------
; gOnsetsBrk — valuta la spezzata di un timing_model 'breakpoint'.
; iTab contiene terne [t, v, shape] appiattite: shape appartiene al punto di
; ARRIVO e modella il segmento che lo precede, come nel Python.
; ---------------------------------------------------------------------------
opcode gOnsetsBrk, i, ii
  iTab, iX xin
  iNPts = int(ftlen(iTab) / 3)
  iOut = iX
  iFound = 0
  ii = 0
  while ii < iNPts - 1 && iFound == 0 do
    it0 = tab_i(ii * 3 + 0, iTab)
    iv0 = tab_i(ii * 3 + 1, iTab)
    it1 = tab_i((ii + 1) * 3 + 0, iTab)
    iv1 = tab_i((ii + 1) * 3 + 1, iTab)
    ish = tab_i((ii + 1) * 3 + 2, iTab)
    ish = (ish <= 0) ? 1 : ish

    if iX >= it0 && iX < it1 then
      iSeg = (it1 == it0) ? 0 : (iX - it0) / (it1 - it0)
      iOut = iv0 + (iv1 - iv0) * (iSeg ^ ish)
      iFound = 1
    endif
    ii += 1
  od

  ; oltre l'ultimo breakpoint il progresso resta fermo sul suo valore
  if iFound == 0 then
    iLast = tab_i((iNPts - 1) * 3 + 0, iTab)
    if iX >= iLast then
      iOut = tab_i((iNPts - 1) * 3 + 1, iTab)
    endif
  endif
  xout iOut
endop

; ---------------------------------------------------------------------------
; gGenOnsets — restituisce iN onset in [0, iDur).
;   iModel  $TM_*
;   iShape  esponente per accelerando / ritardando
;   iBrkTab f-table dei breakpoint (usata solo da $TM_BREAKPOINT)
; ---------------------------------------------------------------------------
opcode gGenOnsets, i[], iiiii
  iModel, iShape, iBrkTab, iDur, iN xin

  iN = int(max(0, iN))
  iOut[] init max(1, iN)

  if iN == 0 then
    iOut[0] = 0
  elseif iN == 1 then
    iOut[0] = 0
  else
    iShape = (iShape <= 0) ? 2 : iShape

    if iModel == $TM_STOCHASTIC then
      ; np.sort(np.random.rand(N)) — `sorta` e' l'equivalente nativo
      iR[] init iN
      ii = 0
      while ii < iN do
        iR[ii] = random:i(0, 1)
        ii += 1
      od
      iS[] sorta iR
      ii = 0
      while ii < iN do
        iOut[ii] = iS[ii] * iDur
        ii += 1
      od

    else
      ii = 0
      while ii < iN do
        ibase = ii / iN                      ; linspace(0,1,N,endpoint=False)
        if iModel == $TM_RITARDANDO then
          iprog = ibase ^ iShape
        elseif iModel == $TM_ACCELERANDO then
          iprog = 1 - (1 - ibase) ^ iShape
        elseif iModel == $TM_BREAKPOINT then
          iprog = gOnsetsBrk(iBrkTab, ibase)
        else
          iprog = ibase
        endif
        iOut[ii] = iprog * iDur
        ii += 1
      od
    endif
  endif
  xout iOut
endop
