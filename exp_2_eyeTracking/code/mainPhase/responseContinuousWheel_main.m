%% Continuous colour wheel response (isoluminant palette only)
%
% A full hue circle at the palette's own L* and C*, so every point on the wheel
% is a physically realisable, isoluminant colour. The participant clicks
% anywhere on the circle, giving a continuous report rather than a 1-of-12
% choice.
%
% Encoding stimuli stay at the 12 fixed hues (the learning phase teaches fixed
% chunks, so their colours cannot drift). Discrete stimuli with continuous
% report is the standard VWM arrangement and is what makes mixture modelling,
% swap-error estimation and regression-to-the-mean testable.
%
% Requires: TargetPoolIdx, secondCorner, paletteHues, paletteLstar, paletteCstar
% Leaves:   response, ResponseCheck, rt, respondedColorIndex,
%           respondedHueDeg, targetHueDeg, hueErrorDeg

targetHueDeg = paletteHues(TargetPoolIdx);

Screen('FillRect', window, grey);
if showHexagon
    Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth);
end

% The wheel is rotated by a random offset every trial so that a given screen
% position carries no information about hue across trials.
wheelRotation = rand * 360;

SetMouse(xCenter, yCenter, window);
ShowCursor();
[curX, curY] = GetMouse(window);

[~, ResponseOnset] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'RESPONSE_ONSET');
eyeTrackMessage(eyeTrack, 'WHEEL_ROTATION %.2f', wheelRotation);
eyeTrackMessage(eyeTrack, 'TARGET_HUE %.2f', targetHueDeg);

nSegments = 180;              % 2 deg of hue per drawn wedge - visually smooth
segArc = 360 / nSegments;

% Precompute the wheel once per trial. Drawing it segment-by-segment inside the
% response loop meant ~900 Screen('DrawLine') calls per frame, which is slow
% enough to feel laggy while the mouse is moving. The wheel does not change
% within a trial - only the cursor does - so build the geometry and colours here
% and blit them with a single vectorised DrawLines call each frame.
wheelXY = zeros(2, 2*nSegments);
wheelRGB = zeros(3, 2*nSegments);
for i = 1:nSegments
    screenAngle = (i - 1) * segArc;
    hue = mod(screenAngle - wheelRotation, 360);
    c = labHueToSrgb(paletteLstar, paletteCstar, hue);

    a1 = deg2rad(screenAngle);
    a2 = deg2rad(screenAngle + segArc);

    wheelXY(:, 2*i-1) = [xCenter + cos(a1)*colorWheelRadius; yCenter + sin(a1)*colorWheelRadius];
    wheelXY(:, 2*i)   = [xCenter + cos(a2)*colorWheelRadius; yCenter + sin(a2)*colorWheelRadius];
    wheelRGB(:, 2*i-1) = c(:);
    wheelRGB(:, 2*i)   = c(:);
end

% Mouse trajectory: one row per redraw, [time-since-onset, x, y, hue-under-cursor].
% Cheap to record and lets you see approach path, hesitation and any wandering
% between candidate colours, not just the endpoint.
mouseTrace = zeros(0, 4);

% Response deadline. The wheel used to wait indefinitely, so a careful
% participant could stretch a block from 7 to 10 minutes - sbj_51's RTs ran to
% 12.6 s, with p90 at 6.7 s. A deadline also gives the participant the pacing
% information that continuousFeedback = 'none' otherwise withholds entirely.
% Set responseDeadline = Inf to restore the old unbounded behaviour.
timedOut = false;
buttons = [];
while ~any(buttons)
    if (GetSecs - ResponseOnset) >= responseDeadline
        timedOut = true;
        break
    end
    [curX, curY, buttons] = GetMouse(window);
    curAngle = GetPolarCoordinates(curX, curY, xCenter, yCenter);

    if showHexagon
        Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth);
    end

    % --- draw the continuous wheel (one call, precomputed above) ---
    Screen('DrawLines', window, wheelXY, 8, wheelRGB);

    % --- preview the currently pointed-at colour ---
    hoveredHue = mod(curAngle - wheelRotation, 360);
    SegmentColor = labHueToSrgb(paletteLstar, paletteCstar, hoveredHue);

    Screen('DrawDots', window, [xCenter; yCenter], dotSizePix, SegmentColor, [], 3);
    Screen('DrawDots', window, [xPosVector(secondCorner); yPosVector(secondCorner)], ...
           dotSizePix, SegmentColor, [], 3);

    [dotX1, dotY1] = polar2xy(curAngle, colorWheelRadius-5,  xCenter, yCenter);
    [dotX2, dotY2] = polar2xy(curAngle, colorWheelRadius+15, xCenter, yCenter);
    Screen('DrawLine', window, [0 0 0], dotX1, dotY1, dotX2, dotY2, lineWidth);

    mouseTrace(end+1, :) = [GetSecs - ResponseOnset, curX, curY, hoveredHue];

    Screen('Flip', window);
