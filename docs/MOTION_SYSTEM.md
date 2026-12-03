# Motion system

The app has one motion language. Tokens live in
`frontend/lib/core/theme/app_tokens.dart` (`Motion`), the reusable widgets
live in `frontend/lib/features/shared/widgets/motion.dart`, and every one of
them reads the same gate:

```dart
MotionPrefs.gate(context) // in-app switch OR OS "reduce motion"
```

When the gate is on, motion collapses to an instant change or a short 120 ms
fade. Nothing scales, slides, blurs, staggers or springs.

## Widgets

| Widget | Use | Reference behaviour |
|---|---|---|
| `Reveal` | one-shot fade + rise / drop / zoom / blur, optional scroll trigger | 500 ms, out-expo |
| `RevealFade` | heading sequence (eyebrow → title → subtitle → action) | 520 ms, 18 px rise, 8 px blur |
| `TextReveal` | masked word-by-word headline | words rise out of a clip |
| `PressScale` | buttons, pills, chips, tabs | 0.94 press, spring release, hover lift, focus ring |
| `HoverScale` | lightweight hover-only lift | paint-time scale, no layout change |
| `TiltOnHover` | artwork photos | mouse-only 5° tilt, 1.01 scale |
| `StaggeredItem` | first six result cards | 45 ms apart, 12 px rise, 300 ms each |
| `SlidingNavHighlight` | portal / admin side rails | one shared panel slides between rows in 300 ms |
| `AnimatedResults<T>` | filtered/paginated lists | holds old data, dims after 120 ms, cross-fades in 320 ms, glides height in 300 ms |
| `TabSlideFade` | portal tab body swaps | 1.5% slide + fade, one shared implementation |
| `StepTransition` | registration / auth wizard steps | 400 ms slide + fade |

## Where it is used

- Landing page: promo bar, header, hero copy, hero photo (`TiltOnHover`),
  floating chips, favourites, steps, CTA and footer.
- Customer Discover: heading sequence, craving chips (`PressScale`),
  restaurant grid (`AnimatedResults` + `StaggeredItem` + card `RepaintBoundary`),
  dish cards and restaurant photos (`TiltOnHover`).
- My Orders: heading sequence, status chips, order list
  (`AnimatedResults` + `StaggeredItem`).
- All four portals: animated sidebar/tab selection, `TabSlideFade` body
  swaps, `PressScale` on portal pills and mobile tabs.
- Every `CabagoButton`: hover lift and spring press.
- Auth: word-by-word headings, soft step transitions.

## Deliberate adaptations

- The mock's **cream pill filters** were kept instead of converting them to
  underline tabs. The underline restyle would change the measured layout and
  colour balance the screenshots were matched against. Press, hover and
  keyboard behaviour were upgraded instead.
- The global page transition is `SlideFadePageTransitionsBuilder`: the
  incoming page fades in while sliding 1.5% of its width from the right over
  300 ms, with no scale. Portal tab changes use the matching `TabSlideFade`.
- The app has no multi-link marketing header, so there is no shared sliding
  header indicator to replace. The portal rails use the animated selection
  highlight instead.

## Tests

`frontend/test/motion_test.dart` covers reveal/settle, delays, scroll safety,
word splitting, semantics, reflow, hover scale, reduced motion, press spring,
tilt reset, staggered results and the no-blank/dim/cross-fade behaviour.
