"""Continuous CIE L*a*b* colour wheel: colours, scoring, and a PsychoPy sketch.

Same maths as the MATLAB files beside this one (D65 white point, sRGB), so the
two produce identical colours. No dependencies beyond numpy.

    from lab_colour_wheel import lab_hue_to_srgb, wheel_colours, wheel_error

    rgb = lab_hue_to_srgb(65, 36, 137.0)         # one hue, sRGB 0-1
    hues, rgbs = wheel_colours(180, 65, 36, rotation_deg=73.4)
    err = wheel_error(reported_hue, target_hue)  # signed, wrapped to +-180

PsychoPy sketch (one ring of coloured wedges, rotated per trial):

    from psychopy import visual, event
    import numpy as np
    from lab_colour_wheel import *

    L, C, n, radius = 65, 36, 180, 300
    win = visual.Window(color=background_grey(L), colorSpace='rgb1', units='pix')
    hues, rgbs = wheel_colours(n, L, C, rotation_deg=np.random.rand()*360)
    ring = [visual.Pie(win, radius=radius, start=i*360/n, end=(i+1)*360/n,
                       fillColor=rgbs[i], colorSpace='rgb1', edges=8) for i in range(n)]
    hole = visual.Circle(win, radius=radius*0.9, fillColor=background_grey(L),
                         colorSpace='rgb1')   # draw after the wedges to leave a ring

    mouse = event.Mouse(win=win)
    while not mouse.getPressed()[0]:
        for w in ring: w.draw()
        hole.draw(); win.flip()
    x, y = mouse.getPos()
    reported = hue_at(x, y, rotation_deg=rotation, centre=(0, 0))

PsychoPy's y axis points UP, unlike Psychtoolbox, so pass flip_y=False there
and flip_y=True (the default) for Psychtoolbox pixel coordinates.
"""

from __future__ import annotations
import numpy as np

_WHITE = np.array([0.95047, 1.00000, 1.08883])          # D65
_XYZ_TO_RGB = np.array([[ 3.2404542, -1.5371385, -0.4985314],
                        [-0.9692660,  1.8760108,  0.0415560],
                        [ 0.0556434, -0.2040259,  1.0572252]])
_RGB_TO_XYZ = np.array([[0.4124564, 0.3575761, 0.1804375],
                        [0.2126729, 0.7151522, 0.0721750],
                        [0.0193339, 0.1191920, 0.9503041]])


def lab_hue_to_srgb(lstar: float, cstar: float, hue_deg, return_clipped: bool = False):
    """Hues on the constant-L*, constant-C* circle as sRGB in 0-1.

    Clipped colours are no longer at the requested L*, so they are no longer
    isoluminant: keep C* inside the gamut (see max_in_gamut_chroma).
    """
    hue = np.atleast_1d(np.asarray(hue_deg, dtype=float))
    rad = np.radians(hue)
    lab = np.stack([np.full(hue.shape, float(lstar)),
                    cstar * np.cos(rad), cstar * np.sin(rad)], axis=-1)

    fy = (lab[..., 0] + 16) / 116
    fx = fy + lab[..., 1] / 500
    fz = fy - lab[..., 2] / 200

    def finv(t):
        t3 = t ** 3
        return np.where(t3 > 0.008856, t3, (t - 16 / 116) / 7.787)

    xyz = np.stack([finv(fx) * _WHITE[0], finv(fy) * _WHITE[1], finv(fz) * _WHITE[2]], axis=-1)
    lin = xyz @ _XYZ_TO_RGB.T
    clipped = np.any((lin < -1e-6) | (lin > 1 + 1e-6), axis=-1)
    lin = np.clip(lin, 0, 1)
    srgb = np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * lin ** (1 / 2.4) - 0.055)
    srgb = np.clip(srgb, 0, 1)
    srgb = srgb[0] if np.isscalar(hue_deg) or np.ndim(hue_deg) == 0 else srgb
    return (srgb, clipped) if return_clipped else srgb


def srgb_to_lab_hue(rgb) -> np.ndarray:
    """Hue angle in [0, 360) of an sRGB colour: the inverse of lab_hue_to_srgb.

    Score responses against the hue measured from the colour you actually drew,
    never against a palette index.
    """
    rgb = np.clip(np.atleast_2d(np.asarray(rgb, dtype=float)), 0, 1)
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    xyz = lin @ _RGB_TO_XYZ.T / _WHITE
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    a = 500 * (f[:, 0] - f[:, 1])
    b = 200 * (f[:, 1] - f[:, 2])
    return np.degrees(np.arctan2(b, a)) % 360


def wheel_colours(n_segments: int, lstar: float = 65, cstar: float = 36,
                  rotation_deg: float = 0.0):
    """Hues and sRGB colours of a wheel in n_segments wedges.

    Rotate the wheel on every trial (rotation_deg = random.random()*360) so a
    screen position never means a fixed colour.
    """
    screen_angle = np.arange(n_segments) * (360.0 / n_segments)
    hues = (screen_angle - rotation_deg) % 360
    return hues, lab_hue_to_srgb(lstar, cstar, hues)


def hue_at(x: float, y: float, rotation_deg: float = 0.0, centre=(0.0, 0.0),
           flip_y: bool = True) -> float:
    """Hue the cursor points at. flip_y=True for screen pixels (y down)."""
    dx = x - centre[0]
    dy = (y - centre[1]) if flip_y else -(y - centre[1])
    return (np.degrees(np.arctan2(dy, dx)) - rotation_deg) % 360


def wheel_error(reported_hue_deg, target_hue_deg):
    """Signed angular error wrapped to [-180, 180]. Chance mean |error| is 90."""
    return (np.asarray(reported_hue_deg) - np.asarray(target_hue_deg) + 180) % 360 - 180


def background_grey(lstar: float = 65):
    """Neutral grey at the same CIE lightness as the wheel - use it as the background."""
    return lab_hue_to_srgb(lstar, 0.0, 0.0)


def max_in_gamut_chroma(lstar: float = 65, step: float = 0.5) -> float:
    """Largest C* whose whole hue circle stays inside the sRGB gamut at this L*."""
    hues = np.arange(0, 360, 5.0)
    best = 0.0
    c = step
    while c <= 150:
        _, clipped = lab_hue_to_srgb(lstar, c, hues, return_clipped=True)
        if np.any(clipped):
            break
        best, c = c, c + step
    return best


if __name__ == '__main__':
    for L, C in [(65, 36), (70, 30), (60, 38)]:
        rgb = lab_hue_to_srgb(L, C, np.arange(0, 360, 30))
        back = srgb_to_lab_hue(rgb)
        print(f'L*={L} C*={C}: max in-gamut C* = {max_in_gamut_chroma(L):.1f}, '
              f'hue round-trip error = {np.abs(wheel_error(back, np.arange(0, 360, 30))).max():.2e} deg')
