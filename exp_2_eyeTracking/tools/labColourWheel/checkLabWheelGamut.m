function out = checkLabWheelGamut(Lstar, Cstar, nHues, verbose)
%CHECKLABWHEELGAMUT  Does a given L*, C* stay inside the sRGB gamut?
%
%   out = checkLabWheelGamut(Lstar, Cstar)
%   out = checkLabWheelGamut(Lstar, Cstar, nHues, verbose)
%
%   Run this before committing to a pair. Colours outside the gamut come back
%   clipped, and a clipped colour is no longer at the L* you asked for - which
%   silently removes the isoluminance the design depends on.
%
%   out.anyClipped     true if any hue falls outside the gamut
%   out.fracClipped    proportion of hues clipped
%   out.relLum         sRGB relative luminance of each hue (after clipping)
%   out.relLumRange    max - min of that, the residual luminance variation
%   out.minPairDeltaE  smallest CIE76 distance between two hues: how
%                      discriminable neighbouring colours are (2.3 is the
%                      classic just-noticeable difference)
%   out.maxCstar       largest C* that stays in gamut at this L*, to 0.5 units
%
%   Example (the r0013 setting)
%     checkLabWheelGamut(65, 36);
%
%   NOTE. "Isoluminant" here means equal CIE lightness, computed from the sRGB
%   standard. It is not a photometer reading of your monitor. If the pupil or
%   luminance is central to your question, measure the actual screen.
%
%   See also LABHUETOSRGB, MAKELABWHEEL.

if nargin < 3 || isempty(nHues),   nHues = 360;  end
if nargin < 4 || isempty(verbose), verbose = true; end

hues = (0:nHues-1)' * (360/nHues);
[rgb, clipped] = labHueToSrgb(Lstar, Cstar, hues);

lin = (rgb <= 0.04045) .* (rgb / 12.92) + ...
      (rgb >  0.04045) .* (((rgb + 0.055) / 1.055).^2.4);
relLum = lin * [0.2126; 0.7152; 0.0722];

out.Lstar = Lstar; out.Cstar = Cstar;
out.hues = hues; out.rgb = rgb;
out.anyClipped = any(clipped);
out.fracClipped = mean(clipped);
out.relLum = relLum;
out.relLumRange = max(relLum) - min(relLum);

% CIE76 between hues on the circle: L* is constant, so it is the a*b* distance
ab = Cstar * [cosd(hues), sind(hues)];
d = pdistLocal(ab);
out.minPairDeltaE = min(d);
out.neighbourDeltaE = 2 * Cstar * abs(sind(180/nHues));

% largest in-gamut chroma at this lightness
out.maxCstar = 0;
for c = 0.5:0.5:150
    [~, cl] = labHueToSrgb(Lstar, c, (0:5:355)');
    if any(cl), break; end
    out.maxCstar = c;
end

if verbose
    fprintf('\nCIE L*a*b* wheel at L* = %g, C* = %g (%d hues)\n', Lstar, Cstar, nHues);
    if out.anyClipped
        fprintf('  OUT OF GAMUT: %.0f%% of hues clipped - lower C* to %g or less.\n', ...
            100*out.fracClipped, out.maxCstar);
    else
        fprintf('  in gamut at every hue (headroom: C* up to %g)\n', out.maxCstar);
    end
    fprintf('  relative luminance %.3f to %.3f, range %.4f\n', ...
        min(relLum), max(relLum), out.relLumRange);
    fprintf('  neighbouring hues %.1f deg apart differ by dE76 = %.1f (JND is ~2.3)\n', ...
        360/nHues, out.neighbourDeltaE);
end
end

function d = pdistLocal(X)
n = size(X,1);
d = inf;
for i = 1:n-1
    dd = sqrt(sum((X(i+1:end,:) - X(i,:)).^2, 2));
    d = min(d, min(dd));
end
end
