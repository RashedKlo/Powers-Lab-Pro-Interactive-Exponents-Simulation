;; =====================================================================
;;  مختبر الأسس  |  POWERS LAB PRO  v2          (NetLogo 6.4)
;;  Grade 8 Algebra - integer powers of a rational number  a^n
;;
;;  THE BIG IDEA:  a^n  =  multiply the base a by ITSELF n times
;;     * positive n  -> every agent SPLITS into |a| new agents
;;     * negative n  -> the crowd SHRINKS to the reciprocal (agents fade)
;;     * negative base -> the sign flips every generation (blue / red)
;;
;;  HOW THE CODE IS ORGANISED
;;     1. globals, breeds, colours        4. setup
;;     2. small helper reporters          5. one generation (plan -> animate)
;;     3. text reporters (monitors)       6. effects, race mode, plots
;;
;;  ANIMATION TRICK: every dot stores a START state (x0 y0 s0 c0) and an
;;  END state (x1 y1 s1 c1).  Each frame we blend between them with an
;;  "easing" curve, so everything moves smoothly instead of jumping.
;; =====================================================================

globals [
  gen            ;; current generation (0, 1, 2, ...)
  k              ;; how many REAL agents one drawn dot stands for
  max-visible    ;; most dots we ever draw (keeps school PCs fast)
  pos?           ;; true = current result is positive
  ok?            ;; false when the chosen numbers are not allowed
  race-max       ;; biggest number in the race (for the scale)
  arena-r        ;; radius of the round arena that holds the crowd
  frames         ;; animation frames per generation
  dot-size       ;; size of one dot (smaller when the crowd is bigger)
  focus          ;; ring that circles "what is left" in decay
  f0 f1          ;; focus-ring size: start and end of the tween
  arena-t        ;; the big disc behind the crowd
  arena-c0       ;; arena colour: start and end of the tween
  arena-c1
  legend-dot     ;; small legend dot (shows what one dot stands for)
  cap-a cap-b    ;; the two caption lines under the world
  use-sup?       ;; true = show exponents as superscripts  (2³)
]

;; breeds are drawn in this order: first = at the bottom
breed [ backdrops backdrop ]
breed [ legends legend ]
breed [ ghosts ghost ]        ;; short fading trail dots
breed [ dots dot ]            ;; THE CROWD
breed [ rings ring ]          ;; expanding "pulse" rings
breed [ sparks spark ]        ;; little particles
breed [ runners runner ]      ;; growth-race runners

dots-own [
  alive?       ;; coloured (still counted) or faded (removed)
  rnk          ;; 0 = nearest the centre; the centre survives longest
  fam          ;; rules lab: who-number of its stage-1 ancestor
  x0 y0 x1 y1  ;; position: start and end
  s0 s1        ;; size: start and end
  c0 c1        ;; colour (RGBA): start and end
  pop?         ;; newborn: slides out of its parent with a springy pop
  pulse?       ;; parent: size pulse while its children are born
  fading?      ;; being removed this generation
  trail?       ;; leaves a short trail this generation
  still?       ;; nothing to animate for this dot
  dly          ;; random start delay (0 - 0.4) so it feels organic
  pushx pushy  ;; used while spreading the crowd out
]
ghosts-own  [ life life0 ]
sparks-own  [ life life0 vel cc ]
rings-own   [ life life0 s-a s-b cc perm? ]
runners-own [ lane rcol x0 x1 ]

;; ---------------------------------------------------------------------
;;  1. NAMES, COLOURS, EASING
;; ---------------------------------------------------------------------
to-report m-fission report "انشطار وتلاشي" end
to-report m-race    report "سباق النمو"   end
to-report m-rules   report "مختبر القواعد" end

to-report plot-g report "نمو القيمة" end
to-report pen-e  report "أسّي aⁿ" end
to-report pen-l  report "خطي a×n" end
to-report pen-q  report "تربيعي n²" end
to-report plot-b report "قارن: الصحيح والأخطاء" end
to-report pen-b0 report "✓ aⁿ" end
to-report pen-b1 report "✗ a×n" end
to-report pen-b2 report "✗ nᵃ" end

to-report c-pos   report [  40 130 255 ] end   ;; blue  = positive
to-report c-neg   report [ 240  70  60 ] end   ;; red   = negative
to-report c-gold  report [ 255 215  70 ] end   ;; newborn flash
to-report c-grey  report [ 150 155 168 ] end   ;; removed
to-report c-bg    report [  11  16  32 ] end
to-report c-arena report [  19  28  54 ] end
to-report c-rim   report [  70 110 200 ] end
to-report c-lane  report [  20  28  52 ] end

to-report rgba [ c a ] report (list (item 0 c) (item 1 c) (item 2 c) a) end
to-report mix [ c1a c2a t ]
  report (map [ [u v] -> u + (v - u) * t ] c1a c2a)
end
to-report sign-col [ p ] report ifelse-value p [ c-pos ] [ c-neg ] end
to-report alive-col report rgba (sign-col pos?) 235 end
to-report dead-col  report rgba c-grey 55 end

to-report ease-out [ t ] report 1 - (1 - t) ^ 3 end
to-report ease-in-out [ t ]
  report ifelse-value (t < 0.5) [ 4 * t * t * t ] [ 1 - ((2 - 2 * t) ^ 3) / 2 ]
end
to-report ease-back [ t ]            ;; overshoots a little = the "pop"
  report 1 + 2.70158 * ((t - 1) ^ 3) + 1.70158 * ((t - 1) ^ 2)
end

;; ---------------------------------------------------------------------
;;  2. MATH HELPERS
;; ---------------------------------------------------------------------
to-report a-val report num / den end

to-report eff-exp                      ;; the exponent we are really using
  report ifelse-value (mode = m-rules) [ m-exp + n-exp ] [ exponent ]
end

