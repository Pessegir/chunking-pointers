function results = demoLabWheel(nTrials, Lstar, Cstar)
%DEMOLABWHEEL  Minimal continuous colour-report trial with a CIE L*a*b* wheel.
%
%   results = demoLabWheel            % 5 trials at L* = 65, C* = 36
%   results = demoLabWheel(10, 70, 30)
%
%   One trial: a coloured disc appears, disappears, and after a short delay the
%   wheel comes up. Move the mouse to choose a colour, click to answer. The
%   disc at the centre previews the colour under the cursor. Press ESC to stop.
%
%   results is a table with the target hue, the reported hue, the signed error
%   in degrees and the response time.
%
%   Needs Psychtoolbox-3 and a display. Everything else in this folder is plain
%   MATLAB and runs anywhere.
%
%   This demo calls Screen('Preference', 'SkipSyncTests', 1) so it will run on
%   any machine. REMOVE THAT LINE for a real experiment: it disables the timing
%   checks you want in place when your data depend on frame timing.

if nargin < 1 || isempty(nTrials), nTrials = 5;  end
if nargin < 2 || isempty(Lstar),   Lstar = 65;   end
if nargin < 3 || isempty(Cstar),   Cstar = 36;   end

check = checkLabWheelGamut(Lstar, Cstar, 360, false);
if check.anyClipped
    warning('demoLabWheel:gamut', ...
        'L* = %g, C* = %g clips at %.0f%% of hues; C* <= %g stays in gamut.', ...
        Lstar, Cstar, 100*check.fracClipped, check.maxCstar);
end

PsychDefaultSetup(2);
Screen('Preference', 'SkipSyncTests', 1);        % demo only - see the note above
screenNumber = max(Screen('Screens'));

grey = labBackgroundGrey(Lstar);                 % background matched to the wheel
[win, winRect] = PsychImaging('OpenWindow', screenNumber, grey);
cleanup = onCleanup(@() sca);
Screen('BlendFunction', win, 'GL_SRC_ALPHA', 'GL_ONE_MINUS_SRC_ALPHA');
HideCursor(win);
[xc, yc] = RectCenter(winRect);

radius = round(0.18 * min(winRect(3:4)));        % wheel radius in pixels
discPx = round(0.22 * radius);                   % stimulus disc diameter
escKey = KbName('ESCAPE');

targetHue = nan(nTrials,1); reportHue = nan(nTrials,1);
errDeg = nan(nTrials,1); rt = nan(nTrials,1);

for t = 1:nTrials
    % ---- target
    targetHue(t) = rand * 360;
    Screen('DrawDots', win, [xc; yc], discPx, labHueToSrgb(Lstar, Cstar, targetHue(t)), [], 3);
    Screen('Flip', win);
    WaitSecs(0.5);
    Screen('Flip', win);                          % blank delay
    WaitSecs(0.8);

    % ---- response wheel, rotated afresh so screen position carries no hue
    W = makeLabWheel([xc yc], radius, 'Lstar', Lstar, 'Cstar', Cstar, ...
                     'rotationDeg', rand*360, 'nSegments', 180, 'widthPx', 8);
    SetMouse(xc, yc, win);
    ShowCursor('Arrow', win);
    onset = GetSecs; buttons = 0;
    while ~any(buttons)
        [~, ~, keyCode] = KbCheck;
        if keyCode(escKey), sca; error('demoLabWheel:abort', 'Stopped with ESC.'); end
        [mx, my, buttons] = GetMouse(win);
        hue = labWheelHue(W, mx, my);

        Screen('DrawLines', win, W.xy, W.widthPx, W.rgb);
        Screen('DrawDots', win, [xc; yc], discPx, labHueToSrgb(Lstar, Cstar, hue), [], 3);
        a = deg2rad(mod(atan2d(my - yc, mx - xc), 360));
        Screen('DrawLine', win, [0 0 0], xc + cos(a)*(radius-6), yc + sin(a)*(radius-6), ...
               xc + cos(a)*(radius+16), yc + sin(a)*(radius+16), 3);
        Screen('Flip', win);
    end
    rt(t) = GetSecs - onset;
    reportHue(t) = labWheelHue(W, mx, my);
    errDeg(t) = labWheelError(reportHue(t), targetHue(t));
    while any(buttons), [~, ~, buttons] = GetMouse(win); end
    HideCursor(win);
    Screen('Flip', win); WaitSecs(0.3);
end

sca;
results = table((1:nTrials)', targetHue, reportHue, errDeg, rt, ...
    'VariableNames', {'trial','targetHue','reportedHue','errorDeg','rt'});
fprintf('\n%d trials, mean |error| %.1f deg (chance is 90), median RT %.2f s\n', ...
    nTrials, mean(abs(errDeg)), median(rt));
end
