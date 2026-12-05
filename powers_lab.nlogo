;; POWERS LAB 11  |  full-size stage, per-screen controllers, clear screen
;; NetLogo 7.0.x. Integer exponents, exact rational bases.
;; Every frame is one tick: GO is a forever button, animation speed is a slider.
;;
;; Screens (buttons 1-4 or keys 1-4):  Fission, Ladder, Race, Rules.
;; Controllers are grouped by screen on the right of the stage.
;; NetLogo cannot hide widgets, so the stage footer always names the controllers the current screen uses.

globals [
  mode blank?
  clock beat step-ticks last-sig steps dir cur-step
  cell-cap shown-count unit-value
  hcur bar-tgt bar-col bar-patches ladder-base probe-k probe-m probe-tag
  race-hi race-lo last-ti race-tags
  rule-t res-tag res-n
  new-tag t-title t-sub t-foot hud-title hud-sub
  readout-main readout-aux readout-law
  fx-queue
]

patches-own [ bar-k ]

breed [ markers marker ]
breed [ chips chip ]
breed [ cells cell ]
breed [ tokens token ]
breed [ runners runner ]
breed [ rings ring ]
breed [ sparks spark ]
breed [ tags tag ]

cells-own   [ idx tx ty sz-now sz-tgt col-now col-tgt ph ]
chips-own   [ cidx ]
tokens-own  [ sx sy gx gy kind cancel? dly popped? ]
runners-own [ series ]
rings-own   [ life life0 grow col0 ]
sparks-own  [ life life0 spd col0 ]

;; ------------------------------------------------------------------
;; PALETTE
;; ------------------------------------------------------------------
to-report dark? report theme = "Midnight" end
to-report c-bg-top report ifelse-value dark? [[ 14  22  46 ]] [[ 238 242 251 ]] end
to-report c-bg-bot report ifelse-value dark? [[  5   8  20 ]] [[ 208 218 238 ]] end
to-report c-panel  report ifelse-value dark? [[ 17  25  52 ]] [[ 250 252 255 ]] end
to-report c-edge   report ifelse-value dark? [[ 44  62 116 ]] [[ 176 190 222 ]] end
to-report c-grid   report ifelse-value dark? [[ 30  44  86 ]] [[ 218 226 243 ]] end
to-report c-ink    report ifelse-value dark? [[ 236 241 255 ]] [[ 24  32  62 ]] end
to-report c-mute   report ifelse-value dark? [[ 128 144 186 ]] [[ 92 106 140 ]] end
to-report c-pos    report ifelse-value dark? [[  76 144 255 ]] [[ 36  98 220 ]] end
to-report c-neg    report ifelse-value dark? [[ 255  98 108 ]] [[ 214  58  72 ]] end
to-report c-acc    report ifelse-value dark? [[  40 214 190 ]] [[  0 150 134 ]] end
to-report c-gold   report ifelse-value dark? [[ 255 200  72 ]] [[ 214 140  10 ]] end
to-report c-white  report [ 255 255 255 ] end

to-report mix [ c1 c2 t ] report (map [ [u v] -> round (u + (v - u) * t) ] c1 c2) end
to-report rgba [ c a ] report (list (item 0 c) (item 1 c) (item 2 c) (max (list 0 (min (list 255 (round a)))))) end
to-report sign-col [ v ] report ifelse-value (v < 0) [ c-neg ] [ ifelse-value (v = 0) [ c-mute ] [ c-pos ] ] end
to-report series-col [ s ] report ifelse-value (s = 0) [ c-pos ] [ ifelse-value (s = 1) [ c-acc ] [ c-gold ] ] end

to-report clamp [ v lo hi ] report max (list lo (min (list hi v))) end
to-report clampx [ x ] report clamp x (min-pxcor + 0.5) (max-pxcor - 0.5) end
to-report clampy [ y ] report clamp y (min-pycor + 0.5) (max-pycor - 0.5) end
to-report ease-io [ t ] report ifelse-value (t < 0.5) [ 4 * t * t * t ] [ 1 - ((2 - 2 * t) ^ 3) / 2 ] end
to-report ease-back [ t ] report 1 + 2.70158 * ((t - 1) ^ 3) + 1.70158 * ((t - 1) ^ 2) end
to-report sgn [ x ] report ifelse-value (x < 0) [ -1 ] [ 1 ] end
to-report arena-cy report 0.5 end

;; ------------------------------------------------------------------
;; EXACT MATHEMATICS
;; ------------------------------------------------------------------
to-report base-value report base-num / base-den end

to-report power-defined? [ b k ]
  if not is-number? b or not is-number? k [ report false ]
  if k != round k [ report false ]
  if b = 0 and k <= 0 [ report false ]
  report true
end

to-report power-number [ b k ]
  if not power-defined? b k [ error "Undefined power." ]
  if k = 0 [ report 1 ]
  report b ^ k
end

to-report gcd-int [ a b ]
  set a abs (round a)
  set b abs (round b)
  while [ b != 0 ] [ let rest-value a mod b set a b set b rest-value ]
  report max (list 1 a)
end