;; |a|^n is built as  (p/q)^g :  for n<0 we use the reciprocal (den/|num|)
to-report p-val report ifelse-value (eff-exp >= 0) [ abs num ] [ den ] end
to-report q-val report ifelse-value (eff-exp >= 0) [ den ] [ abs num ] end
to-report ratio report p-val / q-val end
to-report shrinking? report p-val < q-val end

;; how many real agents exist at generation g
to-report pool-at [ g ]
  report ifelse-value shrinking? [ q-val ^ (abs eff-exp) ] [ p-val ^ g ]
end
;; ... and how many of them are still coloured (not removed)
to-report colored-at [ g ]
  report ifelse-value shrinking?
    [ (p-val ^ g) * (q-val ^ ((abs eff-exp) - g)) ]
    [ p-val ^ g ]
end

;; SCALING: we never draw more than max-visible dots.  k = pool / drawn
to-report drawn-count [ g ] report max (list 1 (min (list (pool-at g) max-visible))) end
to-report scale-k [ g ] report (pool-at g) / (drawn-count g) end
to-report colored-dots [ g ]
  let tt drawn-count g
  let tc round ((colored-at g) / (scale-k g))
  if (colored-at g) > 0 and tc = 0 [ set tc 1 ]
  report min (list tc tt)
end

;; size of one dot: big when few, small when many
to-report size-for [ n ]
  report max (list 0.85 (min (list 5.5 (1.45 * arena-r / sqrt n))))
end

to-report finished?
  report ifelse-value (mode = m-race) [ gen >= race-n ] [ gen >= abs eff-exp ]
end
to-report race-n report max (list 1 (abs exponent)) end
to-report rules? report mode = m-rules end

to-report lane-val [ l g ]
  let a abs a-val
  if l = "exp"  [ report a ^ g ]
  if l = "lin"  [ report a * g ]
  report g * g
end

to-report x-pos [ v ]
  let frac ifelse-value log-scale?
    [ (ln (1 + v)) / (ln (1 + race-max)) ]
    [ v / race-max ]
  report -23.5 + frac * 43
end

;; ---------------------------------------------------------------------
;;  3. TEXT FOR THE MONITORS  (pure maths stays left-to-right)
;; ---------------------------------------------------------------------
to-report sup [ n ]                    ;; 12 -> "¹²"   -3 -> "⁻³"
  let s (word n)
  let sups [ "⁰" "¹" "²" "³" "⁴" "⁵" "⁶" "⁷" "⁸" "⁹" "⁻" ]
  report reduce [ [a b] -> (word a b) ]
    (n-values (length s) [ i -> item (position (item i s) "0123456789-") sups ])
end
to-report exp-text [ n ] report ifelse-value use-sup? [ sup n ] [ (word "^" n) ] end

to-report num-text [ x ] report ifelse-value (x < 0) [ (word "−" abs x) ] [ (word x) ] end
to-report base-text
  report ifelse-value (den = 1)
    [ (word "(" num-text num ")") ]
    [ (word "(" num-text num "/" den ")") ]
end
to-report abs-base
  report ifelse-value (den = 1) [ (word "(" abs num ")") ] [ (word "(" abs num "/" den ")") ]
end

to-report dec-text [ r ]               ;; a decimal that never turns into 1.0E-4
  let a abs r
  let sg ifelse-value (r < 0) [ "−" ] [ "" ]
  if a = 0 [ report "0" ]
  if a >= 0.001 [ report (word sg precision a 4) ]
  let z floor (0 - (log a 10))
  let zeros reduce [ [x y] -> (word x y) ] (n-values z [ "0" ])
  report (word sg "0." zeros round (a * 10 ^ (z + 2)))
end
to-report fmt [ v ]
  report ifelse-value (v = int v) [ (word int v) ] [ dec-text v ]
end
to-report fmt-k report ifelse-value (k < 10) [ precision k 1 ] [ round k ] end

to-report value-text [ g ]
  let s ifelse-value (num < 0 and (g mod 2 = 1)) [ "−" ] [ "" ]
  let pg p-val ^ g
  let qg q-val ^ g
  if pg = 0 [ report "0" ]
  ifelse qg = 1
    [ report (word s pg) ]
    [ let r pg / qg
      report (word s pg "/" qg (ifelse-value (precision r 4 = r) [ " = " ] [ " ≈ " ]) s dec-text r) ]
end

to-report shown-n report ifelse-value (eff-exp < 0) [ 0 - gen ] [ gen ] end

;; the BIG expression (top of the screen)
to-report expr-big
  if mode = m-race [
    report (word "n=" gen ":   " abs-base (exp-text gen) "=" fmt (lane-val "exp" gen)
      "  |  " abs-base "×" gen "=" fmt (lane-val "lin" gen)
      "  |  " gen (exp-text 2) "=" fmt (lane-val "quad" gen))
  ]
  if rules? and gen > m-exp [
    report (word base-text (exp-text m-exp) " × " base-text (exp-text (gen - m-exp))
      " = " base-text (exp-text gen) " = " value-text gen)
  ]
  report (word base-text (exp-text shown-n) " = " value-text gen)
end

;; the line under it: what a^n REALLY means (the base, repeated)
to-report expr-line
  if mode = m-race [ report "" ]
  if gen = 0 [ report "= 1" ]
  let one base-text
  let prod ifelse-value (gen <= 4)
    [ reduce [ [a b] -> (word a " × " b) ] (n-values gen [ one ]) ]
    [ (word one " × " one " × … × " one) ]
  report ifelse-value (eff-exp < 0) [ (word "= 1 ÷ [ " prod " ]") ] [ (word "= " prod) ]
end

;; the three common mistakes (final exponent)
to-report safe-pow [ bs ex ]               ;; bs^ex, or 0 when it is undefined
  report ifelse-value (defined-pow? bs ex) [ bs ^ ex ] [ 0 ]
