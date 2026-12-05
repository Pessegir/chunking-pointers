function W = makeLabWheel(centre, radiusPx, varargin)
%MAKELABWHEEL  Geometry and colours for a continuous CIE L*a*b* colour wheel.
%
%   W = makeLabWheel([xCentre yCentre], radiusPx, 'Name', value, ...)
%
%   Options (defaults in brackets)
%     'Lstar'        [65]        CIE lightness of every hue on the wheel
%     'Cstar'        [36]        chroma; keep it inside the gamut
%     'nSegments'    [180]       wedges drawn, i.e. 360/nSegments deg of hue each
%     'rotationDeg'  [0]         wheel rotation; use rand*360 per trial
%     'widthPx'      [8]         thickness of the ring, for Screen('DrawLines')
%
%   Returns a struct with
%     W.xy        2 x 2N endpoints, ready for Screen('DrawLines', win, W.xy, W.widthPx, W.rgb)
%     W.rgb       3 x 2N colours for the same call
%     W.hues      1 x N hue of each segment
%     W.centre, W.radiusPx, W.widthPx, W.Lstar, W.Cstar, W.rotationDeg, W.clipped
%
%   Build it ONCE per trial, outside the response loop. Drawing the ring
%   segment by segment inside the loop is hundreds of Screen calls per frame
%   and the cursor visibly lags; this way each frame is a single DrawLines.
%
%   ROTATE IT EVERY TRIAL. With a fixed wheel, a screen position always means
%   the same colour, so participants can learn positions instead of colours and
%   motor preparation is confounded with the answer. rotationDeg = rand*360.
%
%   SCREEN COORDINATES. Psychtoolbox y grows downward, so a hue angle that is
%   counter-clockwise in CIE a*b* is drawn clockwise on screen. The mapping is
%   hue = mod(screenAngle - rotationDeg, 360), with screenAngle measured from
%   the positive x axis and increasing clockwise - labWheelHue() applies the
%   same convention to the cursor, so the two always agree.
%
%   Example
%     W = makeLabWheel([xc yc], 150, 'rotationDeg', rand*360);
%     Screen('DrawLines', win, W.xy, W.widthPx, W.rgb);
%
%   See also LABWHEELHUE, LABHUETOSRGB, DEMOLABWHEEL.

p = inputParser;
p.addParameter('Lstar', 65, @(v) isnumeric(v) && isscalar(v));
p.addParameter('Cstar', 36, @(v) isnumeric(v) && isscalar(v));
p.addParameter('nSegments', 180, @(v) isnumeric(v) && isscalar(v) && v >= 12);
p.addParameter('rotationDeg', 0, @(v) isnumeric(v) && isscalar(v));
p.addParameter('widthPx', 8, @(v) isnumeric(v) && isscalar(v));
p.parse(varargin{:});
o = p.Results;

n = round(o.nSegments);
arc = 360 / n;

W.centre = centre(:)';
W.radiusPx = radiusPx;
W.widthPx = o.widthPx;
W.Lstar = o.Lstar; W.Cstar = o.Cstar;
W.rotationDeg = o.rotationDeg;
W.nSegments = n;

W.xy  = zeros(2, 2*n);
W.rgb = zeros(3, 2*n);
W.hues = zeros(1, n);
clipped = false(n,1);

for i = 1:n
    screenAngle = (i - 1) * arc;
    hue = mod(screenAngle - o.rotationDeg, 360);
    [c, cl] = labHueToSrgb(o.Lstar, o.Cstar, hue);

    a1 = deg2rad(screenAngle);
    a2 = deg2rad(screenAngle + arc);
    W.xy(:, 2*i-1) = [centre(1) + cos(a1)*radiusPx; centre(2) + sin(a1)*radiusPx];
    W.xy(:, 2*i)   = [centre(1) + cos(a2)*radiusPx; centre(2) + sin(a2)*radiusPx];
    W.rgb(:, 2*i-1) = c(:);
    W.rgb(:, 2*i)   = c(:);
    W.hues(i) = hue;
    clipped(i) = cl;
end

W.clipped = any(clipped);
if W.clipped
    warning('makeLabWheel:gamut', ...
        ['%d of %d hues fall outside the sRGB gamut at L* = %g, C* = %g and were ' ...
         'clipped, so the wheel is no longer isoluminant. Lower C* (see ' ...
         'checkLabWheelGamut).'], sum(clipped), n, o.Lstar, o.Cstar);
end
end