to-report rational-power [ nu de k ]
  if de <= 0 or not power-defined? (nu / de) k [ report [] ]
  let common gcd-int nu de
  let p nu / common
  let q de / common
  if k = 0 [ report [ 1 1 ] ]
  if p = 0 [ report [ 0 1 ] ]
  if abs p = 1 and q = 1 [ report (list (ifelse-value (p < 0 and abs k mod 2 = 1) [ -1 ] [ 1 ]) 1) ]
  if abs k > 64 [ report [] ]
  let top 1
  let bottom 1
  repeat abs k [
    if top > 9007199254740991 / abs p or bottom > 9007199254740991 / q [ report [] ]
    set top top * abs p
    set bottom bottom * q
  ]
  if k < 0 [ let temp top set top bottom set bottom temp ]
  if p < 0 and abs k mod 2 = 1 [ set top (- top) ]
  report (list top bottom)
end

to-report fraction-text [ pair ]
  if empty? pair [ report "undefined" ]
  if item 1 pair = 1 [ report (word item 0 pair) ]
  if item 0 pair = 0 [ report "0" ]
  report (word item 0 pair "/" item 1 pair)
end

to-report number-text [ value ]
  if value = 0 [ report "0" ]
  if abs value >= 10000000 or abs value < 0.0001 [
    let pw floor (log (abs value) 10)
    report (word precision (value / (10 ^ pw)) 3 "e" pw)
  ]
  report (word precision value 4)
end

to-report exact-text [ nu de k ] report fraction-text (rational-power nu de k) end

to-report decimal-text [ nu de k ]
  if not power-defined? (nu / de) k [ report "undefined" ]
  report number-text (power-number (nu / de) k)
end

to-report compact-text [ nu de k ]
  let ex exact-text nu de k
  if length ex <= 9 [ report ex ]
  report (word "~" decimal-text nu de k)
end

to-report base-text
  let common gcd-int base-num base-den
  let p base-num / common
  let q base-den / common
  if q = 1 and p >= 0 [ report (word p) ]
  if q = 1 [ report (word "(" p ")") ]
  report (word "(" p "/" q ")")
end

to-report ptxt [ k ] report ifelse-value (k < 0) [ (word "a^(" k ")") ] [ (word "a^" k) ] end

to-report growth-value [ s t ]
  if s = 0 [ report base-value ^ t ]
  if s = 1 [ report 1 + lin-rate * t ]
  report 1 + quad-rate * t * t
end

to-report rule-exp
  if rule-op = "Product" [ report rule-m + rule-r ]
  if rule-op = "Quotient" [ report rule-m - rule-r ]
  report rule-m * rule-r
end

to-report rule-left-ok?
  let b base-value
  if not power-defined? b rule-m [ report false ]
  if rule-op = "Power of power" [ report power-defined? (power-number b rule-m) rule-r ]
  if not power-defined? b rule-r [ report false ]
  if rule-op = "Quotient" and power-number b rule-r = 0 [ report false ]
  report true
end

to-report rule-left-val
  let b base-value
  if rule-op = "Product" [ report (power-number b rule-m) * (power-number b rule-r) ]
  if rule-op = "Quotient" [ report (power-number b rule-m) / (power-number b rule-r) ]
  report power-number (power-number b rule-m) rule-r
end

to-report rule-law-text
  if rule-op = "Product" [ report (word ptxt rule-m " x " ptxt rule-r "  =  " ptxt rule-exp) ]
  if rule-op = "Quotient" [ report (word ptxt rule-m " / " ptxt rule-r "  =  " ptxt rule-exp) ]
  report (word "(" ptxt rule-m ")^" rule-r "  =  " ptxt rule-exp)
end

;; ------------------------------------------------------------------
;; LIFECYCLE
;; ------------------------------------------------------------------
to startup setup end

;; Full reset of the stage. The chosen screen is kept.
to setup
  let keep mode
  clear-all
  set mode ifelse-value is-string? keep [ keep ] [ "Fission" ]
  set blank? false
  set cell-cap 240
  set ladder-base -2
  set last-sig []
  set hcur n-values 17 [ 0 ]
  set bar-tgt n-values 17 [ 0 ]
  set bar-col n-values 17 [ c-mute ]
  set bar-patches no-patches
  set race-tags []
  set fx-queue []
  set hud-title ""
  set hud-sub ""
  set readout-main ""
  set readout-aux ""
  set readout-law ""
  set step-ticks 19
  set beat 0
  set clock 0
  reset-ticks
  rebuild
  frame
end

;; Switch screen (screen buttons 1-4) and draw it at once, no need to press go.
to show-mode [ m ]
  set mode m
  set blank? false
  rebuild
  frame
end

;; Restart the animation of the current screen.
to replay
  set blank? false
  rebuild
  frame
end

;; Wipe the stage down to the plain background. go stops until replay, setup or a screen button.
to clear-screen
  set blank? true
  clear-turtles
  clear-drawing
  ask patches [ set pcolor mix c-bg-bot c-bg-top ((pycor - min-pycor) / (max-pycor - min-pycor)) ]
  set fx-queue []
  set last-sig []
  set hud-title ""
  set hud-sub ""
  set readout-main "screen cleared"
  set readout-aux "press replay, setup or a screen button"
  set readout-law ""
