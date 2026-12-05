# Continuous CIE L\*a\*b\* colour wheel

A self-contained colour wheel for continuous-report working-memory tasks: every
colour sits at the same CIE lightness (L\*) and the same chroma (C\*), so hue is
the only thing that varies and display luminance cannot explain a colour effect.

Extracted from experiment r0013 (Günseli Lab, Sabancı University), where it is
the response wheel and the item palette. Nothing here depends on that study.

```
labHueToSrgb.m          hue angle -> sRGB, with a gamut flag          (plain MATLAB)
srgbToLabHue.m          the inverse: sRGB -> hue angle, for scoring   (plain MATLAB)
makeLabWheel.m          wheel geometry + colours for Psychtoolbox
labWheelHue.m           cursor position -> the hue being pointed at
labWheelError.m         signed angular error, wrapped to +-180
labBackgroundGrey.m     the grey with the same lightness as the wheel
checkLabWheelGamut.m    is this L*, C* safe? how discriminable are the hues?
demoLabWheel.m          runnable 5-trial demo (needs Psychtoolbox)
lab_colour_wheel.py     the same maths in Python, with a PsychoPy sketch
```

## Quick start (MATLAB + Psychtoolbox)

```matlab
addpath('labColourWheel');
Lstar = 65; Cstar = 36;

checkLabWheelGamut(Lstar, Cstar);                  % do this once, before anything else

grey = labBackgroundGrey(Lstar);                   % background at the same lightness
[win, rect] = PsychImaging('OpenWindow', max(Screen('Screens')), grey);
[xc, yc] = RectCenter(rect);

targetHue = rand * 360;                            % the colour to remember
Screen('DrawDots', win, [xc; yc], 80, labHueToSrgb(Lstar, Cstar, targetHue), [], 3);

W = makeLabWheel([xc yc], 150, 'Lstar', Lstar, 'Cstar', Cstar, ...
                 'rotationDeg', rand*360);         % rebuild once per trial
while ~any(buttons)
    [mx, my, buttons] = GetMouse(win);
    hue = labWheelHue(W, mx, my);                  % what they are pointing at
    Screen('DrawLines', win, W.xy, W.widthPx, W.rgb);
    Screen('DrawDots', win, [xc; yc], 80, labHueToSrgb(Lstar, Cstar, hue), [], 3);
    Screen('Flip', win);
end
errDeg = labWheelError(hue, targetHue);            % signed, wrapped to +-180
```

`demoLabWheel` runs exactly this as a 5-trial demo. In Python, `lab_colour_wheel.py`
has the same functions and a PsychoPy sketch in its docstring; run it directly
(`python3 lab_colour_wheel.py`) for a self-test.

## Choosing L\* and C\*

Run `checkLabWheelGamut(Lstar, Cstar)` first. It reports whether any hue falls
outside what sRGB can show, how much residual luminance variation is left, and
how far apart neighbouring hues are in CIE76 units (2.3 is roughly a
just-noticeable difference).

- **L\* = 65, C\* = 36** is what r0013 uses. It is in gamut at every hue, but only
  just: C\* = 36.5 already clips around hue 215°. Higher L\* buys a little more
  chroma; L\* = 70 allows C\* up to 38.
- **Clipping is the failure mode to avoid.** An out-of-gamut colour comes back
  clamped, which moves it off the constant-L\* circle. The wheel then looks fine
  and quietly is not isoluminant any more.
- **More chroma means more discriminable hues**, so take as much as the gamut
  allows at your lightness, and no more.

## Five things worth copying besides the conversion

1. **Rotate the wheel on every trial** (`'rotationDeg', rand*360`). With a fixed
   wheel, a screen position always means the same colour: participants can learn
   positions, prepare a movement during the delay, and the response becomes
   partly motor rather than mnemonic.
2. **Match the background to the palette's lightness** (`labBackgroundGrey`). An
   isoluminant palette on a mismatched background reinstates exactly the
   luminance transient the palette removes — and the background has to be set
   when the window opens, not afterwards.
3. **Score against the hue you drew, not a palette index** (`srgbToLabHue`). In
   the pilot of r0013 the pool was filled in a different order from the stored
   hue list, so every trial was scored against a reference up to 180° away:
   81.5% correct was recorded as 16.6%, which looks like a participant who
   cannot do the task rather than a bug.
4. **Wrap errors before averaging** (`labWheelError`). A response 10° below hue 0
   is at 350; unwrapped it enters the mean as a 350° error.
5. **Build the wheel once per trial, outside the draw loop.** Drawing 180 wedges
   with individual `Screen` calls every frame is slow enough that the cursor
   visibly lags; `makeLabWheel` returns one vector of line segments for a single
   `Screen('DrawLines')` call.

## Caveats

- **"Isoluminant" here means equal CIE lightness computed under the sRGB
  standard**, not a photometer reading of your monitor. If luminance is central
  to your question (pupillometry, for instance), measure the screen.
- The conversion assumes an **sRGB display**. On a calibrated monitor with a
  measured gamma, replace the final encoding step in `labHueToSrgb` with your
  own inverse gamma.
- Analyse the error in degrees. The standard models are a von Mises plus uniform
  mixture for precision and guessing (Zhang & Luck, 2008), extended with a
  non-target component for swap errors (Bays, Catalao & Husain, 2009). Chance is
  a uniform distribution, i.e. a mean absolute error of 90°.

MIT-licensed, no warranty; it is lab code, not a package.
