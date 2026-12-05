function hueDeg = srgbToLabHue(rgb)
%SRGBTOLABHUE  CIE L*a*b* hue angle of an sRGB colour, in degrees.
%
%   hueDeg = srgbToLabHue(rgb)
%
%   rgb     N x 3 sRGB in 0-1, as passed to Psychtoolbox
%   hueDeg  N x 1 hue angle in [0, 360)
%
%   The exact inverse of labHueToSrgb(): same D65 white point, same matrices,
%   so labHueToSrgb(L, C, h) comes back as h.
%
%   USE IT FOR SCORING. Measure the target's hue from the RGB you actually drew
%   rather than looking it up by an index into a palette table. In the study
%   this came from, pool index i did not carry palette hue i - the pool was
%   filled by an interleaved read - so every trial was scored against a
%   reference up to 180 deg away and 81.5% correct was recorded as 16.6%, which
%   looks like a participant who cannot do the task rather than a bug.
%
%   See also LABHUETOSRGB, LABWHEELERROR.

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