end

;; Put every controller back to its default (the theme is left as it is).
to reset-controls
  set base-num 2
  set base-den 1
  set exponent 3
  set speed 5
  set rule-op "Product"
  set rule-m 3
  set rule-r 2
  set lin-rate 2
  set quad-rate 0.5
  set horizon 10
  set autoplay? true
  set glow? true
  set log-scale? true
end

to-report signature
  report (list mode theme base-num base-den exponent rule-m rule-r rule-op lin-rate quad-rate horizon log-scale?)
end

to-report mode-hint
  if mode = "Fission" [ report "base, exponent" ]
  if mode = "Ladder" [ report "base, exponent, log scale" ]
  if mode = "Race" [ report "base, r, c, horizon, log scale" ]
  report "base, rule, m, r"
end

to go
  if blank? [ stop ]
  frame
end

;; One animation frame = one tick.
to frame
  if signature != last-sig [ rebuild ]
  set step-ticks max (list 4 round (34 - 3 * speed))
  set clock clock + 1
  set beat beat + 1 / step-ticks
  if mode = "Fission" [ animate-fission ]
  if mode = "Ladder" [ animate-ladder ]
  if mode = "Race" [ animate-race ]
  if mode = "Rules" [ animate-rules ]
  animate-fx
  update-hud
  tick
end

to rebuild
  clear-turtles
  clear-drawing
  set clock 0
  set beat 0
  set fx-queue []
  set last-ti -1
  set race-tags []
  set steps abs exponent
  set dir ifelse-value (exponent < 0) [ -1 ] [ 1 ]
  set cur-step -1
  set hud-title ""
  set hud-sub ""
  set readout-main ""
  set readout-aux ""
  set readout-law ""
  ask patches [ set bar-k -99 ]
  set bar-patches no-patches
  paint-background
  build-hud
  if mode = "Fission" [ build-fission ]
  if mode = "Ladder" [ build-ladder ]
  if mode = "Race" [ build-race ]
  if mode = "Rules" [ build-rules ]
  set last-sig signature
end

to invert-base
  if base-num = 0 [ stop ]
  let g gcd-int base-num base-den
  let p base-num / g
  let q base-den / g
  let new-n q * sgn p
  let new-d abs p
  if abs new-n <= 8 and new-d <= 8 [ set base-num new-n set base-den new-d ]
end

to random-base
  set base-num (random 17) - 8
  set base-den 1 + random 8
  set exponent (random 13) - 6
end

;; ------------------------------------------------------------------
;; BACKGROUND + HUD
;; ------------------------------------------------------------------
to-report bg-color [ px py ]
  let f (py - min-pycor) / (max-pycor - min-pycor)
  let base mix c-bg-bot c-bg-top f
  if (abs px = 29 and py >= -15 and py <= 13) or ((py = -15 or py = 13) and abs px <= 29) [ report c-edge ]
  if abs px < 29 and py > -15 and py < 13 [
    if mode = "Ladder" and py = ladder-base [ report c-edge ]
    report mix base c-panel 0.9
  ]
  report base
end

to paint-background
  ask patches [ set pcolor bg-color pxcor pycor ]
end

;; Label widths were tuned for patch size 10 and font 12. Scale them to the current patch size and the
;; view font size (14) so tags stay centred when the stage is enlarged.
to-report tscale report (10 / patch-size) * (14 / 12) end

to-report text-w [ txt ]
  if length txt = 0 [ report 0 ]
  report tscale * sum (map [ c -> ifelse-value (c = " ") [ 0.34 ] [ ifelse-value (member? c "il.,:|!1'()") [ 0.36 ] [ ifelse-value (member? c "mwMW") [ 0.95 ] [ 0.66 ] ] ] ] (n-values length txt [ i -> item i txt ]))
end

to make-tag [ x y txt col ]
  create-tags 1 [
    setxy (clampx (x + 0.5 * text-w txt)) (clampy y)
    set size 0
    set shape "circle"
    set label txt
    set label-color col
    set new-tag self
  ]
end

to put-tag [ t x y txt col ]
  if is-turtle? t [
    ask t [
      setxy (clampx (x + 0.5 * text-w txt)) (clampy y)
      set label txt
      set label-color col
    ]
  ]
end

to build-hud
  make-tag -29 16.5 "" c-ink
  set t-title new-tag
  make-tag -29 14.4 "" c-mute
  set t-sub new-tag
  make-tag -29 -16.8 "" c-mute
  set t-foot new-tag
end

to update-hud
  let foot (word "tick " ticks "    " mode "    speed " speed "    controllers: " mode-hint)
  ask t-title [ setxy (clampx (-29.2 + text-w hud-title)) 16.5 set label hud-title set label-color c-ink ]
  ask t-sub [ setxy (clampx (-29.2 + text-w hud-sub)) 14.4 set label hud-sub set label-color c-mute ]
  ask t-foot [ setxy (clampx (-29.2 + text-w foot)) -16.8 set label foot set label-color c-mute ]