end
to-report defined-pow? [ bs ex ]
  let ok true
  carefully [ let r bs ^ ex ] [ set ok false ]
  report ok
end
to-report right-text
  report ifelse-value (defined-pow? a-val eff-exp) [ fmt (a-val ^ eff-exp) ] [ "غير معرّف" ]
end
to-report wrong-times
  report fmt (a-val * eff-exp)
end
to-report wrong-pow
  report ifelse-value (defined-pow? eff-exp a-val) [ fmt (eff-exp ^ a-val) ] [ "غير معرّف" ]
end
to-report colored-text
  report fmt (colored-at gen)
end

;; ---------------------------------------------------------------------
;;  4. SETUP
;; ---------------------------------------------------------------------
to setup
  clear-all
  set max-visible 1500
  set arena-r 19.5
  set frames 16
  set use-sup? true
  set gen 0
  set k 1
  set pos? true
  set focus 0
  set arena-t 0
  set legend-dot 0
  set cap-a ""
  set cap-b ""
  set ok? true
  reset-ticks
  if num = 0 and eff-exp <= 0 [
    set ok? false
    set cap-a "الصفر لا يُرفع إلى أسّ صفر أو أسّ سالب (غير معرّف)"
    set cap-b "غيّر قيمة البسط أو الأسّ ثم اضغط تهيئة"
    ask patches [ set pcolor c-bg ]
    stop
  ]
  ifelse mode = m-race [ setup-race ] [ setup-dots ]
end

to setup-dots
  let n0 drawn-count 0
  set k scale-k 0
  set dot-size size-for n0
  make-arena
  ifelse shrinking?
    [ foreach range n0 [ i -> make-dot (phyllo-x i n0) (phyllo-y i n0) i n0 ] ]
    [ make-dot 0 0 0 1 ]
  if shrinking? [ make-focus ]
  say-start
  update-legend
  update-plots-gen
  update-bars
  if rules? and m-exp = 0 [ mark-ancestors ]
  play-frames
  if finished? [ say-finish celebrate ]
end

to make-arena
  ask patches [ set pcolor c-bg ]
  create-backdrops 1 [
    set arena-t self
    set shape "circle"
    set size 2 * arena-r + 2.4
    setxy 0 0
    set color c-arena
  ]
  set arena-c0 c-arena
  set arena-c1 c-arena
  foreach [ 1.4 3.0 5.0 ] [ d ->                    ;; soft glow rings
    create-backdrops 1 [
      set shape "ring"
      set size 2 * arena-r + 2.4 + d
      setxy 0 0
      set color (list 70 110 200 (90 - d * 14))
    ]
  ]
end

;; sunflower layout: spreads n dots evenly inside the arena
to-report phyllo-x [ i n ] report arena-r * 0.96 * sqrt ((i + 0.5) / n) * sin (i * 137.508) end
to-report phyllo-y [ i n ] report arena-r * 0.96 * sqrt ((i + 0.5) / n) * cos (i * 137.508) end

to make-dot [ x y r n ]
  create-dots 1 [
    set shape "orb"
    set rnk r
    set fam -1
    set alive? true
    set fading? false
    set trail? false
    set x1 x  set y1 y  set s1 dot-size  set c1 alive-col
    set x0 x  set y0 y  set s0 0         set c0 rgba c-gold 255
    set pop? true
    set pulse? false
    set still? false
    set dly 0.4 * r / (max (list 1 n))   ;; centre pops first, then outward
    setxy x y
    set size 0
    set color c0
  ]
end

to make-focus
  create-rings 1 [
    set focus self
    set perm? true
    set shape "ring"
    setxy 0 0
    set f0 0
    set f1 2 * arena-r + 1
    set size f1
    set color rgba (sign-col pos?) 230
  ]
end

;; ---------------------------------------------------------------------
;;  5. RUNNING:  go / step  ->  one generation
;; ---------------------------------------------------------------------
to go
  if not ok? [ stop ]
  if finished? [ stop ]
  advance
end

to step
  if ok? and not finished? [ advance ]
end

to advance
  ifelse mode = m-race [ race-step ] [ dots-step ]
end

to dots-step
  let was-pos? pos?
  set gen gen + 1
  set pos? not (num < 0 and (gen mod 2 = 1))
  prepare-generation
  say-gen
  update-legend
  play-frames
  update-plots-gen
  update-bars
  tick
  if rules? and gen = m-exp and gen < eff-exp [ stage-break ]
  if finished? [ say-finish celebrate ]
end

;; ---- PLAN: decide where every dot will be at the end of the generation ----
to prepare-generation
  let tt drawn-count gen
  let tc colored-dots gen
  let old-n count dots
  set k scale-k gen
  commit-dots
  set dot-size size-for tt
  if tt > old-n [
    spawn-children (tt - old-n)
    place-children tt
  ]
  if shrinking? [                              ;; decay: outer dots fade first
    ask dots [
      let was alive?
      set alive? (rnk < tc)
      if was and not alive? [ set fading? true  set shape "circle" ]
    ]
  ]
  ask dots [
    set s1 dot-size
    ifelse alive?
      [ set c1 alive-col ]
      [ set c1 dead-col  set s1 dot-size * 0.55 ]
    if fading? [ set dly random-float 0.35 ]
    set pulse? (alive? and not pop?)
    set still? (x0 = x1 and y0 = y1 and s0 = s1 and c0 = c1 and not pulse? and not pop?)
  ]
  set arena-c0 arena-c1
  set arena-c1 mix c-arena (sign-col pos?) 0.10
  if is-turtle? focus [
    ask focus [ set f0 size ]
    set f1 min (list (2 * arena-r + 1) (max (list (dot-size * 1.7) (2 * arena-r * 0.97 * sqrt (tc / tt) + dot-size))))
  ]
  start-effects old-n tt
end

