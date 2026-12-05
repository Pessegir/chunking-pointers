function rgb = labHueToSrgb(Lstar, Cstar, hueDeg)
%LABHUETOSRGB  One hue on the constant-L*, constant-C* circle, as sRGB.
%
%   rgb = labHueToSrgb(Lstar, Cstar, hueDeg)
%
%   hueDeg  scalar or vector of hue angles in degrees
%   rgb     N x 3 sRGB in 0-1, clipped to the gamut
%
%   This used to be a local function inside responseContinuousWheel_main.m.
%   It is shared now because the palette check in experimentalSettings.m must
%   use the SAME transform the response wheel is drawn with - if the two ever
%   diverged, the wheel would show one hue circle and the scoring would assume
%   another. srgbToLabHue() is the inverse.
%
%   Note the clipping: a colour outside the sRGB gamut comes back clipped and is
%   then no longer at the requested L* or C*. Callers that depend on
%   isoluminance must keep C* low enough to stay inside the gamut
%   (tools/generateIsoluminantPalette.m checks this).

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
lin = min(max(lin, 0), 1);

rgb = (lin <= 0.0031308) .* (12.92 * lin) + ...
      (lin >  0.0031308) .* (1.055 * lin.^(1/2.4) - 0.055);
rgb = min(max(rgb, 0), 1);
end