end

;; ------------------------------------------------------------------
;; EFFECTS
;; ------------------------------------------------------------------
to queue-fx [ x y col n big ]
  set fx-queue lput (list x y col n big) fx-queue
end

to animate-fx
  foreach fx-queue [ q ->
    let x item 0 q
    let y item 1 q
    let col item 2 q
    let n item 3 q
    let big item 4 q
    if big > 0 [
      create-rings 1 [
        setxy (clampx x) (clampy y)
        set shape "ring"
        set size 1
        set life 0
        set life0 30
        set grow big
        set col0 col
        set color rgba col 220
      ]
    ]
    if n > 0 [
      create-sparks n [
        setxy (clampx x) (clampy y)
        set shape "circle"
        set size 0.4 + random-float 0.6
        set heading random 360
        set spd 0.15 + random-float 0.5
        set life 0
        set life0 25 + random 20
        set col0 col
        set color rgba col 230
      ]
    ]
  ]
  set fx-queue []
  ask rings [
    set life life + 1
    set size size + grow
    set color rgba col0 (220 * (1 - life / life0))
    if life >= life0 [ die ]
  ]
  ask sparks [
    set life life + 1
    fd spd
    set spd spd * 0.93
    set color rgba col0 (230 * (1 - life / life0))
    if life >= life0 [ die ]
  ]
end

;; ------------------------------------------------------------------
;; MODE 1: FISSION
;; ------------------------------------------------------------------
to build-fission
  set shown-count 0
  set unit-value 1
  if base-num = 0 [
    set hud-title "a = 0"
    set hud-sub "0^n = 0 only for n > 0; undefined for n <= 0"
    set readout-main "0^n"
    set readout-aux "choose a nonzero base"
    stop
  ]
  foreach range cell-cap [ i ->
    create-cells 1 [
      set idx i
      setxy 0 arena-cy
      set shape "cell"
      set size 0
      set sz-now 0
      set sz-tgt 0
      set tx 0
      set ty arena-cy
      set ph random 360
      set col-now c-pos
      set col-tgt c-pos
      set color c-pos
    ]
  ]
  let px min (list 6.6 (54 / (steps + 1)))
  foreach range (steps + 1) [ j ->
    let x (j - steps / 2) * px
    let txt compact-text base-num base-den (dir * j)
    create-chips 1 [
      setxy (clampx x) -11.6
      set shape "square"
      set size 1.4
      set color c-edge
      set cidx j
    ]
    make-tag x -13.6 txt c-mute
  ]
end

to animate-fission
  if base-num = 0 [ stop ]
  let j min (list steps (floor beat))
  if j != cur-step [
    set cur-step j
    fission-step j
  ]
  ask cells [
    set sz-now sz-now + (sz-tgt - sz-now) * 0.2
    setxy (clampx (xcor + (tx - xcor) * 0.18)) (clampy (ycor + (ty - ycor) * 0.18))
    set col-now mix col-now col-tgt 0.12
    let br 0.5 + 0.5 * sin (clock * 7 + ph)
    ifelse sz-now < 0.05 [ set size 0 ] [ set size sz-now * (1 + 0.05 * br) ]
    set color mix col-now c-white (0.14 * br)
  ]
  ask chips [
    let reached? cidx <= cur-step
    let current? cidx = cur-step
    let target-size ifelse-value current? [ 2.6 + 0.4 * sin (clock * 9) ] [ ifelse-value reached? [ 2 ] [ 1.4 ] ]
    set size size + (target-size - size) * 0.25
    let target-col ifelse-value current? [ c-gold ] [ ifelse-value reached? [ c-acc ] [ c-edge ] ]
    set color mix color target-col 0.2
  ]
  if autoplay? and beat >= steps + 3 [ rebuild ]
end

to fission-step [ j ]
  let k dir * j
  let old-shown shown-count
  let v power-number base-value k
  let mag abs v
  let cnt 1
  ifelse mag >= 1 [
    set cnt min (list cell-cap round mag)
    set unit-value mag / cnt
  ] [
    set unit-value mag
  ]
  set shown-count cnt
  if old-shown > 0 and cnt > old-shown [
    let src sort-on [ idx ] (cells with [ idx < old-shown ])
    ask cells with [ idx >= old-shown and idx < cnt ] [
      let p item (idx mod old-shown) src
      setxy [ xcor ] of p [ ycor ] of p
    ]
  ]
  fission-layout cnt mag
  ask cells [ set col-tgt sign-col v ]
  queue-fx 0 arena-cy (sign-col v) (ifelse-value glow? [ 14 ] [ 0 ]) 0.9
  set hud-title (word base-text "^" k "   =   " compact-text base-num base-den k)
  set hud-sub (ifelse-value (mag < 1) [ (word "step " j " / " steps "     one cell, area = " number-text mag) ] [ (word "step " j " / " steps "     cells " cnt "     1 cell = " number-text unit-value) ])
  set readout-main (word base-text "^" k " = " exact-text base-num base-den k)
  set readout-aux (word "decimal " decimal-text base-num base-den k)
  set readout-law (ifelse-value (v < 0) [ "sign: negative" ] [ "sign: positive" ])