;; every parent hatches its children (the "fission")
to spawn-children [ how-many ]
  let np count dots
  let base floor (how-many / np)
  let extra how-many mod np
  let lucky n-of extra dots
  ask dots [
    let nc base + ifelse-value (member? self lucky) [ 1 ] [ 0 ]
    if nc > 0 [
      hatch-dots nc [
        set shape "orb"
        set pop? true
        set pulse? false
        set alive? true
        set fading? false
        set trail? false
        set s0 0
        set c0 rgba c-gold 255
        set dly random-float 0.3
      ]
    ]
  ]
end

;; where do the children end up?
to place-children [ tt ]
  ;; start every child at its parent, then let all dots push each other
  ;; apart a few times (fewer rounds when the crowd is big = faster)
  ask dots [ setxy (x1 + random-float 0.6 - 0.3) (y1 + random-float 0.6 - 0.3) ]
  relax-crowd (ifelse-value (tt <= 40) [ 10 ] [ ifelse-value (tt <= 120) [ 6 ] [ ifelse-value (tt <= 500) [ 5 ] [ 4 ] ] ])
  ask dots [
    set x1 xcor
    set y1 ycor
    setxy x0 y0
  ]
end

to relax-crowd [ iters ]
  let d 1.25 * sqrt (pi * arena-r * arena-r / count dots)
  repeat iters [
    ask dots [
      let me self
      let sx 0
      let sy 0
      ask other dots in-radius d [
        let vx [xcor] of me - xcor
        let vy [ycor] of me - ycor
        let dist max (list 0.05 (sqrt (vx * vx + vy * vy)))
        let push (d - dist) / dist * 0.5
        set sx sx + vx * push
        set sy sy + vy * push
      ]
      set pushx sx
      set pushy sy
    ]
    ask dots [
      let nx xcor + pushx * 0.6
      let ny ycor + pushy * 0.6
      let r sqrt (nx * nx + ny * ny)
      let rmax arena-r - dot-size / 2
      if r > rmax [ set nx nx * rmax / r  set ny ny * rmax / r ]
      setxy nx ny
    ]
  ]
end

;; ---- ANIMATE ----
to play-frames
  foreach (range 1 (frames + 1)) [ i ->
    let t i / frames
    tween-dots t
    tween-extras t
    if show-effects? and (i mod 2 = 0) and (i <= frames * 0.7) [ drop-trails ]
    step-fx
    display
    wait (gen-delay / frames)
  ]
  commit-dots
  if is-turtle? focus [ ask focus [ set size f1  set color rgba (sign-col pos?) 230 ] ]
end

to tween-dots [ t ]
  ask dots with [ not still? ] [
    let u max (list 0 (min (list 1 ((t - dly) / (1 - dly)))))
    let ez ease-in-out u
    ifelse pop? [
      let eo ease-out u
      setxy (x0 + (x1 - x0) * eo) (y0 + (y1 - y0) * eo)
      set size max (list 0 (s1 * ease-back u))
      set color mix c0 c1 ez
    ] [
      setxy (x0 + (x1 - x0) * ez) (y0 + (y1 - y0) * ez)
      set size (s0 + (s1 - s0) * ez) * (ifelse-value pulse? [ 1 + 0.5 * sin (180 * u) ] [ 1 ])
      set color mix c0 c1 ez
    ]
  ]
end

to tween-extras [ t ]
  if is-turtle? arena-t [
    let ez ease-in-out t
    ask arena-t [
      set color mix (mix arena-c0 arena-c1 ez) (sign-col pos?) (0.22 * sin (180 * t))
    ]
  ]
  if is-turtle? focus [ ask focus [ set size f0 + (f1 - f0) * ease-out t ] ]
end

;; make the "end state" the new "start state"
to commit-dots
  ask dots [
    setxy x1 y1
    set size s1
    set color c1
    set x0 x1  set y0 y1  set s0 s1  set c0 c1
    set pop? false  set pulse? false  set trail? false  set fading? false
    set still? true  set dly 0
  ]
end

to idle-frames [ n ]
  repeat n [
    step-fx
    display
    wait (gen-delay / frames)
  ]
end

;; ---------------------------------------------------------------------
;;  6a. EFFECTS  (rings, sparks, trails)  -- all optional via show-effects?
;; ---------------------------------------------------------------------
to start-effects [ old-n tt ]
  if not show-effects? [ stop ]
  ring-pulse 0 0 2 (2 * arena-r + 4) (sign-col pos?) frames       ;; "new generation" ring
  let spots []
  ifelse tt > old-n [
    ;; fission: pops at some parents, trails behind some children
    let ps dots with [ not pop? ]
    set spots [ (list x1 y1) ] of (n-of (min (list 40 count ps)) ps)
    foreach spots [ s -> burst (item 0 s) (item 1 s) 5 c-gold 0.9 ]
    let cs dots with [ pop? ]
    ask n-of (min (list 110 count cs)) cs [ set trail? true ]
  ] [
    ifelse any? dots with [ fading? ] [
      ;; decay: grey dust drifts away from fading dots
      let fs dots with [ fading? ]
      set spots [ (list x1 y1) ] of (n-of (min (list 50 count fs)) fs)
      foreach spots [ s -> burst (item 0 s) (item 1 s) 2 c-grey 0.35 ]
    ] [
      ;; scaled crowd: the real splitting happens INSIDE each dot
      set spots [ (list x1 y1) ] of (n-of (min (list 25 count dots)) dots)
      foreach spots [ s -> burst (item 0 s) (item 1 s) 3 c-gold 0.6 ]
    ]
  ]
end

to burst [ x y n col spd ]
  create-sparks n [
    setxy x y
    set shape "circle"
    set size 0.3 + random-float 0.35
    set heading random-float 360
    set vel spd * (0.5 + random-float 0.9)
    set life 10 + random 5
    set life0 life
    set cc col
    set color rgba col 255
  ]
end

