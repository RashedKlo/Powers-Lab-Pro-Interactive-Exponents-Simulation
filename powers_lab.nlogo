;; =====================================================================
;;  مختبر الأسس  |  POWERS LAB  v5  "Nine Living Screens"          NetLogo 6.4
;;  University cinematic edition — every screen stays alive
;;
;;  SCREENS   0 Opening → 1 Explore → 2 Compare → 3 Rules → 4 Sign Lab → 5 Mirror
;;            → 6 Paper Folding → 7 Challenge → 8 Summary   (new in v5: 4-7)
;;  CONTROLS  Previous / Next / Play scene / Full presentation,
;;            Scenario selector, Speed selector, Effects switch.
;;
;;  THE MATHEMATICAL IDEA
;;     a^n  = multiply the base a by ITSELF n times (not a × n)
;;     a^-n = 1 / a^n  (the crowd shrinks to the reciprocal)
;;     a^0  = 1        (nothing multiplied yet)
;;     a^m × a^n = a^(m+n)     sign of a^n = sign(a)^n
;;
;;  DESIGN PHILOSOPHY (v4)
;;     Every visual element has a continuous or staged job.
;;     After the main computation finishes the world does not freeze:
;;       – stars drift and breathe
;;       – arena and rings pulse slowly
;;       – crowd keeps a gentle living motion (breath + micro-orbit)
;;       – HUD elements float, scale, and pulse
;;       – captions and equations ease into place
;;     Transitions remain cinematic (iris wipe).
;;
;;  HOW THE CODE IS ORGANISED
;;     1 globals, breeds, colours & easing
;;     2 scenarios & maths helpers
;;     3 text reporters (monitors)
;;     4 start-up, navigation, transitions
;;     5 continuous living animation (the heart of v4)
;;     6 the crowd engine (fission / decay)
;;     7 effects (rings, sparks, fireworks, trails)
;;     8 the five screens
;;     9 race + comparison bars
;;    10 buttons
;; =====================================================================

globals [
  screen ready? busy? tour-n quiet? narrate? use-sup?
  num den exponent m-exp n-exp
  gen-delay frames
  gen k max-visible pos? prev-pos? race-max arena-r dot-size
  focus f0 f1 arena-t arena-c0 arena-c1
  legend-dot badge ladder-mark ladder-sp
  cap-a cap-b expr-override
  ;; living-animation state
  pulse-phase breath-phase drift-phase
  finished-this-screen?
  idle-alive?
  ;; v5
  last-actor grp-now hop-x scan-t twin-t rocket-t moon-t paper-t ring-t sgn-base
]

;; breeds layered: first = bottom
breed [ stars star ]
breed [ comets comet ]
breed [ backdrops backdrop ]
breed [ navs nav ]
breed [ marks mark ]
breed [ actors actor ]
breed [ ghosts ghost ]
breed [ dots dot ]
breed [ runners runner ]
breed [ rings ring ]
breed [ sparks spark ]
breed [ irises iris ]

stars-own   [ ph vx vy base-size ]
comets-own  [ cm-vx cm-vy ]
actors-own  [ a-kind a-live? a-ph a-cx a-cy a-rad a-spd a-size a-aux a-grp a-id ]
backdrops-own [ ph ]
marks-own   [ b0 b1 l0 l1 base-y float-phase ]
dots-own [
  alive? rnk fam x0 y0 x1 y1 s0 s1 c0 c1
  pop? pulse? fading? trail? still? dly pushx pushy
  home-x home-y angle orbit-r breath-off
]
ghosts-own  [ life life0 ]
sparks-own  [ life life0 spx spy cc grav ]
rings-own   [ life life0 s-a s-b cc perm? ]
runners-own [ lane rcol x0 x1 base-y bob-phase ]

;; ---------------------------------------------------------------------
;;  1. COLOURS & EASING
;; ---------------------------------------------------------------------
to-report c-pos    report [  40 130 255 ] end
to-report c-neg    report [ 240  70  60 ] end
to-report c-gold   report [ 255 215  70 ] end
to-report c-grey   report [ 150 155 168 ] end
to-report c-green  report [  60 200 120 ] end
to-report c-orange report [ 255 160  40 ] end
to-report c-bg     report [  10  15  30 ] end
to-report c-arena  report [  19  28  54 ] end
to-report c-lane   report [  20  28  52 ] end
to-report c-dim    report [  90 105 140 ] end

to-report rgba [ c a ] report (list (item 0 c) (item 1 c) (item 2 c) a) end
to-report mix [ c1a c2a t ] report (map [ [u v] -> u + (v - u) * t ] c1a c2a) end
to-report sign-col [ p ] report ifelse-value p [ c-pos ] [ c-neg ] end
to-report alive-col report rgba (sign-col pos?) 235 end
to-report dead-col  report rgba c-grey 55 end

to-report ease-out [ t ] report 1 - (1 - t) ^ 3 end
to-report ease-in-out [ t ]
  report ifelse-value (t < 0.5) [ 4 * t * t * t ] [ 1 - ((2 - 2 * t) ^ 3) / 2 ]
end
to-report ease-back [ t ]
  report 1 + 2.70158 * ((t - 1) ^ 3) + 1.70158 * ((t - 1) ^ 2)
end

;; ---------------------------------------------------------------------
;;  2. SCENARIOS & MATHS
;; ---------------------------------------------------------------------
to-report scenario-names
  report [ "2⁵" "(2/5)²" "(−3)⁴" "(−2)⁵" "5⁰" "3⁻²" "(−2)⁻³" "(3/2)³" "(1/2)⁴" "(−1)⁷" "6⁶  (تكبير)" ]
end
to-report scenario-data
  report [ [2 1 5 2 3] [2 5 2 1 1] [-3 1 4 2 2] [-2 1 5 2 3] [5 1 0 1 2]
           [3 1 -2 2 1] [-2 1 -3 1 2] [3 2 3 1 2] [1 2 4 2 2] [-1 1 7 3 4] [6 1 6 3 3] ]
end

to load-scenario
  let i position scenario scenario-names
  if i = false [ set i 0 ]
  let d item i scenario-data
  use-base (item 0 d) (item 1 d) (item 2 d) (item 3 d) (item 4 d)
  apply-speed
end
to use-base [ nu de ex m nn ]
  set num nu  set den de  set exponent ex  set m-exp m  set n-exp nn
end
to apply-speed
  set gen-delay ifelse-value (speed = "هادئ") [ 1.05 ]
    [ ifelse-value (speed = "عادي") [ 0.62 ] [ 0.32 ] ]
end

to-report a-val report num / den end
to-report rules? report screen = 3 end
to-report eff-exp report ifelse-value rules? [ m-exp + n-exp ] [ exponent ] end

to-report p-val report ifelse-value (eff-exp >= 0) [ abs num ] [ den ] end
to-report q-val report ifelse-value (eff-exp >= 0) [ den ] [ abs num ] end
to-report ratio report p-val / q-val end
to-report shrinking? report p-val < q-val end

to-report pool-at [ g ]
  report ifelse-value shrinking? [ q-val ^ (abs eff-exp) ] [ p-val ^ g ]
end
to-report colored-at [ g ]
  report ifelse-value shrinking?
    [ (p-val ^ g) * (q-val ^ ((abs eff-exp) - g)) ]
    [ p-val ^ g ]
end

to-report drawn-count [ g ] report max (list 1 (min (list (pool-at g) max-visible))) end
to-report scale-k [ g ] report (pool-at g) / (drawn-count g) end
to-report colored-dots [ g ]
  let tt drawn-count g
  let tc round ((colored-at g) / (scale-k g))
  if (colored-at g) > 0 and tc = 0 [ set tc 1 ]
  report min (list tc tt)
end
to-report size-for [ n ] report max (list 0.85 (min (list 5.5 (1.45 * arena-r / sqrt n)))) end

to-report finished? report ifelse-value (screen = 2) [ gen >= race-n ] [ gen >= abs eff-exp ] end
to-report race-n report max (list 1 (abs exponent)) end
to-report lane-val [ l g ]
  let a abs a-val
  if l = "exp" [ report a ^ g ]
  if l = "lin" [ report a * g ]
  report g * g
end
to-report safe-pow [ bs ex ] report ifelse-value (defined-pow? bs ex) [ bs ^ ex ] [ 0 ] end
to-report defined-pow? [ bs ex ]
  let good true
  carefully [ let r bs ^ ex ] [ set good false ]
  report good
end

;; ---------------------------------------------------------------------
;;  3. TEXT FOR THE MONITORS
;; ---------------------------------------------------------------------
to-report sup [ n ]
  let s (word n)
  let sups [ "⁰" "¹" "²" "³" "⁴" "⁵" "⁶" "⁷" "⁸" "⁹" "⁻" ]
  report reduce [ [a b] -> (word a b) ]
    (n-values (length s) [ i -> item (position (item i s) "0123456789-") sups ])
end
to-report exp-text [ n ] report ifelse-value use-sup? [ sup n ] [ (word "^" n) ] end
to-report num-text [ x ] report ifelse-value (x < 0) [ (word "−" abs x) ] [ (word x) ] end
to-report base-text
  report ifelse-value (den = 1) [ (word "(" num-text num ")") ] [ (word "(" num-text num "/" den ")") ]
end
to-report abs-base
  report ifelse-value (den = 1) [ (word "(" abs num ")") ] [ (word "(" abs num "/" den ")") ]
end
to-report dec-text [ r ]
  let a abs r
  let sg ifelse-value (r < 0) [ "−" ] [ "" ]
  if a = 0 [ report "0" ]
  if a >= 0.001 [ report (word sg precision a 4) ]
  let z floor (0 - (log a 10))
  let zeros reduce [ [x y] -> (word x y) ] (n-values z [ "0" ])
  report (word sg "0." zeros round (a * 10 ^ (z + 2)))
