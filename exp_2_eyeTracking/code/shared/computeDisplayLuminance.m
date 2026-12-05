function [screenLum, dotLum] = computeDisplayLuminance(dotColors, dotSizePix, bgColor, screenXpixels, screenYpixels)
%COMPUTEDISPLAYLUMINANCE  Flux-weighted mean luminance of a dot display.
%
%   [screenLum, dotLum] = computeDisplayLuminance(dotColors, dotSizePix, ...
%                                                 bgColor, screenXpixels, screenYpixels)
%
%   dotColors  N x 3 RGB (0-1) of every disc currently on screen, including
%              placeholders. Pass [] for a display with no discs.
%   dotSizePix diameter of a disc in pixels
%   bgColor    background grey as a scalar or 1x3 (0-1)
%
%   Returns:
%     screenLum  area-weighted mean relative luminance of the whole screen.
%                This is the quantity the pupillary light reflex responds to,
%                so it is the right per-trial covariate for the pupillometry.
%     dotLum     N x 1 relative luminance of each individual disc.
%
%   Rec.709 relative luminance is used (0.2126 R + 0.7152 G + 0.0722 B) on the
%   sRGB values as passed to Psychtoolbox. This is a relative measure, not
%   photometric cd/m^2 - it is a covariate, not a calibration. For absolute
%   values the monitor would have to be photometrically characterised.

W = [0.2126, 0.7152, 0.0722];

% sRGB values must be linearised before weighting. Weighting the gamma-encoded
% values gives a perceptual-ish number, not physical luminance, and the pupil
% responds to physical light. This matters: the isoluminant palette looks like
% it spans 0.064 in gamma-encoded units but is identical to 4 decimal places in
% linear luminance, which is the truth.
lin = @(c) (c <= 0.04045) .* (c / 12.92) + (c > 0.04045) .* (((c + 0.055) / 1.055).^2.4);

if isscalar(bgColor)
    bgColor = repmat(bgColor, 1, 3);
end
bgLum = lin(bgColor(:)') * W(:);

if isempty(dotColors)
    dotLum = zeros(0, 1);
    screenLum = bgLum;
    return
end

dotLum = lin(dotColors) * W(:);

dotArea = pi * (dotSizePix/2)^2;
screenArea = screenXpixels * screenYpixels;
nDots = size(dotColors, 1);

coveredArea = nDots * dotArea;
if coveredArea > screenArea
    coveredArea = screenArea;   % degenerate, should never happen
end

screenLum = (bgLum * (screenArea - coveredArea) + sum(dotLum) * dotArea) / screenArea;
end