end

to fission-layout [ cnt mag ]
  ifelse cnt = 1 [
    ask cells [
      ifelse idx = 0 [
        set tx 0
        set ty arena-cy
        set sz-tgt max (list 0.4 (7 * ifelse-value (mag < 1) [ sqrt mag ] [ 1 ]))
      ] [ set sz-tgt 0 ]
    ]
  ] [
    let cols max (list 1 ceiling sqrt (cnt * 2.6))
    let rows ceiling (cnt / cols)
    let pitch min (list 3.6 (52 / cols) (19 / rows))
    ask cells [
      ifelse idx < cnt [
        let rw floor (idx / cols)
        let cl idx mod cols
        let rowcount ifelse-value (rw = rows - 1) [ cnt - rw * cols ] [ cols ]
        set tx (cl - (rowcount - 1) / 2) * pitch
        set ty arena-cy + ((rows - 1) / 2 - rw) * pitch
        set sz-tgt pitch * 0.84
      ] [ set sz-tgt 0 ]
    ]
  ]
end

;; ------------------------------------------------------------------
;; MODE 2: LADDER
;; ------------------------------------------------------------------
to build-ladder
  ask patches with [ pxcor >= -24 and pxcor <= 25 and (pxcor mod 3) < 2 ] [ set bar-k floor (pxcor / 3) ]
  set bar-patches patches with [ bar-k != -99 ]
  set hcur n-values 17 [ 0 ]
  compute-ladder
  foreach range 17 [ i ->
    let k i - 8
    if k mod 2 = 0 [ make-tag (3 * k + 0.5) -13.6 (word k) c-mute ]
  ]
  create-markers 1 [
    setxy -23.5 ladder-base
    set shape "ring"
    set size 3
    set color c-gold
    set probe-m self
  ]
  make-tag 0 11.5 "" c-gold
  set probe-tag new-tag
  set hud-title (word "exponent ladder     a = " base-text)
  set hud-sub (ifelse-value (log-scale? and base-num != 0) [ "height = log10 |a^n|   (up: > 1, down: < 1)" ] [ "height = a^n" ])
end

to compute-ladder
  let ks (range -8 9)
  let ok map [ k -> power-defined? base-value k ] ks
  let vals (map [ [ k o ] -> ifelse-value o [ power-number base-value k ] [ 0 ] ] ks ok)
  let use-log? (log-scale? and base-num != 0)
  let mx ifelse-value use-log? [ 0.3 ] [ 0.000001 ]
  foreach vals [ v ->
    if v != 0 [
      set mx max (list mx (ifelse-value use-log? [ abs (log (abs v) 10) ] [ abs v ]))
    ]
  ]
  let unit 9 / mx
  set bar-tgt (map [ v -> ifelse-value (v = 0) [ 0 ] [ ifelse-value use-log? [ unit * log (abs v) 10 ] [ unit * v ] ] ] vals)
  set bar-col (map [ v -> sign-col v ] vals)
  let sel exponent + 8
  set bar-col replace-item sel bar-col (mix (item sel bar-col) c-white 0.4)
  if exponent != 0 [
    let mir (- exponent) + 8
    set bar-col replace-item mir bar-col (mix (item mir bar-col) c-acc 0.55)
  ]
end

to animate-ladder
  set hcur (map [ [ h t j ] -> ifelse-value (clock >= j * 2) [ h + (t - h) * 0.15 ] [ h ] ] hcur bar-tgt (range 17))
  let b max (list 0 (beat - 1))
  let u ifelse-value autoplay? [ (b / 17) mod 1 ] [ min (list 1 (b / 17)) ]
  let pk -8 + 16 * u
  set probe-k round pk
  let px 3 * pk + 0.5
  let py ladder-base + item (probe-k + 8) hcur
  ask probe-m [
    setxy (clampx px) (clampy py)
    set size 2.4 + 0.4 * sin (clock * 10)
  ]
  let txt (word "n = " probe-k "    " compact-text base-num base-den probe-k)
  put-tag probe-tag px 11.5 txt c-gold
  ask bar-patches [
    let j bar-k + 8
    let h item j hcur
    let up? h >= 0
    let dist ifelse-value up? [ pycor - ladder-base ] [ ladder-base - pycor ]
    let ah abs h
    let c bg-color pxcor pycor
    if (dist > 0 and dist <= ah + 0.4) or (dist = 0 and ah < 0.45) [
      let sh 0.12 * (1 + sin (clock * 6 - pxcor * 25 + pycor * 12))
      set c mix (item j bar-col) c-white (sh + 0.25 * (dist / 10))
    ]
    set pcolor c
  ]
  set readout-main (word base-text "^" probe-k " = " exact-text base-num base-den probe-k)
  set readout-aux (word "decimal " decimal-text base-num base-den probe-k)
  set readout-law ifelse-value (base-num = 0) [ "zero has no reciprocal" ] [ (word "a^" exponent " x a^" (- exponent) " = 1") ]
