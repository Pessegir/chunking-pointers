function errDeg = labWheelError(reportedHueDeg, targetHueDeg)
%LABWHEELERROR  Signed angular error on a hue circle, wrapped to [-180, 180].
%
%   errDeg = labWheelError(reportedHueDeg, targetHueDeg)
%
%   Positive means the response was counter-clockwise of the target in CIE
%   a*b*. Chance performance gives a uniform distribution over [-180, 180],
%   i.e. a mean absolute error of 90 deg - the number to compare against.
%
%   Always wrap before averaging. A response 10 deg "below" hue 0 is at 350,
%   and 350 - 0 = 350 would enter a mean as a near-maximal error instead of 10.
%
%   Analyse |error| in degrees, or fit the standard mixture of a von Mises and
%   a uniform component to separate precision from guessing (Zhang & Luck,
%   2008; add a non-target component for swap errors, Bays, Catalao & Husain,
%   2009). Collapsing to "correct within X deg" throws away most of what a
%   continuous report buys you.
%
%   See also LABWHEELHUE, SRGBTOLABHUE.

errDeg = mod(reportedHueDeg - targetHueDeg + 180, 360) - 180;
end
