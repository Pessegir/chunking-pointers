function [rgb, clipped] = labHueToSrgb(Lstar, Cstar, hueDeg)
%LABHUETOSRGB  Hues on a constant-L*, constant-C* circle in CIE L*a*b*, as sRGB.
%
%   rgb            = labHueToSrgb(Lstar, Cstar, hueDeg)
%   [rgb, clipped] = labHueToSrgb(Lstar, Cstar, hueDeg)
%
%   Lstar    CIE lightness, 0-100. Fixed for every hue, which is the point: all
%            colours then have the same CIE lightness.
%   Cstar    chroma (saturation) in L*a*b* units. Higher is more colourful and
%            more likely to fall outside what the monitor can show.
%   hueDeg   scalar or vector of hue angles, degrees. 0 = +a* (pinkish red),
%            90 = +b* (yellow-green), and so on counter-clockwise in a*b*.
%
%   rgb      N x 3 sRGB in 0-1, ready for Psychtoolbox.
%   clipped  N x 1 logical, true where the requested colour fell outside the
%            sRGB gamut and had to be clipped.
%
%   CLIPPING MATTERS. A clipped colour is no longer at the L* and C* you asked
%   for, so it is no longer isoluminant with its neighbours. Keep C* low enough
%   that nothing clips - checkLabWheelGamut() reports this for a given pair, and
%   L* = 65, C* = 36 is one safe combination (used in r0013).
%
%   The transform assumes an sRGB display (the usual assumption for a modern
%   LCD running at its native gamma). On a calibrated monitor with a measured
%   gamma, replace the final encoding step with your own inverse gamma.
%
%   See also SRGBTOLABHUE, MAKELABWHEEL, CHECKLABWHEELGAMUT.

hueDeg = hueDeg(:);
n = numel(hueDeg);

lab = [repmat(Lstar, n, 1), Cstar * cosd(hueDeg), Cstar * sind(hueDeg)];

white = [0.95047, 1.00000, 1.08883];   % D65

fy = (lab(:,1) + 16) / 116;
fx = fy + lab(:,2) / 500;
fz = fy - lab(:,3) / 200;

finv = @(t) (t.^3 > 0.008856) .* (t.^3) + ...
            (t.^3 <= 0.008856) .* ((t - 16/116) / 7.787);

xyz = [finv(fx) * white(1), finv(fy) * white(2), finv(fz) * white(3)];

M = [ 3.2404542, -1.5371385, -0.4985314; ...
     -0.9692660,  1.8760108,  0.0415560; ...
      0.0556434, -0.2040259,  1.0572252];
lin = xyz * M';

clipped = any(lin < -1e-6 | lin > 1 + 1e-6, 2);
lin = min(max(lin, 0), 1);

rgb = (lin <= 0.0031308) .* (12.92 * lin) + ...
      (lin >  0.0031308) .* (1.055 * lin.^(1/2.4) - 0.055);
rgb = min(max(rgb, 0), 1);
end