end

;; ------------------------------------------------------------------
;; MODE 3: RACE
;; ------------------------------------------------------------------
to-report race-x [ t ] report -24 + 50 * t / horizon end

to-report race-y [ v ]
  let q ifelse-value log-scale? [ log v 10 ] [ v ]
  report -11 + 21 * (q - race-lo) / (race-hi - race-lo)
end

to seg [ x1 y1 x2 y2 col w ]
  create-markers 1 [
    hide-turtle
    setxy (clampx x1) (clampy y1)
    set color col
    set pen-size w
    pen-down
    setxy (clampx x2) (clampy y2)
    pen-up
    die
  ]
end

to build-race
  if base-value <= 0 [
    set hud-title "growth race"
    set hud-sub "needs a > 0"
    set readout-main "a must be positive"
    stop
  ]
  let vs []
  foreach range (horizon * 4 + 1) [ i ->
    foreach range 3 [ s -> set vs lput (growth-value s (i / 4)) vs ]
  ]
  ifelse log-scale? [
    set race-lo min (map [ v -> log v 10 ] vs)
    set race-hi max (map [ v -> log v 10 ] vs)
  ] [
    set race-lo 0
    set race-hi max vs
  ]
  if race-hi - race-lo < 0.0001 [ set race-hi race-lo + 1 ]
  seg -24.5 -11.5 26.5 -11.5 c-edge 1
  seg -24.5 -11.5 -24.5 10.5 c-edge 1
  foreach range horizon [ i ->
    let t i + 1
    seg (race-x t) -11.5 (race-x t) 10.5 c-grid 1
    if t mod 2 = 0 [ make-tag (race-x t) -13.6 (word t) c-mute ]
  ]
  make-tag 6 14.4 "a^t" c-pos
  make-tag 13 14.4 "1 + r t" c-acc
  make-tag 22 14.4 "1 + c t^2" c-gold
  foreach range 3 [ s ->
    create-runners 1 [
      set series s
      set shape "circle"
      set size 1.8
      set color series-col s
      setxy (clampx race-x 0) (clampy race-y growth-value s 0)
      set pen-size 2.2
      pen-down
    ]
    make-tag 0 0 "" (series-col s)
    set race-tags lput new-tag race-tags
  ]
  set hud-title (word "growth race     a = " base-text)
  set hud-sub ""
end

to animate-race
  if base-value <= 0 [ stop ]
  let t min (list horizon beat)
  let ti floor t
  ask runners [
    let v growth-value series t
    setxy (clampx (race-x t)) (clampy (race-y v))
    set size 1.8 + 0.3 * sin (clock * 8 + series * 120)
  ]
  foreach range 3 [ s ->
    let v growth-value s t
    put-tag (item s race-tags) ((race-x t) + 1.6 + 0.5 * text-w (number-text v)) ((race-y v) + 1.2) (number-text v) (series-col s)
  ]
  if ti != last-ti [
    set last-ti ti
    queue-fx (race-x ti) (race-y (growth-value 0 ti)) c-pos (ifelse-value glow? [ 6 ] [ 0 ]) 0.5
  ]
  set readout-main (word "t = " precision t 1 "    a^t = " number-text (growth-value 0 t))
  set readout-aux (word "linear " number-text (growth-value 1 t) "    quad " number-text (growth-value 2 t))
  set readout-law (word "r = " lin-rate "     c = " quad-rate)
  if autoplay? and beat >= horizon + 3 [ rebuild ]
end

;; ------------------------------------------------------------------
;; MODE 4: RULES
;; ------------------------------------------------------------------
to make-token [ x0 y0 x1 y1 k c? d ]
  create-tokens 1 [
    set sx x0
    set sy y0
    set gx x1
    set gy y1
    set kind k
    set cancel? c?
    set dly d
    set popped? false
    setxy (clampx x0) (clampy y0)
    set shape ifelse-value (k > 0) [ "circle" ] [ "ring" ]
    set size 0
    set color ifelse-value (k > 0) [ c-pos ] [ c-neg ]
  ]
end