end
to-report fmt [ v ] report ifelse-value (v = int v) [ num-text (int v) ] [ dec-text v ] end
to-report par-num [ x ] report ifelse-value (x < 0) [ (word "(" num-text x ")") ] [ (word x) ] end
to-report times-text
  report (word ifelse-value (den = 1) [ par-num num ] [ base-text ] "×" par-num eff-exp)
end
to-report fmt-k report ifelse-value (k < 10) [ precision k 1 ] [ round k ] end
to-report signed-n [ g ] report ifelse-value (eff-exp < 0) [ 0 - g ] [ g ] end

to-report short-value [ g ]
  let s ifelse-value (num < 0 and (g mod 2 = 1)) [ "−" ] [ "" ]
  let pg p-val ^ g
  let qg q-val ^ g
  if pg = 0 [ report "0" ]
  report ifelse-value (qg = 1) [ (word s pg) ] [ (word s pg "/" qg) ]
end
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
to-report rung-text [ g ] report (word base-text (exp-text (signed-n g)) " = " short-value g) end

to-report screen-title
  report item screen [
    "الافتتاح: قوّة العدد وما معنى aⁿ"
    "الاستكشاف: كيف يتصرّف الحشد مع القوة؟"
    "المقارنة: نموّ أسّي أم خطي أم تربيعي؟"
    "مختبر القواعد: ضرب القوى ذات القاعدة الواحدة"
    "مختبر الإشارة: القاعدة السالبة تقلب اللون"
    "المرآة: الأس الموجب والأس السالب متقابلان"
    "من الواقع: كم طيّة لنصل إلى القمر؟"
    "تحدّي الخلاصة: اختبر فهمك"
    "الخلاصة والتأمّل"
  ]
end

to-report expr-big
  if expr-override != "" [ report expr-override ]
  if screen = 2 [
    report (word "n=" gen ":   " abs-base (exp-text gen) "=" fmt (lane-val "exp" gen)
      "  |  " abs-base "×" gen "=" fmt (lane-val "lin" gen)
      "  |  " gen (exp-text 2) "=" fmt (lane-val "quad" gen))
  ]
  if rules? and gen > m-exp [
    report (word base-text (exp-text m-exp) " × " base-text (exp-text (gen - m-exp))
      " = " base-text (exp-text gen) " = " value-text gen)
  ]
  report (word base-text (exp-text (signed-n gen)) " = " value-text gen)
end

to-report expr-line
  if expr-override != "" or screen = 2 or screen >= 4 [ report "" ]
  if gen = 0 [ report "= 1" ]
  let one base-text
  let prod ifelse-value (gen <= 4)
    [ reduce [ [a b] -> (word a " × " b) ] (n-values gen [ one ]) ]
    [ (word one " × " one " × … × " one) ]
  report ifelse-value (eff-exp < 0) [ (word "= 1 ÷ [ " prod " ]") ] [ (word "= " prod) ]
end

to-report right-val report safe-pow a-val eff-exp end
to-report times-val report a-val * eff-exp end
to-report pow-val   report safe-pow eff-exp a-val end
to-report pow-text
  report ifelse-value (den = 1) [ (word "(" num-text eff-exp ")" (exp-text num)) ]
                                [ (word "(" num-text eff-exp ")^" base-text) ]
end

;; ---------------------------------------------------------------------
;;  4. START-UP, NAVIGATION, TRANSITIONS
;; ---------------------------------------------------------------------
to startup init end

to init
  clear-all
  set max-visible 1500
  set arena-r 17.5
  set frames 16
  set use-sup? true
  set busy? false
  set quiet? false
  set narrate? true
  set tour-n -1
  set expr-override ""
  set gen 0  set k 1  set pos? true  set prev-pos? true
  set screen 0
  set ready? true
  set pulse-phase 0
  set breath-phase 0
  set drift-phase 0
  set finished-this-screen? false
  set idle-alive? true
  set grp-now 0
  set hop-x -99
  set sgn-base -1
  load-scenario
  reset-ticks
  scene-base
  say "مرحباً بك في مختبر الأسس"
      "اضغط «تشغيل المشهد» لبدء الافتتاح، أو «العرض الكامل» لمشاهدة الرحلة كاملة"
  display
end

to scene-base
  clear-scene
  create-stars 75 [
    setxy (random-xcor) (random-float 42 - 19)
    set shape "circle"
    set base-size 0.18 + random-float 0.32
    set size base-size
    set ph random 360
    set vx (random-float 0.018 - 0.009)
    set vy (random-float 0.012 - 0.006)
    set color (list 190 205 255 (40 + random 50))
  ]
  draw-nav
end

to clear-scene
  ask turtles with [ not member? self irises ] [ die ]
  ask patches [ set pcolor c-bg  set plabel "" ]
  set focus 0  set arena-t 0  set legend-dot 0  set ladder-mark 0  set badge 0  set ladder-sp 0
  set scan-t 0  set twin-t 0  set rocket-t 0  set moon-t 0  set paper-t 0  set ring-t 0
  set grp-now 0  set hop-x -99
  set expr-override ""
  set gen 0
  set finished-this-screen? false
end

to clear-crowd
  ask (turtle-set dots rings ghosts sparks marks runners) [ die ]
  ask patches with [ pycor <= 19 and (pxcor <= -20 or pxcor >= 20) ] [ set plabel "" ]
  set focus 0  set legend-dot 0  set ladder-mark 0  set badge 0  set ladder-sp 0
end

to draw-nav
  let names nav-names
  ask patches with [ pycor = 23 and pxcor >= -35 and pxcor <= 35 ] [
    set pcolor ifelse-value (pxcor <= nav-x screen) [ [ 70 62 30 ] ] [ [ 20 28 52 ] ]
  ]
  foreach range 9 [ i ->
    let x nav-x i
    ask patch x 21 [
      set plabel item i names
      set plabel-color ifelse-value (i = screen) [ c-gold ] [ c-dim ]
    ]
    create-navs 1 [
      setxy x 23
      set shape "circle"
      set size ifelse-value (i = screen) [ 1.9 ] [ 1.05 ]
      set color ifelse-value (i = screen) [ c-gold ] [ c-dim ]
    ]
  ]
end

to say [ a b ] set cap-a a  set cap-b b end

;; iris transition
to iris-size [ s ] ask irises [ set size s ] end
to iris-cover
  create-irises 1 [ setxy 0 0  set shape "circle"  set color [ 8 12 26 ]  set size 0 ]
  create-irises 1 [ setxy 0 0  set shape "ring"    set color (list 255 215 70 230)  set size 0 ]
  foreach range 13 [ i ->
    iris-size (96 * ease-in-out (i / 12))
    living-tick 0.5
    display
    wait 0.014
  ]
end
to iris-reveal
  foreach range 13 [ i ->
    iris-size (96 * (1 - ease-out (i / 12)))
    living-tick 0.5
    display
    wait 0.014
  ]
  ask irises [ die ]
end

to goto-screen [ n ]
  if busy? [ stop ]
  set busy? true
  set idle-alive? false
  iris-cover
  set screen n
  scene-base
  say "" ""
  iris-reveal
  carefully [ play-screen ] [
    say "حدث خطأ غير متوقّع" error-message
  ]
  set idle-alive? true
  set busy? false
end

to play-screen
  load-scenario
  set quiet? false
  set narrate? true
  set expr-override ""
  set finished-this-screen? false
  if screen = 0 [ play-intro ]
  if screen = 1 [ play-explore ]
  if screen = 2 [ play-compare ]
  if screen = 3 [ play-rules ]
  if screen = 4 [ play-sign ]
  if screen = 5 [ play-mirror ]
  if screen = 6 [ play-fold ]
  if screen = 7 [ play-quiz ]
  if screen = 8 [ play-summary ]
  set finished-this-screen? true
end