to ring-pulse [ x y a b col n ]
  create-rings 1 [
    setxy x y
    set perm? false
    set shape "ring"
    set s-a a
    set s-b b
    set size a
    set life n
    set life0 n
    set cc col
    set color rgba col 210
  ]
end

to drop-trails
  ask dots with [ trail? ] [
    hatch-ghosts 1 [
      set shape "circle"
      set size size * 0.7
      set life 5
      set life0 5
      set color rgba c-gold 140
    ]
  ]
end

to step-fx
  ask sparks [
    set life life - 1
    let nx xcor + vel * sin heading
    let ny ycor + vel * cos heading
    ifelse (life <= 0) or (abs nx > max-pxcor - 0.5) or (abs ny > max-pycor - 0.5)
      [ die ]
      [ setxy nx ny
        set vel vel * 0.86
        set color rgba cc (255 * life / life0) ]
  ]
  ask rings with [ not perm? ] [
    set life life - 1
    ifelse life <= 0
      [ die ]
      [ let u 1 - life / life0
        set size s-a + (s-b - s-a) * ease-out u
        set color rgba cc (210 * (1 - u)) ]
  ]
  ask ghosts [
    set life life - 1
    ifelse life <= 0
      [ die ]
      [ set color rgba c-gold (140 * life / life0) ]
  ]
end

;; ---------------------------------------------------------------------
;;  6b. STORY MOMENTS: captions, stage break, finale
;; ---------------------------------------------------------------------
to say [ a b ] set cap-a a  set cap-b b end

to say-start
  ifelse rules? [
    say "المرحلة 1: نبني القوة الأولى جيلاً بعد جيل"
        (word "ثم المرحلة 2: نكمل " n-exp " أجيال أخرى ونرى ماذا ينتج من ضرب القوتين")
  ] [
    ifelse not shrinking? [
      say "نبدأ بنقطة واحدة تمثّل عميلاً واحداً"
          (word "في كل جيل ينقسم كل عميل إلى " p-val " عملاء — اضغط تشغيل")
    ] [
      ifelse eff-exp < 0 [
        say "الأس السالب يعني المقلوب: نقلب القاعدة ثم نرفعها للأس"
            (word "نبدأ بحشد من " pool-at 0 " عميل، وفي كل جيل يبقى " p-val " من كل " q-val " فقط")
      ] [
        say "القاعدة كسر أقل من 1 ولذلك يتقلّص الحشد في كل جيل"
            (word "نبدأ بحشد من " pool-at 0 " عميل، وفي كل جيل يبقى " p-val " من كل " q-val " فقط")
      ]
    ]
  ]
end

to say-gen
  let pre ifelse-value (rules? and gen > m-exp) [ "المرحلة 2 — " ] [ "" ]
  ifelse not shrinking? [
    let b (word "عدد العملاء الآن = " pool-at gen)
    if num < 0 [
      set b ifelse-value pos?
        [ "النتيجة موجبة (أزرق): عدد زوجي من العوامل السالبة" ]
        [ "النتيجة سالبة (أحمر): عدد فردي من العوامل السالبة" ]
    ]
    if q-val > 1 [ set b (word "كل نقطة تمثّل جزءاً واحداً من " (q-val ^ gen) " من الوحدة") ]
    if k > 1.05 [ set b (word "النقاط كثيرة! كل نقطة صارت تمثّل " fmt-k " عميلاً حقيقياً") ]
    say (word pre "الجيل " gen ": كل نقطة انقسمت إلى " p-val) b
  ] [
    let b (word "الملوّن الآن " fmt (colored-at gen) " من أصل " fmt (pool-at gen) " والباقي رمادي باهت")
    if num < 0 [ set b ifelse-value pos? [ (word b " — النتيجة موجبة") ] [ (word b " — النتيجة سالبة") ] ]
    say (word pre "الجيل " gen ": بقي " p-val " من كل " q-val) b
  ]
end

to say-finish
  let a ""
  let b ""
  ifelse eff-exp = 0 [
    set a "القوة صفر تعني أننا لم نضرب شيئاً: النتيجة 1 دائماً"
    set b "أي عدد غير الصفر مرفوعاً للأس صفر يساوي 1"
  ] [
    ifelse rules? [
      set a "عند ضرب قوتين لهما القاعدة نفسها نجمع الأسّين"
      set b (word m-exp " + " n-exp " = " eff-exp "  ← عدد مرّات تكرار القاعدة")
    ] [
      ifelse eff-exp > 0 [
        set a (word "القوة تعني ضرب القاعدة في نفسها " eff-exp " مرات")
        set b (word "الصحيح: " right-text "  ✓     الخطأ الشائع (القاعدة × الأس): " wrong-times "  ✗")
      ] [
        set a "الأس السالب جعل الحشد يتقلّص إلى المقلوب"
        set b (word "بقي " fmt (colored-at gen) " من أصل " fmt (pool-at gen) " فالقيمة = " right-text)
      ]
    ]
    if num < 0 and not rules? [
      set b ifelse-value (eff-exp mod 2 = 0)
        [ "الأس زوجي إذن النتيجة موجبة (أزرق)" ]
        [ "الأس فردي إذن النتيجة سالبة (أحمر)" ]
    ]
  ]
  say a b
end

;; rules lab: stage 1 is finished -> freeze, flash, mark the "team"
to stage-break
  mark-ancestors
  ifelse any? dots with [ fam >= 0 ]
    [ say "انتهت المرحلة 1: هذه هي القوة الأولى (النقاط ذات الإطار الذهبي)"
          "الآن كل نقطة منها ستنجب مجموعتها الخاصة في المرحلة 2" ]
    [ say "انتهت المرحلة 1: وصلنا إلى القوة الأولى"
          "الآن نكمل المرحلة 2 ونرى ماذا ينتج من ضرب القوتين" ]
  if show-effects? [ ring-pulse 0 0 2 (2 * arena-r + 6) c-gold frames ]
  idle-frames (frames * 2)