to build-rules
  let m rule-m
  let r rule-r
  ifelse rule-op = "Power of power" [
    let n-groups abs r
    let n-a abs m
    let kk (sgn m) * (sgn r)
    let tot n-groups * n-a
    set res-n tot
    let gw min (list 14 (54 / max (list 1 n-groups)))
    let sp min (list 2.2 ((gw - 1.5) / max (list 1 n-a)))
    let sp-r min (list 2.8 (52 / max (list 1 tot)))
    foreach range n-groups [ g ->
      foreach range n-a [ i ->
        let sxx (g - (n-groups - 1) / 2) * gw + (i - (n-a - 1) / 2) * sp
        let exx ((g * n-a + i) - (tot - 1) / 2) * sp-r
        make-token sxx 6 exx -6 kk false ((g * n-a + i) * 0.08)
      ]
    ]
    make-tag -3 9.6 (word "(a^" m ")^" r) c-mute
  ] [
    let r-eff ifelse-value (rule-op = "Quotient") [ (- r) ] [ r ]
    let n-a abs m
    let n-b abs r-eff
    let k-a sgn m
    let k-b sgn r-eff
    let cn ifelse-value (n-a > 0 and n-b > 0 and k-a != k-b) [ min (list n-a n-b) ] [ 0 ]
    let sp-a min (list 2.8 (22 / max (list 1 n-a)))
    let sp-b min (list 2.8 (22 / max (list 1 n-b)))
    let res-count (n-a - cn) + (n-b - cn)
    set res-n res-count
    let sp-r min (list 2.8 (52 / max (list 1 res-count)))
    let slot 0
    foreach range n-a [ i ->
      let cancel-it? i >= n-a - cn
      let sxx -14 + (i - (n-a - 1) / 2) * sp-a
      let exx -0.7
      let eyy 0
      if not cancel-it? [
        set exx (slot - (res-count - 1) / 2) * sp-r
        set eyy -6
        set slot slot + 1
      ]
      make-token sxx 6 exx eyy k-a cancel-it? (i * 0.1)
    ]
    foreach range n-b [ i ->
      let cancel-it? i < cn
      let sxx 14 + (i - (n-b - 1) / 2) * sp-b
      let exx 0.7
      let eyy 0
      if not cancel-it? [
        set exx (slot - (res-count - 1) / 2) * sp-r
        set eyy -6
        set slot slot + 1
      ]
      make-token sxx 6 exx eyy k-b cancel-it? (i * 0.1)
    ]
    make-tag -15 9.6 (ptxt m) c-mute
    make-tag 12 9.6 (ptxt r) c-mute
    make-tag -0.5 6 (ifelse-value (rule-op = "Product") [ "x" ] [ "/" ]) c-gold
  ]
  make-tag 0 -10.2 "" c-gold
  set res-tag new-tag
  set hud-title rule-law-text
  set hud-sub (word "a = " base-text "     m = " rule-m "     r = " rule-r)
  update-rule-readout
end

to update-rule-readout
  set readout-main rule-law-text
  ifelse not rule-left-ok? [
    set readout-aux "left side undefined"
    set readout-law "domain break"
  ] [
    ifelse not power-defined? base-value rule-exp [
      set readout-aux "right side undefined"
      set readout-law "domain break"
    ] [
      let lv rule-left-val
      let rv power-number base-value rule-exp
      let same? abs (lv - rv) <= 0.000000001 * max (list 1 (abs lv))
      set readout-aux (word "left " number-text lv "    right " number-text rv)
      set readout-law ifelse-value same? [ "identity holds" ] [ "values differ" ]
    ]
  ]
end

to animate-rules
  let cyc 12
  let rtime ifelse-value autoplay? [ beat mod cyc ] [ min (list beat cyc) ]
  set rule-t rtime
  if rtime < 0.5 [ ask tokens [ set popped? false ] ]
  ask tokens [
    let a clamp ((rtime - dly) / 1.2) 0 1
    let u ease-io (clamp ((rtime - 2.4 - dly) / 2.8) 0 1)
    let s 2.2 * ease-back a
    setxy (clampx (sx + (gx - sx) * u)) (clampy (sy + (gy - sy) * u + 1.4 * sin (u * 180)))
    if cancel? [
      let f clamp ((rtime - 5.4) / 0.8) 0 1
      set s s * (1 - f)
      if f > 0 and not popped? [
        set popped? true
        queue-fx xcor ycor c-gold (ifelse-value glow? [ 10 ] [ 4 ]) 0.6
      ]
    ]
    if (not cancel?) and rtime > 6.2 [ set s s * (1 + 0.1 * sin (clock * 9 + sx * 20)) ]
    set size max (list 0 s)
  ]
  ifelse rtime > 6.2 [
    let txt ifelse-value (power-defined? base-value rule-exp) [ (word "=  " ptxt rule-exp "  =  " compact-text base-num base-den rule-exp) ] [ "undefined" ]
    put-tag res-tag 0 -10.2 txt c-gold
  ] [
    put-tag res-tag 0 -10.2 "" c-gold
  ]
  if autoplay? and beat >= cyc [ rebuild ]
end
@#$#@#$#@
GRAPHICS-WINDOW
8
8
923
563
-1
-1
15.0
1
14
1
1
1
0
1
1
1
-30
30
-18
18
1
1
1
ticks
30.0

BUTTON
935
8
1033
44
1  Fission
show-mode "Fission"
NIL
1
T
OBSERVER
NIL
1
NIL
NIL
1

BUTTON
1037
8
1135
44
2  Ladder
show-mode "Ladder"
NIL
1
T
OBSERVER
NIL
2
NIL
NIL
1

BUTTON
1139
8
1237
44
3  Race
show-mode "Race"
NIL
1
T
OBSERVER
NIL
3
NIL
NIL
1

BUTTON
1241
8
1339
44
4  Rules
show-mode "Rules"
NIL
1
T
OBSERVER
NIL
4
NIL
NIL
1

BUTTON
935
50
1012
84
setup
setup
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
1016
50
1093
84
go
go
T
1
T
OBSERVER
NIL
G
NIL
NIL
1