end

while any(buttons), [~,~,buttons] = GetMouse(window); end
endResp = GetSecs;
rt = endResp - ResponseOnset;
startResp = ResponseOnset;
HideCursor();

if timedOut
    % No response. rt is set to the deadline rather than NaN on purpose: the
    % analysis uses rt > 0 to mean "this trial ran", and a NaN would make a
    % timed-out trial indistinguishable from one that never happened. The hue
    % fields are NaN, which is what marks it as unanswered.
    rt = responseDeadline;
    respondedHueDeg = NaN;  hueErrorDeg = NaN;  respondedColorIndex = NaN;
    response = NaN;  ResponseCheck = 0;
    eyeTrackMessage(eyeTrack, 'RESPONSE_TIMEOUT');

    % Pacing feedback, which is not accuracy feedback - they are told they were
    % slow, never whether they were right.
    %
    % This ADDS 0.8 s to a timed-out trial, so trial length is not matched on
    % those trials. That is accepted: the trial is already excluded from the
    % response analyses, the notice comes after every gaze and pupil measurement
    % window has closed, and the next trial's ITI baseline still runs its full
    % length afterwards. Timeouts are meant to be rare - watch the rate.
    Screen('FillRect', window, grey);
    DrawFormattedText(window, 'Too slow - please answer a little faster.', ...
        'center', 'center', black);
    Screen('Flip', window);
    WaitSecs(0.8);
    return
end

respondedHueDeg = mod(curAngle - wheelRotation, 360);

% Signed angular error, wrapped to [-180, 180]
hueErrorDeg = mod(respondedHueDeg - targetHueDeg + 180, 360) - 180;

% Nearest pool colour, so the discrete columns stay populated and comparable
% with the 2AFC and 12-segment modes
[~, nearest] = min(abs(mod(paletteHues - respondedHueDeg + 180, 360) - 180));
respondedColorIndex = nearest;

response = respondedHueDeg;

% "Correct" on a continuous report needs an explicit tolerance. Scoring it as
% nearest-of-12 would silently impose +-15 deg, which is far tighter than
% typical colour-VWM precision and would make block accuracy and the practice
% criterion misleading. continuousToleranceDeg makes the window explicit.
ResponseCheck = double(abs(hueErrorDeg) <= continuousToleranceDeg);

eyeTrackMessage(eyeTrack, 'RESPONSE_HUE %.2f', respondedHueDeg);
eyeTrackMessage(eyeTrack, 'HUE_ERROR %.2f', hueErrorDeg);


%% Functions
%
% labHueToSrgb now lives in code/shared/, because experimentalSettings.m has to
% verify the palette against the SAME transform the wheel is drawn with. Two
% copies could drift apart and leave the wheel showing one hue circle while the
% scoring assumed another.

% ----------------------------------------------------------
function [angle, radius] = GetPolarCoordinates(h,v,centerH,centerV)
  hdist   = h-centerH;
  vdist   = v-centerV;
  radius    = sqrt(hdist.*hdist + vdist.*vdist)+eps;
  angle = acos(hdist./radius)./pi*180;
  angle(hdist == 0 & vdist > 0) = 90;
  angle(hdist == 0 & vdist < 0) = 270;
  angle(vdist == 0 & hdist > 0) = 0;
  angle(vdist == 0 & hdist < 0) = 180;
  angle(hdist < 0 & vdist < 0)=360-angle(hdist < 0 & vdist < 0);
  angle(hdist > 0 & vdist < 0)=360-angle(hdist > 0 & vdist < 0);
end

% ----------------------------------------------------------
function [x, y] = polar2xy(angle,radius,centerH,centerV)
  x = round(centerH + radius.*cosd(angle));
  y = round(centerV + radius.*sind(angle));
end