end

;; mark the stage-1 crowd with a gold outline (only when it is small enough to see)
to mark-ancestors
  if not shrinking? and count dots <= 12 [
    ask dots [ set fam who  set shape "orb ring" ]
  ]
end

to celebrate
  if show-effects? [
    ring-pulse 0 0 4 (2 * arena-r + 8) c-gold (frames + 4)
    let spots [ (list xcor ycor) ] of (n-of (min (list 30 count dots)) dots)
    foreach spots [ s -> burst (item 0 s) (item 1 s) 3 c-gold 1.1 ]
  ]
  if rules? and not shrinking? [ regroup-families ]
  idle-frames (frames + 4)
end

;; rules lab finale: each gold-ringed dot (a^m of them) and its descendants
;; (a^n each) move into their own group  ->  a^m groups x a^n dots = a^(m+n)
to regroup-families
  let ancestors sort-on [ who ] dots with [ fam = who ]
  let nf length ancestors
  if nf < 2 or nf > 12 [ stop ]
  let members (count dots) / nf
  let ring-r arena-r * 0.6
  let rc min (list (ring-r * sin (180 / nf) * 0.92) (arena-r * 0.97 - ring-r))
  let sz min (list 5.5 (1.45 * rc / sqrt members))
  say "عند ضرب قوتين لهما القاعدة نفسها نجمع الأسّين"
      (word nf " مجموعات × " members " نقطة = " (nf * members) "   ←   الأسّ " m-exp " + " n-exp " = " eff-exp)
  commit-dots
  foreach range nf [ j ->
    let aw [who] of (item j ancestors)
    let cx ring-r * sin (360 * j / nf)
    let cy ring-r * cos (360 * j / nf)
    let team sort-on [ who ] dots with [ fam = aw ]
    foreach range length team [ i ->
      ask item i team [
        set x1 cx + rc * 0.95 * sqrt ((i + 0.5) / members) * sin (i * 137.508)
        set y1 cy + rc * 0.95 * sqrt ((i + 0.5) / members) * cos (i * 137.508)
        set s1 sz
        set still? false
      ]
    ]
  ]
  play-frames
  foreach range nf [ j ->
    let cx ring-r * sin (360 * j / nf)
    let cy ring-r * cos (360 * j / nf)
    create-rings 1 [
      set perm? true
      set shape "ring"
      setxy cx cy
      set size 2 * rc + sz
      set color rgba c-gold 190
    ]
    ask patch (round cx) (round (cy + rc + sz / 2 + 1)) [ set plabel members  set plabel-color c-gold ]
  ]
end

to update-legend
  if not is-turtle? legend-dot [
    create-legends 1 [
      set legend-dot self
      set shape "orb"
      setxy -25 -18
      set label-color white
    ]
    ask patch -22 -15 [ set plabel "كل نقطة تمثّل" set plabel-color [ 190 200 225 ] ]
  ]
  ask legend-dot [
    set size min (list 3 dot-size)
    set color rgba (ifelse-value (k > 1.05) [ c-gold ] [ [ 200 205 220 ] ]) 255
    set label (word "= " fmt-k)
  ]
end

;; ---------------------------------------------------------------------
;;  6c. GROWTH RACE
;; ---------------------------------------------------------------------
to setup-race
  set race-max 1
  foreach range (race-n + 1) [ g ->
    set race-max max (list race-max (lane-val "exp" g) (lane-val "lin" g) (lane-val "quad" g))
  ]
  ask patches [ set pcolor c-bg ]
  foreach [ 11 0 -11 ] [ y -> ask patches with [ abs (pycor - y) <= 4 ] [ set pcolor c-lane ] ]
  ask patches with [ pxcor = 22 or pxcor = 23 ] [
    set pcolor ifelse-value ((pxcor + pycor) mod 2 = 0) [ [ 230 230 240 ] ] [ [ 60 66 90 ] ]
  ]
  ask patch -14 14 [ set plabel "أسّي: ضرب متكرر"  set plabel-color c-pos ]
  ask patch -14  3 [ set plabel "خطي: جمع متكرر"  set plabel-color [ 60 200 120 ] ]
  ask patch -14 -8 [ set plabel "تربيعي: الخطوة × نفسها"  set plabel-color [ 255 160 40 ] ]
  ifelse log-scale?
    [ foreach [ 1 10 100 1000 10000 100000 ] [ v ->
        if v <= race-max [ ask patch (round x-pos v) -17 [ set plabel v  set plabel-color [ 170 180 205 ] ] ] ] ]
    [ ask patch (round x-pos race-max) -17 [ set plabel fmt race-max  set plabel-color [ 170 180 205 ] ] ]
  ask patch 0 -20 [
    set plabel ifelse-value log-scale? [ "المقياس لوغاريتمي: كل علامة تساوي 10 أضعاف التي قبلها" ] [ "المقياس خطي" ]
    set plabel-color [ 170 180 205 ]
  ]
  make-runner "exp"  11 c-pos
  make-runner "lin"   0 [ 60 200 120 ]
  make-runner "quad" -11 [ 255 160 40 ]
  say "سباق بين ثلاثة عدّائين: أسّي وخطي وتربيعي"
      "يبدأ الجميع معاً، وفي كل خطوة يتقدّم كل عدّاء حسب قاعدته — اضغط تشغيل"
  update-plots-gen
  update-bars
end

to make-runner [ l y c ]
  create-runners 1 [
    set lane l
    set rcol c
    set shape "orb"
    set size 3.6
    set color rgba c 255
    setxy (x-pos (lane-val l 0)) y
    set label-color white
    set label fmt (lane-val l 0)
  ]
end