BUTTON
1097
50
1174
84
step
go
NIL
1
T
OBSERVER
NIL
S
NIL
NIL
1

BUTTON
1178
50
1255
84
replay
replay
NIL
1
T
OBSERVER
NIL
R
NIL
NIL
1

BUTTON
1259
50
1339
84
clear
clear-screen
NIL
1
T
OBSERVER
NIL
C
NIL
NIL
1

TEXTBOX
935
92
1135
110
ALL SCREENS
13
0.0
1

TEXTBOX
1143
92
1339
110
PER SCREEN
13
0.0
1

SLIDER
935
112
1135
145
base-num
base-num
-8
8
2
1
1
NIL
HORIZONTAL

SLIDER
935
150
1135
183
base-den
base-den
1
8
1
1
1
NIL
HORIZONTAL

SLIDER
935
188
1135
221
speed
speed
1
10
5
1
1
NIL
HORIZONTAL

CHOOSER
935
226
1135
271
theme
theme
"Midnight" "Daylight"
0

SWITCH
935
276
1135
309
autoplay?
autoplay?
0
1
-1000

SWITCH
935
314
1135
347
glow?
glow?
0
1
-1000

BUTTON
935
352
1135
385
invert base
invert-base
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
935
390
1135
423
random base
random-base
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
935
428
1135
461
reset controllers
reset-controls
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

TEXTBOX
935
470
1135
560
Screens: 1 Fission, 2 Ladder, 3 Race, 4 Rules (keys 1-4). Controllers on the right are grouped by screen. The footer of the stage lists the ones the current screen uses. Press go to see slider changes.
11
0.0
1

TEXTBOX
1143
114
1339
132
Fission + Ladder
12
0.0
1

SLIDER
1143
134
1339
167
exponent
exponent
-8
8
3
1
1
NIL
HORIZONTAL

TEXTBOX
1143
173
1339
191
Ladder + Race
12
0.0
1

SWITCH
1143
193
1339
226
log-scale?
log-scale?
0
1
-1000

TEXTBOX
1143
232
1339
250
Race
12
0.0
1

SLIDER
1143
252
1339
285
lin-rate
lin-rate
0.5
10
2
0.5
1
NIL
HORIZONTAL

SLIDER
1143
290
1339
323
quad-rate
quad-rate
0.25
2.5
0.5
0.25
1
NIL
HORIZONTAL

SLIDER
1143
328
1339
361
horizon
horizon
4
16
10
1
1
NIL
HORIZONTAL

TEXTBOX
1143
367
1339
385
Rules
12
0.0
1

CHOOSER
1143
387
1339
432
rule-op
rule-op
"Product" "Quotient" "Power of power"
0

SLIDER
1143
437
1339
470
rule-m
rule-m
-4
4
3
1
1
NIL
HORIZONTAL

SLIDER
1143
475
1339
508
rule-r
rule-r
-4
4
2
1
1
NIL
HORIZONTAL

MONITOR
8
571
88
611
tick
ticks
0
1
13

MONITOR
94
571
424
611
value
readout-main
0
1
13

MONITOR
430
571
780
611
detail
readout-aux
0
1
13

MONITOR
786
571
923
611
check
readout-law
0
1
13

@#$#@#$#@
# Powers Lab 11

Four screens, one stage. Pick a screen with buttons 1-4 (or keys 1-4).

* **Fission**: a^n as cells that split (or shrink) step by step. Uses base, exponent.
* **Ladder**: a^n for n = -8..8 as bars with a travelling probe. Uses base, exponent, log scale.
* **Race**: a^t against linear and quadratic growth. Uses base, r, c, horizon, log scale.
* **Rules**: product, quotient and power-of-power laws with cancelling tokens. Uses base, rule, m, r.

**setup** resets the stage and keeps the screen. **replay** restarts the current animation. **clear** wipes the stage to the plain background (go stops until replay, setup or a screen button). **reset controllers** restores every slider and switch to its default.

NetLogo cannot hide widgets, so the stage footer always lists the controllers the current screen uses.
@#$#@#$#@
default
true
0
Polygon -7500403 true true 150 5 40 250 150 205 260 250

circle
false
0
Circle -7500403 true true 0 0 300

ring
false
0
Circle -7500403 false true 0 0 300
Circle -7500403 false true 12 12 276

square
false
0
Rectangle -7500403 true true 30 30 270 270

cell
false
0
Polygon -7500403 true true 150 8 270 78 270 222 150 292 30 222 30 78
Polygon -1 false true 150 30 250 88 250 212 150 270 50 212 50 88
Circle -1 false false 116 116 68
@#$#@#$#@
NetLogo 6.4.0
@#$#@#$#@
@#$#@#$#@

@#$#@#$#@

@#$#@#$#@

@#$#@#$#@
default
0.0
-0.2 0 0.0 1.0
0.0 1 1.0 0.0
0.2 0 0.0 1.0
link direction
true
0
Line -7500403 true 150 150 90 180
Line -7500403 true 150 150 210 180
@#$#@#$#@
0
@#$#@#$#@
