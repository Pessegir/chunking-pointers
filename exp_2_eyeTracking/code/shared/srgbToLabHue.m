function hueDeg = srgbToLabHue(rgb)
%SRGBTOLABHUE  CIE L*a*b* hue angle of an sRGB colour, in degrees.
%
%   hueDeg = srgbToLabHue(rgb)
%
%   rgb     N x 3 sRGB in 0-1, as passed to Psychtoolbox
%   hueDeg  N x 1 hue angle in [0, 360)
%
%   The exact inverse of labHueToSrgb() in responseContinuousWheel_main.m: same
%   D65 white point, same matrices. A colour built as
%   labHueToSrgb(L, C, h) returns h from this function.
%
%   WHY THIS EXISTS. The continuous response wheel scores angular error against
%   the hue of the probed colour. Looking that hue up by pool index is only
%   correct if the stored hue vector happens to be ordered the same way the pool
%   is built, and in pilot sbj_88 it was not: experimentalSettings.m fills the
%   pool with an INTERLEAVED read of the palette cells while the palette file
%   stores hues linearly, so pool index i carried a hue up to 180 deg away from
%   paletteHues(i). Every trial was scored against the wrong reference and the
%   participant's 81.5% came out as 16.6%, which is exactly chance and therefore
%   looks like a participant who could not do the task rather than a bug.
%
%   Measuring the hue from the colour itself removes the whole class of error:
%   there is no index to get wrong. Both phases now derive paletteHues this way.

if isempty(rgb)
    hueDeg = zeros(0,1);
    return
end

if size(rgb, 2) ~= 3
    error('srgbToLabHue:shape', 'rgb must be N x 3, got %s.', mat2str(size(rgb)));
end
if any(rgb(:) < -1e-6) || any(rgb(:) > 1 + 1e-6)
    error('srgbToLabHue:range', 'rgb must be in 0-1 (got min %g, max %g).', ...
          min(rgb(:)), max(rgb(:)));
end
rgb = min(max(rgb, 0), 1);

% sRGB -> linear light. Gamma-encoded values are not physical light.
lin = (rgb <= 0.04045) .* (rgb / 12.92) + ...
      (rgb >  0.04045) .* (((rgb + 0.055) / 1.055).^2.4);

% linear sRGB -> CIE XYZ (D65)
M = [0.4124564, 0.3575761, 0.1804375; ...
     0.2126729, 0.7151522, 0.0721750; ...
     0.0193339, 0.1191920, 0.9503041];
xyz = lin * M';

white = [0.95047, 1.00000, 1.08883];   % D65
t = xyz ./ white;
f = (t >  0.008856) .* (t.^(1/3)) + ...
    (t <= 0.008856) .* (7.787 * t + 16/116);

aStar = 500 * (f(:,1) - f(:,2));
bStar = 200 * (f(:,2) - f(:,3));

hueDeg = mod(atan2d(bStar, aStar), 360);
end
