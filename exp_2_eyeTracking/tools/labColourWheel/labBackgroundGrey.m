function [grey, relLum] = labBackgroundGrey(Lstar)
%LABBACKGROUNDGREY  The neutral grey with the same CIE lightness as the wheel.
%
%   [grey, relLum] = labBackgroundGrey(Lstar)
%
%   grey     1 x 3 sRGB in 0-1, a neutral grey at CIE lightness Lstar
%   relLum   its sRGB relative luminance
%
%   WHY BOTHER. An isoluminant palette on a mismatched background puts the
%   luminance step back where it was taken out: every stimulus onset becomes a
%   light change, which drives the pupil and the eyes far more than the colours
%   do. If the colours sit at L*, the background should too.
%
%   Psychtoolbox needs the background at Screen('OpenWindow') time, so call
%   this before opening the window, not after.
%
%   Example
%     grey = labBackgroundGrey(65);
%     [win, rect] = Screen('OpenWindow', max(Screen('Screens')), grey*255);
%
%   See also LABHUETOSRGB, MAKELABWHEEL.

grey = labHueToSrgb(Lstar, 0, 0);          % C* = 0 is neutral by definition
lin = (grey <= 0.04045) .* (grey / 12.92) + ...
      (grey >  0.04045) .* (((grey + 0.055) / 1.055).^2.4);
relLum = lin * [0.2126; 0.7152; 0.0722];
end