;; ---------------------------------------------------------------------
;;  5. CONTINUOUS LIVING ANIMATION  (core of v4)
;; ---------------------------------------------------------------------
;; Called every frame / idle step so the world never feels frozen.
to living-tick [ intensity ]
  set pulse-phase pulse-phase + 4.2 * intensity
  set breath-phase breath-phase + 2.8 * intensity
  set drift-phase drift-phase + 1.6 * intensity
  if pulse-phase > 360 [ set pulse-phase pulse-phase - 360 ]
  if breath-phase > 360 [ set breath-phase breath-phase - 360 ]
  if drift-phase > 360 [ set drift-phase drift-phase - 360 ]

  ;; stars: twinkle + gentle drift
  ask stars [
    set ph ph + 6.5 * intensity
    set size base-size * (0.82 + 0.28 * (0.5 + 0.5 * sin ph))
    set color (list 190 205 255 (38 + 42 * (0.5 + 0.5 * sin (ph * 1.3))))
    let nx xcor + vx * intensity
    let ny ycor + vy * intensity
    if nx > max-pxcor or nx < min-pxcor [ set vx 0 - vx  set nx xcor + vx ]
    if ny > max-pycor - 2 or ny < min-pycor + 1 [ set vy 0 - vy  set ny ycor + vy ]
    setxy nx ny
  ]

  ;; arena soft breathing
  if is-turtle? arena-t [
    ask arena-t [
      let breathe 1 + 0.018 * sin breath-phase
      set size (2 * arena-r + 2.4) * breathe
    ]
    ask backdrops with [ shape = "ring" ] [
      let breathe 1 + 0.022 * sin (breath-phase + ph * 40)
      set size ((2 * arena-r + 2.4) + ph) * breathe
    ]
  ]

  ;; permanent focus ring gentle pulse
  if is-turtle? focus [
    ask focus [
      set size f1 * (1 + 0.035 * sin (pulse-phase * 1.1))
    ]
  ]

  ;; nav dots: current one breathes, others soft glow
  ask navs [
    let active? (abs (xcor - (nav-x screen)) < 0.5)
    ifelse active?
      [ set size 1.9 + 0.28 * sin (pulse-phase * 1.4)
        set color mix c-gold [ 255 255 220 ] (0.35 + 0.25 * sin (pulse-phase * 1.2)) ]
      [ set size 1.05 + 0.08 * sin (pulse-phase * 0.7 + xcor * 8)
        set color c-dim ]
  ]

  ;; living crowd (after computation finishes)
  if finished-this-screen? and any? dots [
    ask dots with [ alive? ] [
      set angle angle + 0.35 * intensity
      let br 1 + 0.07 * sin (breath-phase + breath-off)
      let ox home-x + orbit-r * 0.55 * sin angle
      let oy home-y + orbit-r * 0.55 * cos angle
      setxy ox oy
      set size s1 * br
    ]
    ask dots with [ not alive? ] [
      set size s1 * (0.9 + 0.06 * sin (breath-phase * 0.6 + who))
    ]
  ]

  ;; legend and badge float
  if is-turtle? legend-dot [
    ask legend-dot [
      set size 2.4 * (1 + 0.06 * sin (pulse-phase * 0.9))
    ]
  ]
  if is-turtle? badge [
    ask badge [
      set size 4 * (1 + 0.05 * sin (pulse-phase * 1.15))
      set ycor 6.5 + 0.18 * sin (breath-phase * 0.8)
    ]
  ]
  if is-turtle? ladder-mark [
    ask ladder-mark [
      set size 1.5 * (1 + 0.12 * sin (pulse-phase * 1.3))
    ]
  ]

  ;; runners soft bob when race finished
  if finished-this-screen? and any? runners [
    ask runners [
      set bob-phase bob-phase + 5 * intensity
      set ycor base-y + 0.22 * sin bob-phase
      set size 3.6 * (1 + 0.08 * sin (bob-phase * 0.9))
    ]
  ]

  ask actors [ act-live intensity ]
  comet-step intensity

  step-fx
end

;; safer wait that still keeps the world breathing
to living-wait [ secs ]
  let steps max (list 1 round (secs / 0.018))
  repeat steps [
    living-tick 1
    display
    wait 0.016
  ]
end

;; ---------------------------------------------------------------------
;;  6. THE CROWD ENGINE
;; ---------------------------------------------------------------------
to-report phyllo-x [ i n ] report arena-r * 0.96 * sqrt ((i + 0.5) / n) * sin (i * 137.508) end
to-report phyllo-y [ i n ] report arena-r * 0.96 * sqrt ((i + 0.5) / n) * cos (i * 137.508) end

to setup-dots
  set gen 0
  set pos? true
  set prev-pos? true
  let n0 drawn-count 0
  set k scale-k 0
  set dot-size size-for n0
  if not is-turtle? arena-t [ make-arena ]
  ifelse shrinking?
    [ foreach range n0 [ i -> make-dot (phyllo-x i n0) (phyllo-y i n0) i n0 ] ]
    [ make-dot 0 0 0 1 ]
  if shrinking? [ make-focus ]
  if screen != 0 [ draw-hud ]
  if narrate? [ say-start ]
  update-legend
  play-frames
end

to make-arena
  create-backdrops 1 [
    set arena-t self
    set shape "circle"
    setxy 0 0
    set size 0
    set color c-arena
  ]
  set arena-c0 c-arena
  set arena-c1 c-arena
  foreach [ 1.0 2.0 3.2 ] [ d ->
    create-backdrops 1 [
      set shape "ring"
      set size 0
      setxy 0 0
      set color (list 70 110 200 (90 - d * 16))
      set ph d
    ]
  ]
  foreach range 3 [ j ->
    make-actor "orbit" 0 0 0.9 c-gold "orb"
    ask last-actor [
      set a-ph (120 * j)
      tune 22 1.0 19.5
    ]
  ]
  foreach range 15 [ i ->
    let s (2 * arena-r + 2.4) * ease-back (i / 14)
    ask arena-t [ set size s ]
    ask backdrops with [ shape = "ring" ] [ set size s + ph ]
    living-tick 0.6
    display
    wait 0.014
  ]
end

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
    set home-x x  set home-y y
    set angle random 360
    set orbit-r 0.15 + random-float 0.35
    set breath-off random 360
    set pop? true
    set pulse? false
    set still? false
    set dly 0.4 * r / (max (list 1 n))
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

to dots-step
  set prev-pos? pos?
  set gen gen + 1
  set pos? not (num < 0 and (gen mod 2 = 1))
  prepare-generation
  if narrate? [ say-gen ]
  update-legend
  play-frames
  light-ladder gen
  tick
  if rules? and gen = m-exp and gen < eff-exp [ stage-break ]
  if finished? and not quiet? [
    if narrate? [ say-finish ]
    celebrate
    set finished-this-screen? true
  ]
  if not finished? [ idle-frames (round (frames * 0.32)) ]
end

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
  if shrinking? [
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
  if is-turtle? badge [ ask badge [ set b0 sign-col prev-pos?  set b1 sign-col pos? ] ]
  if is-turtle? ladder-mark [ ask ladder-mark [ set l0 ycor  set l1 ladder-y gen ] ]
  start-effects old-n tt
end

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
        set home-x xcor  set home-y ycor
        set angle random 360
        set orbit-r 0.15 + random-float 0.4
        set breath-off random 360
      ]
    ]
  ]
end

