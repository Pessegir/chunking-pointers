function [hueDeg, screenAngleDeg] = labWheelHue(W, x, y)
%LABWHEELHUE  The hue a cursor position points at on a wheel from makeLabWheel.
%
%   hueDeg = labWheelHue(W, x, y)
%
%   W        struct from makeLabWheel (carries the centre and the rotation)
%   x, y     cursor position in screen pixels, e.g. from GetMouse
%   hueDeg   hue in [0, 360) that the participant is pointing at
%
%   Only the DIRECTION from the centre matters, not the distance, so the
%   participant does not have to land exactly on the ring.
%
%   Use the same function to read the response and to colour the preview patch,
%   so what they see under the cursor is by construction what gets recorded.
%
%   See also MAKELABWHEEL, LABWHEELERROR.

screenAngleDeg = mod(atan2d(y - W.centre(2), x - W.centre(1)), 360);
hueDeg = mod(screenAngleDeg - W.rotationDeg, 360);
end