to race-step
  set gen gen + 1
  ask runners [ set x0 xcor  set x1 x-pos (lane-val lane gen) ]
  if show-effects? [
    foreach [ 11 0 -11 ] [ y -> ring-pulse -23.5 y 2 8 c-gold frames ]
  ]
  foreach (range 1 (frames + 1)) [ i ->
    let t i / frames
    let ez ease-in-out t
    ask runners [
      setxy (x0 + (x1 - x0) * ez) ycor
      set size 3.6 * (1 + 0.25 * sin (180 * t))
      if show-effects? and (xcor != x1) [
        hatch-ghosts 1 [
          set shape "circle"
          set size 2.4
          set life 7
          set life0 7
          set color rgba [rcol] of myself 150
        ]
      ]
    ]
    step-fx
    display
    wait (gen-delay / frames)
  ]
  ask runners [
    setxy x1 ycor
    set size 3.6
    set label fmt (lane-val lane gen)
  ]
  say (word "الخطوة " gen " من " race-n)
      "انظر كيف يبتعد العدّاء الأزرق (الأسّي) عن الأخضر (الخطي) والبرتقالي (التربيعي)"
  update-plots-gen
  tick
  if finished? [ race-finale ]
end

to race-finale
  say "فاز الأسّي! الضرب المتكرر ينمو أسرع بكثير من الجمع المتكرر"
      (word "أسّي = " fmt (lane-val "exp" gen) "   |   خطي = " fmt (lane-val "lin" gen)
            "   |   تربيعي = " fmt (lane-val "quad" gen))
  if show-effects? [
    let w one-of runners with [ lane = "exp" ]
    ring-pulse [xcor] of w [ycor] of w 3 16 c-gold (frames + 4)
    foreach n-values 8 [ i -> i ] [ i -> burst [xcor] of w [ycor] of w 6 c-gold 1.2 ]
  ]
  idle-frames (frames + 4)
end

;; ---------------------------------------------------------------------
;;  6d. PLOTS
;; ---------------------------------------------------------------------
to plot-point [ pen g v ]
  set-current-plot plot-g
  set-current-plot-pen pen
  if v > 0 [ plotxy g (log v 10) ]
end

to update-plots-gen
  ifelse mode = m-race [
    plot-point pen-e gen (lane-val "exp" gen)
    plot-point pen-l gen (lane-val "lin" gen)
    plot-point pen-q gen (lane-val "quad" gen)
  ] [
    plot-point pen-e gen (abs (ratio ^ gen))
  ]
end

;; bars: the correct a^n next to the two common mistakes, at generation gen
to update-bars
  set-current-plot plot-b
  clear-plot
  if mode = m-race [ stop ]
  let n shown-n
  let good safe-pow a-val n
  let bad1 a-val * n
  let bad2 safe-pow n a-val
  let hi max (list good bad1 bad2 1)
  let lo min (list good bad1 bad2 0)
  set-plot-x-range 0 3
  set-plot-y-range lo (hi * 1.1)
  set-current-plot-pen pen-b0  plotxy 0 good
  set-current-plot-pen pen-b1  plotxy 1 bad1
  set-current-plot-pen pen-b2  plotxy 2 bad2
end
@#$#@#$#@
GRAPHICS-WINDOW
224
74
737
479
-1
-1
9.0
1
11
1
1
1
0
1
1
1
-28
28
-22
22
0
0
1
ticks
30.0

TEXTBOX
8
4
216
32
مختبر الأسس
20
105.0
1

TEXTBOX
8
32
216
66
aⁿ  تعني: نضرب القاعدة a في نفسها n مرة — وليس a × n
10
5.0
1

BUTTON
8
70
76
105
تهيئة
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
80
70
148
105
تشغيل
go
T
1
T
OBSERVER
NIL
NIL
NIL
NIL
0

BUTTON
152
70
216
105
خطوة
step
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
0

CHOOSER
8
112
216
157
الوضع
mode
"انشطار وتلاشي" "سباق النمو" "مختبر القواعد"
0

SLIDER
8
164
216
197
البسط (num)
num
-6
6
2
1
1
NIL
HORIZONTAL

SLIDER
8
202
216
235
المقام (den)
den
1
5
1
1
1
NIL
HORIZONTAL

SLIDER
8
240
216
273
الأسّ (exponent)
exponent
-5
6
3
1
1
NIL
HORIZONTAL

SLIDER
8
278
216
311
الأسّ الأول m (للقواعد)
m-exp
0
4
2
1
1
NIL
HORIZONTAL

SLIDER
8
316
216
349
الأسّ الثاني n (للقواعد)
n-exp
0
4
3
1
1
NIL
HORIZONTAL

SLIDER
8
354
216
387
زمن الجيل بالثواني
gen-delay
0.1
2
0.6
0.1
1
NIL
HORIZONTAL

SWITCH
8
394
216
427
المؤثرات الحركية
show-effects?
0
1
-1000

SWITCH
8
432
216
465
مقياس لوغاريتمي (السباق)
log-scale?
0
1
-1000

TEXTBOX
8
472
216
490
● أزرق = الناتج موجب
11
105.0
1

TEXTBOX
8
490
216
508
● أحمر = الناتج سالب
11
15.0
1

TEXTBOX
8
508
216
526
● ذهبي = مولود جديد
11
45.0
1

TEXTBOX
8
526
216
544
● رمادي باهت = محذوف
11
5.0
1

TEXTBOX
8
548
216
612
k = عدد العملاء الحقيقيين الذين تمثّلهم كل نقطة. نرسم 1500 نقطة كحد أقصى؛ إذا زاد العدد نكبّر k (انظر الدائرة في أسفل يسار الشاشة).
9
5.0
1

MONITOR
224
4
737
46
NIL
expr-big
3
1
22

MONITOR
224
48
737
70
NIL
expr-line
3
1
12

MONITOR
224
484
737
519
NIL
cap-a
3
1
15

MONITOR
224
522
737
554
NIL
cap-b
3
1
12