to place-children [ tt ]
  ask dots [ setxy (x1 + random-float 0.6 - 0.3) (y1 + random-float 0.6 - 0.3) ]
  relax-crowd (ifelse-value (tt <= 40) [ 10 ] [ ifelse-value (tt <= 120) [ 6 ] [ ifelse-value (tt <= 500) [ 5 ] [ 4 ] ] ])
  ask dots [
    set x1 xcor
    set y1 ycor
    set home-x xcor
    set home-y ycor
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
        let offx [xcor] of me - xcor
        let offy [ycor] of me - ycor
        let dist max (list 0.05 (sqrt (offx * offx + offy * offy)))
        let push (d - dist) / dist * 0.5
        set sx sx + offx * push
        set sy sy + offy * push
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

to play-frames
  foreach (range 1 (frames + 1)) [ i ->
    let t i / frames
    tween-dots t
    tween-extras t
    if show-effects? and (i mod 2 = 0) and (i <= frames * 0.7) [ drop-trails ]
    living-tick 0.7
    display
    wait (gen-delay / frames)
  ]
  commit-dots
  if is-turtle? focus [ ask focus [ set size f1  set color rgba (sign-col pos?) 230 ] ]
  if is-turtle? badge [ ask badge [ set color rgba b1 255 ] ]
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
  let ez ease-in-out t
  if is-turtle? arena-t [
    ask arena-t [ set color mix (mix arena-c0 arena-c1 ez) (sign-col pos?) (0.22 * sin (180 * t)) ]
  ]
  if is-turtle? focus [ ask focus [ set size f0 + (f1 - f0) * ease-out t ] ]
  if is-turtle? badge [ ask badge [ set color rgba (mix b0 b1 ez) 255 ] ]
  if is-turtle? ladder-mark [ ask ladder-mark [ setxy xcor (l0 + (l1 - l0) * ease-out t) ] ]
end

to commit-dots
  ask dots [
    setxy x1 y1
    set size s1
    set color c1
    set x0 x1  set y0 y1  set s0 s1  set c0 c1
    set home-x x1  set home-y y1
    set pop? false  set pulse? false  set trail? false  set fading? false
    set still? true  set dly 0
  ]
end

to idle-frames [ n ]
  repeat n [
    living-tick 1
    display
    wait (gen-delay / frames)
  ]
end

;; HUD
to-report ladder-y [ g ] report 14 - g * ladder-sp end

to draw-hud
  let tot abs eff-exp
  set ladder-sp min (list 4 (28 / (tot + 1)))
  ask patch -27 18 [ set plabel "الأجيال"  set plabel-color c-dim ]
  foreach range (tot + 1) [ g ->
    ask patch -27 (round ladder-y g) [ set plabel rung-text g  set plabel-color [ 70 85 120 ] ]
  ]
  create-marks 1 [
    set ladder-mark self
    set shape "orb"
    set size 1.5
    setxy -35 ladder-y 0
    set color c-gold
    set float-phase random 360
  ]
  create-marks 1 [
    set badge self
    set shape "orb"
    set size 4
    setxy 28 6.5
    set color rgba c-pos 255
    set b0 c-pos  set b1 c-pos
    set float-phase random 360
  ]
  ask patch 28 11 [ set plabel "الإشارة"  set plabel-color c-dim ]
  ask patch 28 17 [ set plabel "الجيل"  set plabel-color c-dim ]
  light-ladder 0
end

to-report reached-col [ r ]
  report ifelse-value rules? [
    ifelse-value (r <= m-exp) [ [ 230 200 90 ] ] [ [ 120 220 200 ] ]
  ] [ [ 150 165 205 ] ]
end

to light-ladder [ g ]
  if ladder-sp = 0 [ stop ]
  foreach range ((abs eff-exp) + 1) [ r ->
    ask patch -27 (round ladder-y r) [
      set plabel-color ifelse-value (r = g) [ [ 255 255 255 ] ]
        [ ifelse-value (r < g) [ reached-col r ] [ [ 70 85 120 ] ] ]
    ]
  ]
  ask patch 28 15 [ set plabel gen  set plabel-color white ]
  ask patch 28 2 [
    set plabel ifelse-value pos? [ "موجبة" ] [ "سالبة" ]
    set plabel-color sign-col pos?
  ]
end

to update-legend
  if screen = 0 [ stop ]
  if not is-turtle? legend-dot [
    create-marks 1 [
      set legend-dot self
      set shape "orb"
      setxy 28 -11
      set label-color white
      set float-phase random 360
    ]
    ask patch 28 -8 [ set plabel "كل نقطة تمثّل"  set plabel-color c-dim ]
  ]
  ask legend-dot [
    set size 2.4
    set color rgba (ifelse-value (k > 1.05) [ c-gold ] [ [ 200 205 220 ] ]) 255
  ]
  ask patch 28 -14 [
    set plabel (word "k = " fmt-k)
    set plabel-color ifelse-value (k > 1.05) [ c-gold ] [ white ]
  ]
end

;; ---------------------------------------------------------------------
;;  7. EFFECTS
;; ---------------------------------------------------------------------
to start-effects [ old-n tt ]
  if not show-effects? [ stop ]
  ring-pulse 0 0 2 (2 * arena-r + 4) (sign-col pos?) frames
  let spots []
  ifelse tt > old-n [
    let ps dots with [ not pop? ]
    set spots [ (list x1 y1) ] of (n-of (min (list 40 count ps)) ps)
    foreach spots [ s -> burst (item 0 s) (item 1 s) 5 c-gold 0.9 ]
    let cs dots with [ pop? ]
    ask n-of (min (list 110 count cs)) cs [ set trail? true ]
  ] [
    ifelse any? dots with [ fading? ] [
      let fs dots with [ fading? ]
      set spots [ (list x1 y1) ] of (n-of (min (list 50 count fs)) fs)
      foreach spots [ s -> burst (item 0 s) (item 1 s) 2 c-grey 0.35 ]
    ] [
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
    let h random-float 360
    let v spd * (0.5 + random-float 0.9)
    set spx v * sin h
    set spy v * cos h
    set grav 0
    set life 10 + random 5
    set life0 life
    set cc col
    set color rgba col 255
  ]
end

to firework [ x y col ]
  ring-pulse x y 1 10 col 16
  create-sparks 26 [
    setxy x y
    set shape "circle"
    set size 0.35 + random-float 0.35
    let h random-float 360
    let v 0.35 + random-float 0.75
    set spx v * sin h
    set spy v * cos h
    set grav 0.03
    set life 22 + random 10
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
    set spy spy - grav
    let nx xcor + spx
    let ny ycor + spy
    ifelse (life <= 0) or (abs nx > max-pxcor - 0.5) or (ny > max-pycor - 0.5) or (ny < min-pycor + 0.5)
      [ die ]
      [ setxy nx ny
        set spx spx * ifelse-value (grav > 0) [ 0.95 ] [ 0.86 ]
        set spy spy * ifelse-value (grav > 0) [ 0.95 ] [ 0.86 ]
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
;;  STORY MOMENTS
;; ---------------------------------------------------------------------
to say-start
  ifelse rules? [
    say "المرحلة 1: نبني القوة الأولى جيلاً بعد جيل"
        (word "ثم المرحلة 2: نكمل " n-exp " أجيال أخرى ونرى ماذا ينتج من ضرب القوتين")
  ] [
    ifelse not shrinking? [
      say "نبدأ بنقطة واحدة تمثّل عميلاً واحداً"
          (word "في كل جيل ينقسم كل عميل إلى " p-val " عملاء")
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
        set b (word "ولهذا الناتج " fmt right-val " وليس " fmt times-val " (القاعدة × الأس)")
      ] [
        set a "الأس السالب جعل الحشد يتقلّص إلى المقلوب"
        set b (word "بقي " fmt (colored-at gen) " من أصل " fmt (pool-at gen) " فالقيمة = " fmt right-val)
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
    firework -26 8 c-gold
    firework 26 8 (sign-col pos?)
  ]
  if rules? and not shrinking? [ regroup-families ]
  idle-frames (frames + 4)
end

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
        set home-x x1  set home-y y1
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
  ]
end

;; ---------------------------------------------------------------------
;;  8. THE FIVE SCREENS
;; ---------------------------------------------------------------------
to play-intro
  use-base 2 1 4 2 2
  set narrate? false
  set expr-override "aⁿ = ؟"
  say "ما معنى aⁿ ؟" "سؤال بسيط، لكنه يخفي فكرة جميلة... لنراها بأعيننا"
  living-wait 1.1
  set quiet? true
  setup-dots
  say "كل شيء يبدأ بعميل واحد" "سنقول إن القاعدة هي a = 2: في كل جيل ينقسم كل عميل إلى 2"
  set expr-override ""
  living-wait 1.0
  repeat 4 [
    dots-step
    say (word "الجيل " gen) "ضربنا في 2 مرة أخرى"
  ]
  set expr-override "aⁿ = a × a × ⋯ × a"
  say "aⁿ تعني: اضرب a في نفسها n مرة" "لا تعني a × n — هذه هي الفكرة الأولى"
  if show-effects? [ ring-pulse 0 0 2 (2 * arena-r + 8) c-gold (frames + 4) ]
  swirl
  say "لنكتشف التفاصيل" "اضغط «التالي» للانتقال إلى الاستكشاف"
  if show-effects? [ firework -26 8 c-gold  firework 26 8 c-pos ]
  living-wait 1.6
  set quiet? false
  set finished-this-screen? true
end

to swirl
  commit-dots
  ask n-of (min (list 100 count dots)) dots [ set trail? true ]
  foreach range 34 [ i ->
    let ang 260 * ease-in-out (i / 33)
    ask dots [
      let r sqrt (x1 * x1 + y1 * y1)
      let a0 atan x1 y1
      setxy (r * sin (a0 + ang)) (r * cos (a0 + ang))
    ]
    if show-effects? and (i mod 3 = 0) [ drop-trails ]
    living-tick 0.8
    display
    wait 0.018
  ]
  ask dots [ set x1 xcor  set y1 ycor  set home-x xcor  set home-y ycor ]
  commit-dots
end

to play-explore
  if num = 0 and eff-exp <= 0 [ undefined-msg stop ]
  setup-dots
  ifelse finished? [ say-finish celebrate ] [ idle-frames (frames / 2) ]
  while [ not finished? ] [ dots-step ]
  ;; keep the living world breathing after finish
  living-wait 2.2
end

to undefined-msg
  say "الصفر لا يُرفع إلى أسّ صفر أو أسّ سالب (غير معرّف)" "اختر سيناريو آخر ثم اضغط «تشغيل المشهد»"
  set finished-this-screen? true
end

to play-rules
  if num = 0 and eff-exp <= 0 [ undefined-msg stop ]
  setup-dots
  idle-frames (frames / 2)
  while [ not finished? ] [ dots-step ]
  living-wait 2.0
end

to play-summary
  let saved gen-delay
  set gen-delay gen-delay * 0.55
  set quiet? true
  set narrate? false
  set expr-override ""
  vignette 2 1 3 "الأس الموجب = ضرب متكرر" "كل نقطة تنقسم، فينمو الحشد بسرعة"
  vignette 3 1 -2 "الأس السالب = المقلوب" "الحشد يتقلّص ويبقى جزء صغير منه"
  vignette -2 1 3 "الإشارة تتبدّل مع كل ضرب" "أس فردي ⟵ أحمر، أس زوجي ⟵ أزرق"
  clear-crowd
  foreach [
    [ "aⁿ = a × a × ⋯ × a" "الأس الموجب: نضرب القاعدة في نفسها n مرة" ]
    [ "a⁻ⁿ = 1 / aⁿ" "الأس السالب: المقلوب" ]
    [ "a⁰ = 1" "الأس صفر: لم نضرب شيئاً بعد" ]
    [ "aᵐ × aⁿ = aᵐ⁺ⁿ" "ضرب القوى ذات القاعدة الواحدة: نجمع الأسّين" ]
  ] [ card ->
    set expr-override item 0 card
    say item 1 card "من رحلتنا في هذا المختبر"
    if show-effects? [
      ring-pulse 0 0 2 46 c-gold 16
      firework (random-float 40 - 20) (random-float 14 - 4) one-of (list c-pos c-neg c-gold c-green)
    ]
    living-wait 1.8
  ]
  say "سؤال للتأمّل: ماذا تتوقع لقيمة (−1)ⁿ كلما زاد n ؟"
      "اختر السيناريو (−1)⁷ ثم اضغط «تشغيل المشهد» في الاستكشاف لتتحقق من إجابتك"
  if show-effects? [
    repeat 10 [
      firework (random-float 56 - 28) (random-float 20 - 4) one-of (list c-pos c-neg c-gold c-green [ 190 120 255 ])
      living-wait 0.35
    ]
  ]
  living-wait 1.6
  set gen-delay saved
  set quiet? false
  set narrate? true
  set finished-this-screen? true
end

to vignette [ nu de ex a b ]
  clear-crowd
  use-base nu de ex 0 0
  say a b
  setup-dots
  while [ not finished? ] [ dots-step ]
  living-wait 1.1
end

;; ---------------------------------------------------------------------
;;  9. SCREEN 2: RACE + COMPARISON BARS
;; ---------------------------------------------------------------------
to play-compare
  setup-race
  idle-frames (frames / 2)
  while [ not finished? ] [ race-step ]
  living-wait 1.4
  wipe-world
  show-bars
  set finished-this-screen? true
  living-wait 2.5
end

to-report lane-y [ l ] report ifelse-value (l = "exp") [ 12 ] [ ifelse-value (l = "lin") [ 2 ] [ -8 ] ] end
to-report x-pos [ v ]
  report -30 + 60 * ((ln (1 + v)) / (ln (1 + race-max)))
end

to setup-race
  set gen 0
  set race-max 1
  foreach range (race-n + 1) [ g ->
    set race-max max (list race-max (lane-val "exp" g) (lane-val "lin" g) (lane-val "quad" g))
  ]
  foreach [ "exp" "lin" "quad" ] [ l ->
    ask patches with [ abs (pycor - lane-y l) <= 4 ] [ set pcolor c-lane ]
  ]
  ask patches with [ pxcor = 33 or pxcor = 34 ] [
    if pycor <= 17 and pycor >= -13 [
      set pcolor ifelse-value ((pxcor + pycor) mod 2 = 0) [ [ 230 230 240 ] ] [ [ 60 66 90 ] ]
    ]
  ]
  ask patch -22 (lane-y "exp" + 3)  [ set plabel "أسّي: ضرب متكرر"        set plabel-color c-pos ]
  ask patch -22 (lane-y "lin" + 3)  [ set plabel "خطي: جمع متكرر"         set plabel-color c-green ]
  ask patch -22 (lane-y "quad" + 3) [ set plabel "تربيعي: الخطوة × نفسها" set plabel-color c-orange ]
  foreach [ 1 10 100 1000 10000 100000 ] [ v ->
    if v <= race-max [ ask patch (round x-pos v) -14 [ set plabel v  set plabel-color [ 170 180 205 ] ] ]
  ]
  ask patch 0 -17 [ set plabel "المقياس لوغاريتمي: كل علامة تساوي 10 أضعاف التي قبلها"  set plabel-color [ 170 180 205 ] ]
  make-runner "exp"  c-pos
  make-runner "lin"  c-green
  make-runner "quad" c-orange
  say "سباق بين ثلاثة عدّائين: أسّي وخطي وتربيعي"
      "يبدأ الجميع معاً، وفي كل خطوة يتقدّم كل عدّاء حسب قاعدته"
end

to make-runner [ l c ]
  create-runners 1 [
    set lane l
    set rcol c
    set shape "orb"
    set size 3.6
    set color rgba c 255
    setxy (x-pos (lane-val l 0)) (lane-y l)
    set base-y lane-y l
    set bob-phase random 360
    set label-color white
    set label fmt (lane-val l 0)
  ]
end

to race-step
  set gen gen + 1
  ask runners [ set x0 xcor  set x1 x-pos (lane-val lane gen) ]
  if show-effects? [
    foreach [ "exp" "lin" "quad" ] [ l -> ring-pulse -30 (lane-y l) 2 8 c-gold frames ]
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
    living-tick 0.7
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
    firework [xcor] of w [ycor] of w c-gold
    firework -10 (lane-y "exp") c-pos
  ]
  idle-frames (frames + 4)
end

to wipe-world
  ask runners [ die ]
  foreach range 19 [ i ->
    let edge -37 + 4 * i
    ask patches with [ pxcor <= edge and pxcor > edge - 5 ] [ set pcolor c-bg  set plabel "" ]
    ask patches with [ pxcor <= edge and pxcor > edge - 5 and pycor = 23 ] [ set pcolor [ 20 28 52 ] ]
    living-tick 0.5
    display
    wait 0.016
  ]
  draw-nav
  clear-race-leftovers
end
to clear-race-leftovers
  ask patches with [ pycor <= 19 ] [ set pcolor c-bg  set plabel "" ]
end

to-report bar-x [ i ] report -17 + 17 * i end
to-report bar-h [ v m ]
  if v = 0 [ report 0 ]
  report max (list 0.6 (min (list 10 (14 * abs v / m))))
end

to show-bars
  let vals (list right-val times-val pow-val)
  let m max (list 0.000001 (max (map [ v -> abs v ] vals)))
  let cols (list c-green c-neg c-orange)
  let heights map [ v -> bar-h v m ] vals
  set expr-override (word base-text (exp-text eff-exp) " = " fmt right-val "   ≠   "
                          times-text " = " fmt times-val)
  say "الصحيح أم الخطأ؟ الأعمدة تكشف الفرق"
      "الخطأ الشائع: ضرب القاعدة في الأس، أو قلب الأدوار بين القاعدة والأس"
  ask patches with [ (pycor = -1) and (abs pxcor <= 26) ] [ set pcolor [ 60 70 100 ] ]
  let low-end max (list 0 (max (map [ i -> ifelse-value (item i vals < 0) [ item i heights ] [ 0 ] ] [ 0 1 2 ])))
  let ny -4.5 - low-end
  let names (list "الصحيح" "خطأ شائع ١" "خطأ شائع ٢")
  let forms (list (word base-text (exp-text eff-exp)) times-text pow-text)
  foreach range 3 [ i ->
    ask patch (bar-x i) ny [ set plabel item i names  set plabel-color item i cols ]
    ask patch (bar-x i) (ny - 2.5) [ set plabel item i forms  set plabel-color white ]
  ]
  foreach range 21 [ f ->
    let t ease-out (f / 20)
    foreach range 3 [ i ->
      let v item i vals
      let h t * item i heights
      let bx bar-x i
      ask patches with [ (abs (pxcor - bx) <= 4) and (pycor != -1) ] [
        let rel ifelse-value (v >= 0) [ pycor + 1 ] [ -1 - pycor ]
        if rel > 0 and rel <= h [
          set pcolor mix (item i cols) [ 255 255 255 ] (0.30 * rel / 14)
        ]
      ]
    ]
    living-tick 0.6
    display
    wait 0.016
  ]
  foreach range 3 [ i ->
    let v item i vals
    let top ifelse-value (v >= 0) [ -1 + item i heights + 1.5 ] [ -1 - item i heights - 1.5 ]
    let ok-val? ifelse-value (i = 2) [ defined-pow? eff-exp a-val ] [ true ]
    ask patch (bar-x i) (round top) [
      set plabel ifelse-value ok-val? [ fmt v ] [ "غير معرّف" ]
      set plabel-color white
    ]
    create-marks 1 [
      setxy (bar-x i) 18
      set shape ifelse-value (i = 0) [ "check" ] [ "x" ]
      set color rgba (item i cols) 255
      set size 0
      set l0 i
    ]
  ]
  foreach range 15 [ f ->
    ask marks with [ shape = "check" or shape = "x" ] [ set size 3.6 * ease-back (f / 14) ]
    living-tick 0.6
    display
    wait 0.016
  ]
  if show-effects? [
    firework (bar-x 0) 18 c-green
    ring-pulse (bar-x 1) 18 1 6 c-neg 14
    ring-pulse (bar-x 2) 18 1 6 c-orange 14
  ]
  idle-frames (frames * 2)
end

;; ---------------------------------------------------------------------
;;  10. BUTTONS + CONTINUOUS IDLE LOOP
;; ---------------------------------------------------------------------
to go-next if screen < 8 [ goto-screen (screen + 1) ] end
to go-prev if screen > 0 [ goto-screen (screen - 1) ] end
to replay-screen goto-screen screen end

to tour-go
  if tour-n < 0 [ set tour-n 0 ]
  goto-screen tour-n
  set tour-n tour-n + 1
  if tour-n > 8 [ set tour-n -1  stop ]
  wait 0.55
end

;; Continuous living loop — attach to a forever button if desired.
;; The model already breathes during waits; this keeps motion when idle.
to keep-alive
  if not busy? and idle-alive? [
    living-tick 1
    display
  ]
end

to play-custom [ nu de ex ]
  if busy? [ stop ]
  set busy? true
  set screen 1
  scene-base
  use-base nu de ex 1 1
  apply-speed
  set quiet? false  set narrate? true
  play-explore
  set busy? false
end

;; =====================================================================
;;  11. v5 — THE ACTOR ENGINE
;;  Small moving objects that live on every screen (orbiters, flowing
;;  light, bouncing balls, falling stars, comets ...).
;; =====================================================================
to make-actor [ knd x y sz col shp ]
  create-actors 1 [
    set last-actor self
    set a-kind knd
    set a-live? false
    set a-ph random 360
    set a-cx x
    set a-cy y
    set a-rad 0
    set a-spd 0
    set a-size sz
    set a-aux 0
    set a-grp grp-now
    set a-id 0
    set shape shp
    set size sz
    set color col
    set heading 0
    setxy x y
  ]
end

;; called by an actor: set its motion numbers and switch it on
to tune [ rad spd aux ]
  set a-rad rad
  set a-spd spd
  set a-aux aux
  set a-live? true
end

to act-live [ f ]
  if not a-live? [ stop ]
  set a-ph a-ph + a-spd * f
  if a-ph > 3600 [ set a-ph a-ph - 3600 ]
  if a-kind = "orbit" [
    setxy (a-cx + a-rad * (sin a-ph)) (a-cy + a-aux * (cos a-ph))
    set size a-size * (1 + 0.25 * (sin (a-ph * 3)))
  ]
  if a-kind = "float" [
    setxy a-cx (a-cy + a-rad * (sin a-ph))
  ]
  if a-kind = "breathe" [
    set size a-size * (1 + a-aux * (sin a-ph))
  ]
  if a-kind = "flow" [
    let fr ((a-ph mod 360) / 360)
    setxy (a-cx + a-rad * fr) a-cy
    set size a-size * (0.5 + 1.2 * (sin (180 * fr)))
  ]
  if a-kind = "sweep" [
    setxy (a-rad * (sin a-ph)) a-cy
  ]
  if a-kind = "twin" [
    if is-turtle? scan-t [ setxy (0 - [xcor] of scan-t) a-cy ]
  ]
  if a-kind = "hopper" [
    let u (0.5 - 0.5 * (cos a-ph))
    setxy (a-cx + a-rad * u) (a-cy + a-aux * (abs (sin (a-ph * 5))))
    set hop-x xcor
  ]
  if a-kind = "coin" [
    let nb ifelse-value ((abs (xcor - hop-x)) < 3) [ 1 ] [ 0 ]
    set size a-size * (1 + 0.08 * (sin a-ph) + 0.22 * nb)
  ]
  if a-kind = "streak" [
    let ny (ycor - a-aux * f)
    if ny < (0 - 19.5) [ set ny 19.5 ]
    setxy a-cx ny
  ]
end

;; one comet at a time crosses the sky on every screen
to comet-step [ f ]
  if (count comets) < 1 and (random-float 100) < (0.6 * f) [
    create-comets 1 [
      set shape "circle"
      setxy -35 (4 + random-float 15)
      set size 0.9
      set color (list 255 235 170 230)
      set cm-vx (0.8 + random-float 0.5)
      set cm-vy (0 - (0.15 + random-float 0.3))
    ]
  ]
  ask comets [
    let nx (xcor + cm-vx * f)
    let ny (ycor + cm-vy * f)
    ifelse nx > 35 or ny < (0 - 18)
      [ die ]
      [ setxy nx ny
        hatch-ghosts 1 [
          set shape "circle"
          set size 0.6
          set life 7
          set life0 7
          set color rgba c-gold 150
        ]
      ]
  ]
end

to-report nav-x [ i ] report -32 + 8 * i end
to-report nav-names
  report [ "المفهوم" "استكشاف" "المقارنة" "القواعد" "الإشارة" "المرآة" "الورقة" "التحدي" "الخلاصة" ]
end

to go-jump
  let i position jump-to nav-names
  if i != false [ goto-screen i ]
end

;; flowing dots along the horizontal axis (screens 4 and 5)
to axis-flow
  foreach range 10 [ i ->
    make-actor "flow" -34 0 0.8 (list 130 160 240 220) "circle"
    ask last-actor [
      set a-ph (36 * i)
      tune 68 1.6 0
    ]
  ]
end

;; =====================================================================
;;  12. SCREEN 4 — SIGN LAB  (negative bases flip the colour)
;; =====================================================================
to-report sign-x [ n ] report -28 + 7 * n end
to-report sign-val [ n ] report sgn-base ^ n end
to-report sign-y [ n ]
  let v (sign-val n)
  let sg ifelse-value (v < 0) [ -1 ] [ 1 ]
  if (abs sgn-base) = 1 [ report sg * 6 ]
  report sg * (1.5 + 10.5 * (ln (1 + (abs v))) / (ln 129))
end
to-report sign-size [ n ]
  report ifelse-value ((abs sgn-base) = 1) [ 2.8 ] [ 1.8 + 0.28 * n ]
end
to-report sign-col-of [ n ]
  report ifelse-value ((sign-val n) < 0) [ c-neg ] [ c-pos ]
end

to-report sign-text [ n ]
  let one (word "(" (num-text sgn-base) ")")
  if n = 0 [ report (word one (exp-text 0) " = 1") ]
  let prod ifelse-value (n <= 4)
    [ reduce [ [a b] -> (word a " × " b) ] (n-values n [ one ]) ]
    [ (word one " × " one " × … × " one) ]
  report (word one (exp-text n) " = " prod " = " (num-text (sign-val n)))
end

to-report sign-note [ n ]
  if n = 0 [ report "لم نضرب شيئاً بعد، فالنتيجة 1 (موجبة)" ]
  report ifelse-value ((sign-val n) < 0)
    [ (word "عدد العوامل السالبة = " n " (فردي) ⟵ النتيجة سالبة (أحمر)") ]
    [ (word "عدد العوامل السالبة = " n " (زوجي) ⟵ النتيجة موجبة (أزرق)") ]
end

to sign-stage
  ask patches with [ pycor = 0 and abs pxcor <= 33 ] [ set pcolor [ 50 62 100 ] ]
  ask patch -35 17 [ set plabel "موجب ↑"  set plabel-color c-pos ]
  ask patch -35 -13 [ set plabel "سالب ↓"  set plabel-color c-neg ]
  ask patch -35 -17 [ set plabel "الأس"  set plabel-color c-dim ]
  foreach range 9 [ n ->
    ask patch (sign-x n) -17 [ set plabel n  set plabel-color [ 120 135 175 ] ]
  ]
  axis-flow
  make-actor "hopper" -28 0 1.8 c-gold "orb"
  ask last-actor [
    set a-ph 0
    set a-cx -28
    set a-cy 0.8
    tune 56 0.9 2.4
  ]
end

to sign-drop [ n ]
  let pn max (list 0 (n - 1))
  let px (sign-x pn)
  let py ifelse-value (n = 0) [ 0 ] [ sign-y pn ]
  let pc ifelse-value (n = 0) [ c-pos ] [ sign-col-of pn ]
  let tx (sign-x n)
  let ty (sign-y n)
  let tc (sign-col-of n)
  let sz (sign-size n)
  set expr-override (sign-text n)
  say (word "الأس " n) (sign-note n)
  set grp-now 1
  make-actor "coin" px py 0 pc "orb"
  set grp-now 0
  let coin last-actor
  ask coin [ set a-size sz ]
  if show-effects? [ ring-pulse px py 1 6 pc 12 ]
  foreach (range 1 (frames + 1)) [ i ->
    let t (i / frames)
    let ez (ease-in-out t)
    ask coin [
      setxy (px + (tx - px) * ez) ((py + (ty - py) * ez) + 3.5 * (sin (180 * t)))
      set size sz * (ease-back t) * (1 + 0.25 * (sin (180 * t)))
      set color mix pc tc ez
    ]
    living-tick 0.7
    display
    wait 0.012
  ]
  ask coin [
    setxy tx ty
    set size sz
    set color tc
    set a-ph random 360
    set a-spd 5
    set a-live? true
  ]
  if n > 0 [
    set grp-now 1
    foreach range 5 [ j ->
      let u ((j + 1) / 6)
      make-actor "dash" (px + (tx - px) * u) (py + (ty - py) * u) 0.45 (list 120 140 190 160) "circle"
    ]
    set grp-now 0
  ]
  ask patch tx -19 [ set plabel (num-text (sign-val n))  set plabel-color tc ]
  if show-effects? [ burst tx ty 6 tc 0.6 ]
  living-wait 0.35
end

to sign-run [ nmax ]
  foreach range (nmax + 1) [ n -> sign-drop n ]
end

to sign-clear
  ask actors with [ a-grp = 1 ] [ set a-live? false ]
  repeat 10 [
    ask actors with [ a-grp = 1 ] [ set size size * 0.72 ]
    living-tick 1
    display
    wait 0.02
  ]
  ask actors with [ a-grp = 1 ] [ die ]
  ask patches with [ pycor = -19 ] [ set plabel "" ]
end

to play-sign
  set narrate? false
  sign-stage
  set sgn-base -1
  set expr-override "(−1)ⁿ : أزرق ↔ أحمر"
  say "عندما تكون القاعدة سالبة تتبدّل الإشارة مع كل ضرب"
      "نبدأ بالقاعدة (−1): كل ضربة جديدة تقلب القرص من أزرق إلى أحمر وبالعكس"
  living-wait 1.4
  sign-run 8
  say "النمط واضح: أس زوجي ⟵ موجب (أزرق)، أس فردي ⟵ سالب (أحمر)"
      "الإشارة تعتمد على عدد العوامل السالبة، وليس على حجم الأس"
  if show-effects? [ firework -26 10 c-gold  firework 26 10 c-pos ]
  living-wait 2.0
  sign-clear
  set sgn-base -2
  set expr-override "(−2)ⁿ : الإشارة تتبدّل والحجم ينمو"
  say "الآن القاعدة (−2): الإشارة تتبدّل لكن الحجم ينمو أيضاً"
      "ارتفاع القرص يمثّل القيمة: فوق المحور موجب وتحته سالب"
  living-wait 1.4
  sign-run 7
  say "(−2)ⁿ يتأرجح بين الموجب والسالب وهو يكبر باستمرار"
      "الأرقام تكبر والإشارة تتبدّل: هذا كل ما تفعله القوة مع القاعدة السالبة"
  if show-effects? [ firework -26 10 c-neg  firework 26 -10 c-pos ]
  living-wait 2.4
end

;; =====================================================================
;;  13. SCREEN 5 — MIRROR  (a^n  and  a^-n  are reflections)
;; =====================================================================
to-report mx [ n ] report 7 * n end
to-report mh [ n ] report 3.3 * n end

to-report mirror-val-text [ n ]
  report ifelse-value (n >= 0) [ (word "" (2 ^ n)) ] [ (word "1/" (2 ^ (0 - n))) ]
end

to-report mirror-expr [ n ]
  if n = 0 [ report "2⁰ = 1" ]
  if n > 0 [ report (word "2" (exp-text n) " = " (2 ^ n)) ]
  report (word "2" (exp-text n) " = 1 ÷ 2" (exp-text (0 - n)) " = 1/" (2 ^ (0 - n)))
end

to mirror-label [ n ]
  ask patch (mx n) -19 [
    set plabel (mirror-val-text n)
    set plabel-color ifelse-value (n > 0) [ c-pos ] [ c-orange ]
  ]
end

to mirror-stage
  ask patches with [ pycor = 0 and abs pxcor <= 32 ] [ set pcolor [ 90 105 150 ] ]
  foreach range 9 [ j ->
    let n (j - 4)
    ask patch (mx n) -17 [ set plabel (word "2" (exp-text n))  set plabel-color [ 120 135 175 ] ]
  ]
  ask patch -35 15 [ set plabel "ينمو ↑"  set plabel-color c-pos ]
  ask patch 22 -13 [ set plabel "يتقلّص ↓"  set plabel-color c-orange ]
  axis-flow
  make-actor "breathe" 0 0 5 (list 255 215 70 200) "ring"
  ask last-actor [ tune 0 4 0.12 ]
  make-actor "sweep" 0 0 2.4 c-gold "orb"
  set scan-t last-actor
  ask scan-t [
    set a-rad 28
    set a-cy 0
    set a-spd 1.1
  ]
  make-actor "twin" 0 0 2.4 c-green "orb"
  set twin-t last-actor
  ask twin-t [
    set a-cy 0
    set a-live? true
  ]
end

to scan-to [ n ]
  let xa [xcor] of scan-t
  let xb (mx n)
  foreach range 14 [ f ->
    let t (ease-in-out ((f + 1) / 14))
    ask scan-t [ setxy (xa + (xb - xa) * t) a-cy ]
    living-tick 0.6
    display
    wait 0.012
  ]
end

to grow-bar [ n ]
  let bx (mx n)
  let target (mh n)
  let col ifelse-value (n > 0) [ c-pos ] [ c-orange ]
  foreach range 16 [ f ->
    let t (ease-out ((f + 1) / 16))
    let h (t * target)
    ask patches with [ abs (pxcor - bx) <= 2 and pycor != 0 ] [
      if (h > 0 and pycor > 0 and pycor <= h) or (h < 0 and pycor < 0 and pycor >= h) [
        set pcolor mix col [ 255 255 255 ] (0.35 * (abs pycor) / 14)
      ]
    ]
    living-tick 0.6
    display
    wait 0.012
  ]
  if show-effects? [ ring-pulse bx target 1 7 col 12 ]
end

to play-mirror
  set narrate? false
  mirror-stage
  set expr-override "2ⁿ  ↔  2⁻ⁿ"
  say "المرآة: الأس الموجب والأس السالب وجهان لعملة واحدة"
      "المحور في الوسط هو 2⁰ = 1 — فوقه ينمو العدد وتحته يتقلّص"
  living-wait 1.4
  ask patch 0 -19 [ set plabel "1"  set plabel-color c-gold ]
  foreach range 4 [ j ->
    let n (j + 1)
    scan-to n
    set expr-override (mirror-expr n)
    say (word "الأس +" n ": نضرب 2 في نفسها " n " مرات") "كل خطوة إلى اليمين تضاعف الارتفاع"
    grow-bar n
    mirror-label n
  ]
  scan-to 0
  living-wait 0.5
  foreach range 4 [ j ->
    let n (0 - (j + 1))
    scan-to n
    set expr-override (mirror-expr n)
    say (word "الأس " n ": المقلوب") "كل خطوة إلى اليسار تقسم الارتفاع على 2 فيتقلّص العدد"
    grow-bar n
    mirror-label n
  ]
  scan-to 0
  living-wait 0.6
  say "الأس الموجب والسالب متقابلان: حاصل ضربهما 1"
      "انظر إلى القرصين: يتحرّكان معاً كصورة في مرآة"
  foreach range 4 [ j ->
    let kk (j + 1)
    scan-to kk
    set expr-override (word "2" (exp-text kk) " × 2" (exp-text (0 - kk)) " = 2" (exp-text 0) " = 1")
    if show-effects? [
      ring-pulse (mx kk) (mh kk) 1 8 c-gold 14
      ring-pulse (mx (0 - kk)) (mh (0 - kk)) 1 8 c-gold 14
    ]
    living-wait 0.7
  ]
  scan-to 0
  ask scan-t [ set a-ph 0  set a-live? true ]
  set expr-override "aⁿ × a⁻ⁿ = 1"
  say "a⁻ⁿ هو مقلوب aⁿ دائماً"
      "القرصان يتبادلان الحركة بلا توقف: لكل قوة موجبة صورة سالبة في المرآة"
  if show-effects? [ firework -22 8 c-orange  firework 22 8 c-pos ]
  living-wait 2.6
end

;; =====================================================================
;;  14. SCREEN 6 — PAPER FOLDING  (exponential growth in the real world)
;; =====================================================================
to-report fold-m [ n ] report 0.0001 * (2 ^ n) end
to-report fold-y [ m ] report -16 + ((log m 10) + 4) * 33 / 12.6 end
to-report fold-reach [ m ] report ceiling ((ln (m / 0.0001)) / (ln 2)) end

to-report len-text [ m ]
  if m < 0.01 [ report (word (precision (m * 1000) 1) " مم") ]
  if m < 1 [ report (word (precision (m * 100) 1) " سم") ]
  if m < 1000 [ report (word (precision m 1) " م") ]
  if m < 1000000 [ report (word (precision (m / 1000) 1) " كم") ]
  report (word (round (m / 1000)) " كم")
end

to-report milestones
  report [
    [ "ورقة (٠٫١ مم)" 0.0001 ]
    [ "عرض إصبع" 0.01 ]
    [ "طول إنسان" 1.7 ]
    [ "برج خليفة" 828 ]
    [ "قمة إيفرست" 8849 ]
    [ "محطة الفضاء" 400000 ]
    [ "القمر" 384400000 ]
  ]
end

to fold-stage
  foreach range (length milestones) [ j ->
    let ms (item j milestones)
    let yy round (fold-y (item 1 ms))
    ask patches with [ pycor = yy and pxcor >= -23 and pxcor <= 22 ] [ set pcolor [ 30 40 70 ] ]
    ask patch -35 yy [ set plabel (item 0 ms)  set plabel-color c-dim ]
  ]
  ask patch 25 12 [ set plabel "عدد الطيّات"  set plabel-color c-dim ]
  ask patch 25 8 [ set plabel "0"  set plabel-color white ]
  ask patch 25 3 [ set plabel "السماكة"  set plabel-color c-dim ]
  ask patch 25 -1 [ set plabel "٠٫١ مم"  set plabel-color c-gold ]
  foreach range 22 [ i ->
    make-actor "streak" (random-float 68 - 34) (random-float 38 - 19) (0.2 + random-float 0.3) (list 150 180 255 140) "circle"
    ask last-actor [
      set a-aux (0.1 + random-float 0.3)
      set a-live? true
    ]
  ]
  make-actor "breathe" 12 16 4.5 (list 200 205 225 255) "orb"
  set moon-t last-actor
  ask moon-t [ tune 0 3 0.05 ]
  make-actor "rocket" 0 (fold-y 0.0001) 3 c-gold "default"
  set rocket-t last-actor
  make-actor "none" 28 15 4 (list 235 235 245 255) "square"
  set paper-t last-actor
end

to fold-hit [ j n ]
  let ms (item j milestones)
  let yy round (fold-y (item 1 ms))
  ask patches with [ pycor = yy and pxcor >= -23 and pxcor <= 22 ] [ set pcolor [ 120 100 40 ] ]
  ask patch -35 yy [ set plabel-color c-gold ]
  say (word "تجاوزنا " (item 0 ms) " بعد " n " طيّة فقط!")
      (word "السماكة الآن " (len-text (fold-m n)))
  if show-effects? [
    ring-pulse 0 (fold-y (fold-m n)) 2 14 c-gold 16
    let fx ifelse-value ((j mod 2) = 0) [ -14 ] [ 14 ]
    firework fx (min (list 16 (fold-y (fold-m n)))) c-gold
  ]
  living-wait 0.7
end

to fold-step [ n ]
  let m1 (fold-m n)
  let ytop (fold-y m1)
  let ybot [ycor] of rocket-t
  set expr-override (word "٠٫١ مم × 2" (exp-text n) " = " (len-text m1))
  ask patch 25 8 [ set plabel n  set plabel-color white ]
  ask patch 25 -1 [ set plabel (len-text m1)  set plabel-color c-gold ]
  foreach range 6 [ f ->
    let t ((f + 1) / 6)
    ask rocket-t [
      setxy 0 (ybot + (ytop - ybot) * (ease-out t))
      hatch-ghosts 1 [
        set shape "circle"
        set size 1.1
        set life 6
        set life0 6
        set color rgba c-gold 150
      ]
    ]
    ask paper-t [ set size 4 * (1 - 0.35 * (sin (180 * t))) ]
    living-tick 0.8
    display
    wait 0.008
  ]
  foreach range (length milestones) [ j ->
    if j > 0 and n = (fold-reach (item 1 (item j milestones))) [ fold-hit j n ]
  ]
end

to play-fold
  set narrate? false
  fold-stage
  set expr-override "كم طيّة نحتاج لنصل إلى القمر؟"
  say "تجربة من الواقع: اطوِ ورقة سماكتها ٠٫١ مم على نفسها"
      "كل طيّة تضاعف السماكة، أي نضرب في 2: السماكة = ٠٫١ مم × 2ⁿ"
  living-wait 1.5
  foreach range 42 [ j -> fold-step (j + 1) ]
  ask rocket-t [
    set a-kind "float"
    set a-cx 0
    set a-cy ycor
    set a-ph 0
    tune 0.35 4 0
  ]
  set expr-override "٠٫١ مم × 2⁴² ≈ ٤٣٩٨٠٥ كم"
  say "ورقة بسماكة ٠٫١ مم تصل إلى القمر بعد ٤٢ طيّة فقط!"
      "هذه قوة النمو الأسّي: 2⁴² ≈ ٤٫٤ تريليون مرّة"
  if show-effects? [
    ring-pulse 0 (ycor-of-rocket) 3 20 c-gold 20
    firework -20 14 c-gold
    firework 20 14 c-pos
  ]
  living-wait 3.0
end

to-report ycor-of-rocket
  report [ycor] of rocket-t
end

;; =====================================================================
;;  15. SCREEN 7 — CHALLENGE  (timed questions with common mistakes)
;; =====================================================================
to-report quiz-data
  report [
    [ "(−2)⁵ = ؟"   "−32"  "−10"  "32"   "خمسة عوامل سالبة: فردي ⟵ النتيجة سالبة"  "(−2)⁵ = −32" ]
    [ "3⁻² = ؟"     "1/9"  "−6"   "9"    "الأس السالب يعني المقلوب: 1 ÷ 3² = 1/9"  "3⁻² = 1/9" ]
    [ "(1/2)⁴ = ؟" "1/16" "2"    "1/8"  "نضرب 1/2 في نفسها 4 مرات = 1/16"  "(1/2)⁴ = 1/16" ]
  ]
end

to quiz-ambient
  let cols (list c-pos c-neg c-gold c-green c-orange [ 190 120 255 ])
  foreach range 6 [ j ->
    make-actor "orbit" 0 1 1.3 (item j cols) "orb"
    ask last-actor [
      set a-ph (60 * j)
      tune 31 0.9 16
    ]
  ]
end

to quiz-round [ rd idx ]
  let ans (item 1 rd)
  let opts shuffle (list (item 1 rd) (item 2 rd) (item 3 rd))
  let ci position ans opts
  let letters [ "أ" "ب" "ج" ]
  let opt-line (word "أ) " (item 0 opts) "      ب) " (item 1 opts) "      ج) " (item 2 opts))
  set expr-override (item 0 rd)
  say (word "السؤال " (idx + 1) " من 3: ما الناتج؟") opt-line
  set grp-now 9
  foreach range 3 [ j ->
    make-actor "float" (-18 + 18 * j) -7 5.6 c-dim "orb"
    ask last-actor [
      set label (word (item j letters) ") " (item j opts))
      set label-color white
      set a-id j
      set a-ph (90 * j)
      tune 0.5 4 0
    ]
  ]
  make-actor "breathe" 0 9 22 (list 255 215 70 200) "ring"
  set ring-t last-actor
  make-actor "breathe" 0 9 5 c-gold "orb"
  ask last-actor [ tune 0 8 0.2 ]
  set grp-now 0
  foreach range 84 [ fr ->
    if (fr mod 28) = 0 [
      say (word "الوقت المتبقي: " (3 - floor (fr / 28))) opt-line
      if show-effects? [ ring-pulse 0 9 3 14 c-gold 14 ]
    ]
    ask ring-t [ set size (22 - 14 * (fr / 83)) ]
    living-tick 1
    display
    wait 0.03
  ]
  say (word "الإجابة الصحيحة: " (item ci letters) ") " ans) (item 4 rd)
  set expr-override (item 5 rd)
  ask actors with [ a-grp = 9 and a-kind = "float" ] [
    ifelse a-id = ci
      [ set color c-green  set size 7.5 ]
      [ set color (list 80 70 90 200)  set size 4 ]
  ]
  set grp-now 9
  foreach range 3 [ j ->
    ifelse j = ci [
      make-actor "breathe" (-18 + 18 * j) -7 4 (list 255 255 255 255) "check"
      ask last-actor [ tune 0 6 0.15 ]
      if show-effects? [
        firework (-18 + 18 * j) -7 c-green
        ring-pulse (-18 + 18 * j) -7 4 14 c-green 16
      ]
    ] [
      make-actor "breathe" (-18 + 18 * j) -7 3 c-neg "x"
      ask last-actor [ tune 0 3 0.08 ]
    ]
  ]
  set grp-now 0
  living-wait 2.6
  ask actors with [ a-grp = 9 ] [ set a-live? false ]
  repeat 10 [
    ask actors with [ a-grp = 9 ] [ set size size * 0.7 ]
    living-tick 1
    display
    wait 0.02
  ]
  ask actors with [ a-grp = 9 ] [ die ]
  set ring-t 0
end

to play-quiz
  set narrate? false
  quiz-ambient
  set expr-override "تحدّي الخلاصة"
  say "تحدّي الخلاصة: هل تستطيع الإجابة قبل انتهاء الوقت؟"
      "ثلاثة أسئلة — انتبه: الخيارات تحوي أخطاء شائعة"
  living-wait 1.8
  foreach range 3 [ j -> quiz-round (item j quiz-data) j ]
  set expr-override "أحسنت!"
  say "انتهى التحدّي — راجع إجاباتك"
      "الأس الموجب ضرب متكرر، والسالب مقلوب، والإشارة تتبع عدد العوامل السالبة"
  if show-effects? [
    repeat 6 [
      firework (random-float 56 - 28) (random-float 20 - 4) (one-of (list c-pos c-neg c-gold c-green))
      living-wait 0.3
    ]
  ]
  living-wait 1.8
end

@#$#@#$#@
GRAPHICS-WINDOW
8
112
665
517
-1
-1
9.0
1
12
1
1
1
0
1
1
1
-36
36
-20
24
0
0
1
ticks
30.0

MONITOR
8
4
665
40
NIL
screen-title
3
1
17

MONITOR
8
44
665
86
NIL
expr-big
3
1
26

MONITOR
8
88
665
108
NIL
expr-line
3
1
12

MONITOR
8
522
665
556
NIL
cap-a
3
1
16

MONITOR
8
560
665
588
NIL
cap-b
3
1
12

TEXTBOX
674
4
840
36
مختبر الأسس
18
105.0
1

TEXTBOX
674
36
840
70
رحلة بصرية حيّة في تسع شاشات — في كل شاشة عناصر تتحرّك باستمرار
9
5.0
1

BUTTON
674
112
754
148
◀ السابق
go-prev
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
760
112
840
148
التالي ▶
go-next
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
674
154
840
190
▶ تشغيل المشهد
replay-screen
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
674
196
840
232
⏵ العرض الكامل
tour-go
T
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
674
238
840
270
♥ نبض الحياة
keep-alive
T
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

CHOOSER
674
280
840
325
السيناريو
scenario
"2⁵" "(2/5)²" "(−3)⁴" "(−2)⁵" "5⁰" "3⁻²" "(−2)⁻³" "(3/2)³" "(1/2)⁴" "(−1)⁷" "6⁶  (تكبير)"
0

CHOOSER
674
332
840
377
السرعة
speed
"هادئ" "عادي" "سريع"
1

SWITCH
674
384
840
417
المؤثرات الحركية
show-effects?
0
1
-1000

TEXTBOX
674
430
840
448
● أزرق = الناتج موجب
11
105.0
1

TEXTBOX
674
448
840
466
● أحمر = الناتج سالب
11
15.0
1

TEXTBOX
674
466
840
484
● ذهبي = مولود جديد
11
45.0
1

TEXTBOX
674
484
840
502
● رمادي = محذوف
11
5.0
1

TEXTBOX
674
512
840
575
k = عدد العملاء الحقيقيين الذين تمثّلهم كل نقطة. نرسم 1500 نقطة كحد أقصى. اضغط «نبض الحياة» ليبقى العالم حيّاً بعد انتهاء المشهد.
9
5.0
1

CHOOSER
8
596
330
641
الانتقال إلى شاشة
jump-to
"المفهوم" "استكشاف" "المقارنة" "القواعد" "الإشارة" "المرآة" "الورقة" "التحدي" "الخلاصة"
0

BUTTON
340
596
665
641
اذهب ◀
go-jump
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
## مختبر الأسس v5 — تسع شاشات حيّة

**الفكرة المركزية:** aⁿ تعني ضرب القاعدة a في نفسها n مرة (وليس a × n).
الأس السالب = المقلوب، الأس صفر = 1، و aᵐ × aⁿ = aᵐ⁺ⁿ.

## الشاشات التسع وما يتحرّك في كل واحدة

0. **المفهوم** — انقسام الحشد ثم دوران سينمائي، نجوم تتلألأ، أقمار صغيرة تدور حول الحلبة.
1. **الاستكشاف** — أجيال تنقسم أو تتلاشى، والنقاط تتنفّس وتدور بعد الانتهاء.
2. **المقارنة** — سباق ثلاثة عدّائين (أسّي / خطي / تربيعي) ثم أعمدة ✓ و ✗.
3. **القواعد** — مرحلتان ثم تجمّع العائلات: aᵐ × aⁿ = aᵐ⁺ⁿ.
4. **الإشارة (جديدة)** — كرة ذهبية ترتدّ على المحور، وأقراص (−1)ⁿ و (−2)ⁿ تقفز وتقلب لونها بين أزرق وأحمر.
5. **المرآة (جديدة)** — أعمدة 2ⁿ فوق المحور و 2⁻ⁿ تحته، وقرصان يتحرّكان كصورة في مرآة، وضوء يجري على المحور.
6. **الورقة (جديدة)** — صاروخ يصعد مع كل طيّة (٠٫١ مم × 2ⁿ) حتى القمر، نجوم تتساقط، ومعالم تُضاء.
7. **التحدّي (جديدة)** — عدّاد دائري يتقلّص، ثلاثة خيارات تطفو، ✓ و ✗ مع ألعاب نارية.
8. **الخلاصة** — بطاقات القواعد الأربع مع ألعاب نارية.

## أدوات التحكّم
السابق / التالي · تشغيل المشهد · العرض الكامل · نبض الحياة · الانتقال المباشر إلى أي شاشة · السيناريو · السرعة · المؤثرات

## قيم مخصّصة
من نافذة الأوامر: `play-custom 3 2 4` لتشغيل الاستكشاف بالقاعدة 3/2 والأس 4.

## ملاحظة تقنية
إذا ظهرت مربعات بدل الأسس العلوية غيّر `use-sup?` إلى `false` في إجراء `init`.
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

x
false
0
Polygon -7500403 true true 270 75 225 30 30 225 75 270
Polygon -7500403 true true 30 75 75 30 270 225 225 270

check
false
0
Polygon -7500403 true true 30 165 75 120 120 165 225 45 270 90 120 255

square
false
0
Rectangle -7500403 true true 30 30 270 270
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
