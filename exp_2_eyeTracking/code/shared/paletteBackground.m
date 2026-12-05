function [bgLevel, Lstar] = paletteBackground(colorPalette)
%PALETTEBACKGROUND  Background grey that matches a palette's lightness.
%
%   [bgLevel, Lstar] = paletteBackground(colorPalette)
%
%   bgLevel is an sRGB level in 0-1 to hand to Psychtoolbox as the window
%   background. Lstar is the CIE lightness it corresponds to.
%
%   Why this exists: the isoluminant palette is only useful if the background
%   shares its lightness. If the dots sit at L* = 65 on an L* = 53 background,
%   adding and removing them still changes screen luminance and the pupillometry
%   confound comes back. Both must move together.
%
%     'original'     L* 53.4  -> 0.500 sRGB, exactly Psychtoolbox's white/2,
%                    so r0012 and r0013 look identical.
%     'isoluminant'  L* 65    -> matches the L* = 65 palette.
%
%   This must be called BEFORE the window opens, because Psychtoolbox needs the
%   background colour at OpenWindow time - frames that do not explicitly
%   FillRect are cleared to it.

switch colorPalette
    case 'original'
        Lstar = 53.389;      % PTB's white/2
        bgLevel = 0.5;       % exact, no round-trip drift
        return
    case 'isoluminant'
        Lstar = 65;
    otherwise
        error('paletteBackground:unknown', ...
              'colorPalette must be ''original'' or ''isoluminant'', got ''%s''.', colorPalette);
end

bgLevel = lstar2srgbGrey(Lstar);
end

% -------------------------------------------------------------------------
function g = lstar2srgbGrey(Lstar)
% Neutral grey (a* = b* = 0) at the given CIE lightness, as an sRGB level.
fy = (Lstar + 16) / 116;
if fy^3 > 0.008856
    Y = fy^3;
else
    Y = (fy - 16/116) / 7.787;
end

% Y is already relative luminance for a neutral, so straight to sRGB gamma
if Y <= 0.0031308
    g = 12.92 * Y;
else
    g = 1.055 * Y^(1/2.4) - 0.055;
end
g = min(max(g, 0), 1);
end