MONITOR
224
560
390
606
✓ الصحيح: aⁿ
right-text
3
1
15

MONITOR
395
560
561
606
✗ خطأ: a × n
wrong-times
3
1
15

MONITOR
566
560
737
606
✗ خطأ: nᵃ
wrong-pow
3
1
15

PLOT
746
4
1030
176
نمو القيمة
الجيل
log10 للقيمة
0.0
10.0
0.0
5.0
true
true
"" ""
PENS
"أسّي aⁿ" 1.0 0 -13345367 true "" ""
"خطي a×n" 1.0 0 -10899396 true "" ""
"تربيعي n²" 1.0 0 -955883 true "" ""

PLOT
746
182
1030
350
قارن: الصحيح والأخطاء
الأعمدة
القيمة
0.0
3.0
0.0
10.0
false
true
"" ""
PENS
"✓ aⁿ" 1.0 1 -10899396 true "" ""
"✗ a×n" 1.0 1 -2674135 true "" ""
"✗ nᵃ" 1.0 1 -955883 true "" ""

MONITOR
746
356
886
401
الجيل
gen
0
1
14

MONITOR
892
356
1030
401
نقاط مرسومة
count dots
0
1
14

MONITOR
746
407
886
452
k (عميل لكل نقطة)
k
2
1
14

MONITOR
892
407
1030
452
العدد الحقيقي الملوّن
colored-text
0
1
14

TEXTBOX
746
458
1030
476
أمثلة جاهزة من الكتاب:
11
0.0
1

BUTTON
746
480
838
510
2^5
set mode m-fission set num 2 set den 1 set exponent 5 setup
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
842
480
934
510
(2/5)^2
set mode m-fission set num 2 set den 5 set exponent 2 setup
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
938
480
1030
510
(-3)^4
set mode m-fission set num -3 set den 1 set exponent 4 setup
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
746
514
838
544
(-2)^5
set mode m-fission set num -2 set den 1 set exponent 5 setup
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
842
514
934
544
5^0
set mode m-fission set num 5 set den 1 set exponent 0 setup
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
938
514
1030
544
3^-2
set mode m-fission set num 3 set den 1 set exponent -2 setup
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
746
548
838
578
(-2)^-3
set mode m-fission set num -2 set den 1 set exponent -3 setup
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
842
548
934
578
(3/2)^3
set mode m-fission set num 3 set den 2 set exponent 3 setup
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
938
548
1030
578
2^2 x 2^3
set mode m-rules set num 2 set den 1 set m-exp 2 set n-exp 3 setup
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
746
582
838
612
(-2)^2 x (-2)^3
set mode m-rules set num -2 set den 1 set m-exp 2 set n-exp 3 setup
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
842
582
934
612
6^6 تكبير
set mode m-fission set num 6 set den 1 set exponent 6 setup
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
938
582
1030
612
سباق 2^6
set mode m-race set num 2 set den 1 set exponent 6 setup
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1
@#$#@#$#@
## ما هذا؟ / WHAT IS IT?

مختبر الأسس: نموذج يشرح القوى الصحيحة لعدد نسبي aⁿ (الصف الثامن – الجبر، الوحدة 2).

**الفكرة:** aⁿ تعني أن نضرب القاعدة a في نفسها n مرة، وليس a × n.

## الأوضاع الثلاثة

1. **انشطار وتلاشي**: الأس الموجب = كل عميل ينقسم إلى |a| عملاء في كل جيل. الأس السالب = الحشد يتقلّص ويبقى المقلوب (النقاط الرمادية المحذوفة تتلاشى والملوّنة هي الباقية).
2. **سباق النمو**: ثلاثة عدّائين: أسّي aⁿ، خطي a×n، تربيعي n².
3. **مختبر القواعد**: المرحلة 1 تبني aᵐ، والمرحلة 2 تكمل إلى aᵐ⁺ⁿ، فنرى أن aᵐ × aⁿ = aᵐ⁺ⁿ. النقاط ذات الإطار الذهبي هي القوة الأولى، وفي النهاية تتجمّع كل واحدة مع أبنائها في مجموعة: aᵐ مجموعة × aⁿ نقطة = aᵐ⁺ⁿ.

## الألوان
أزرق = ناتج موجب، أحمر = ناتج سالب، ذهبي = مولود جديد، رمادي باهت = محذوف.

## التكبير k
نرسم 1500 نقطة كحد أقصى. إذا كان العدد الحقيقي أكبر، فكل نقطة تمثّل k عميلاً حقيقياً (الدائرة الصغيرة أسفل يسار الشاشة).

## كيف تستخدمه / HOW TO USE
اختر الوضع، اضبط البسط num والمقام den (القاعدة = num/den) والأسّ، ثم اضغط تهيئة ثم تشغيل (أو خطوة). الأزرار الجاهزة تحمّل أمثلة الكتاب.
القيمتان الخاطئتان (a×n و nᵃ) تظهران بجانب الصحيحة في الأسفل وفي المخطط العمودي.
إذا كان الجهاز بطيئاً أوقف «المؤثرات الحركية».

## ملاحظة
إذا ظهرت مربعات بدل الأسس العلوية (²³) غيّر use-sup? إلى false في إجراء setup.

## CREDITS
Powers Lab Pro v2 – NetLogo 6.4.
@#$#@#$#@
default
true
0
Polygon -7500403 true true 150 5 40 250 150 205 260 250

circle
false
0
Circle -7500403 true true 0 0 300

orb
false
0
Circle -7500403 true true 0 0 300
Circle -1 true false 60 45 80

orb ring
false
0
Circle -7500403 true true 0 0 300
Circle -1 true false 60 45 80
Circle -1184463 false false 0 0 300
Circle -1184463 false false 14 14 272
Circle -1184463 false false 28 28 244

ring
false
0
Circle -7500403 false true 0 0 300
Circle -7500403 false true 12 12 276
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
1
