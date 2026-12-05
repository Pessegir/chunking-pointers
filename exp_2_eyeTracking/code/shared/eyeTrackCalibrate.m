function calInfo = eyeTrackCalibrate(eyeTrack)
%EYETRACKCALIBRATE  Run the EyeLink calibration / validation routine, and make
%                   sure it actually happened.
%
%   calInfo = eyeTrackCalibrate(eyeTrack)
%
%   Called before every block. Hands control to the experimenter at the host
%   PC, then puts the tracker back into offline mode and clears the host
%   display before the block starts.
%
%   The output is optional - every existing call site invokes this as a bare
%   statement and keeps working. calInfo has fields:
%       .validated   true if a NEW validation result came back from the tracker
%       .avgDeg      average validation error over the 9 points, NaN if unknown
%       .maxDeg      worst single point, NaN if unknown
%       .accepted    true if the operator chose to continue
%       .message     the tracker's own result string
%
%   WHY THE READ-BACK EXISTS. EyelinkDoTrackerSetup returns as soon as the
%   operator presses the exit/record key, whether or not they calibrated, and
%   this function used to print "calibration complete" unconditionally. On
%   2026-11-12 sbj_64's blocks 4 and 5 ran with no calibration at all - 84
%   trials, and with block 3 that is 126 of 252 trials on one POOR calibration.
%   Nothing in the session said so; the only trace was the absence of a
%   `!CAL CALIBRATION` line in the EDF. The gaze offset in those blocks ran to
%   2.0-2.7 deg against a 1.5 deg AOI radius. See
%   docs/DATA_CHECK_sbj63_sbj64.md.
%
%   With calibrateEveryNBlocks = 1 the drift check never fires at a block
%   boundary (interBlockScreen only runs it when a block SKIPS calibration), so
%   there was no second line of defence either.
%
%   HOW IT CHECKS. Eyelink('CalMessage') returns the text of the last
%   calibration, validation or drift correction. It is read BEFORE and AFTER the
%   setup call: if the string has not changed, nothing new happened, however
%   plausible the old one looks. A stale message that happens to be identical to
%   the new one costs the operator one keypress; a missed skip costs a block.
%
%   The prompt is on the participant's screen, not the console: a console
%   warning behind a fullscreen window is a warning nobody reads.
%
%   A no-op when eye tracking is disabled or failed to initialize, so call sites
%   never need their own `if` guard. Anything unexpected degrades to a console
%   warning and lets the block run - losing a calibration record must never cost
%   a participant.

% Thresholds for *blocking*. Deliberately SR Research's own GOOD band rather
% than the stricter one docs/DATA_QUALITY_LOG.md uses for reporting: stopping a
% live session needs a bar that a normal good calibration clears easily.
MAX_AVG_DEG   = 1.0;
MAX_WORST_DEG = 1.5;
if isfield(eyeTrack, 'calMaxAvgDeg') && ~isempty(eyeTrack.calMaxAvgDeg)
    MAX_AVG_DEG = eyeTrack.calMaxAvgDeg;
end
if isfield(eyeTrack, 'calMaxWorstDeg') && ~isempty(eyeTrack.calMaxWorstDeg)
    MAX_WORST_DEG = eyeTrack.calMaxWorstDeg;
end

calInfo = struct('validated', false, 'avgDeg', NaN, 'maxDeg', NaN, ...
                 'accepted', true, 'message', '');

if ~eyeTrack.enabled || ~eyeTrack.initialized
    return
end

for attempt = 1:10          % bounded, so a stuck key cannot loop forever

    fprintf('Starting eye tracking calibration...\n');

    msgBefore = calMessage();

    EyelinkDoTrackerSetup(eyeTrack.defaults);

    Eyelink('SetOfflineMode');            % idle before host graphics / recording
    Eyelink('Command', 'clear_screen 0'); % clear the host PC display

    msgAfter = calMessage();
    [calInfo.avgDeg, calInfo.maxDeg] = parseErrors(msgAfter);
    calInfo.message = msgAfter;

    % A new result, and one that is a VALIDATION rather than only a calibration
    % or a drift correction. Calibration alone reports no error, so it cannot
    % tell us whether the mapping is any good.
    isNew = ~strcmp(msgBefore, msgAfter) && ~isempty(msgAfter);
    calInfo.validated = isNew && ~isempty(strfind(upper(msgAfter), 'VALIDATION'));

    logResult(eyeTrack, calInfo);

    if calInfo.validated
        fprintf('Validation: %s\n', msgAfter);
    else
        fprintf('NO new validation came back from the tracker.\n');
    end

    [ok, why] = isAcceptable(calInfo, MAX_AVG_DEG, MAX_WORST_DEG);
    if ok
        fprintf('Eye tracking calibration complete.\n');
        return
    end

    % Not acceptable: make the operator choose, on screen.
    choice = askOperator(eyeTrack, why, calInfo);
    if choice == 'c'
        calInfo.accepted = true;
        eyeTrackMessage(eyeTrack, 'CAL_ACCEPTED_DESPITE_WARNING');
        fprintf(['Continuing with this calibration on the operator''s ' ...
                 'confirmation. Logged as CAL_ACCEPTED_DESPITE_WARNING.\n']);
        return
    end
    % 'r' - go round again.
    fprintf('Recalibrating at the operator''s request.\n');
    eyeTrackMessage(eyeTrack, 'CAL_REDO_REQUESTED');
end

fprintf(['eyeTrackCalibrate: giving up after 10 attempts and letting the ' ...
         'block run. Check the tracker.\n']);
end


% ---------------------------------------------------------------------------
function msg = calMessage()
%CALMESSAGE  The tracker's text for the last calibration / validation.
msg = '';
try
    [~, s] = Eyelink('CalMessage');
    if ischar(s)
        msg = strtrim(s);
    end
catch
    % Older toolbox builds may not expose CalMessage. Leaving msg empty makes
    % the check fail safe: the operator is asked to confirm.
end
end


% ---------------------------------------------------------------------------
function [avgDeg, maxDeg] = parseErrors(msg)
%PARSEERRORS  Pull "ERROR 0.91 avg. 1.61 max" out of the result string.
avgDeg = NaN; maxDeg = NaN;
if isempty(msg), return, end
t = regexp(msg, '([\d.]+)\s*avg', 'tokens', 'once');
if ~isempty(t), avgDeg = str2double(t{1}); end
t = regexp(msg, '([\d.]+)\s*max', 'tokens', 'once');
if ~isempty(t), maxDeg = str2double(t{1}); end
end


% ---------------------------------------------------------------------------
function [ok, why] = isAcceptable(calInfo, maxAvg, maxWorst)
ok = false;
if ~calInfo.validated
    why = sprintf(['No validation result came back from the tracker.\n\n' ...
                   'Either the calibration screen was exited without\n' ...
                   'calibrating and validating, or validation was aborted.']);
    return
end
if ~isnan(calInfo.avgDeg) && calInfo.avgDeg > maxAvg
    why = sprintf(['Validation average error is %.2f deg.\n\n' ...
                   'The limit for this experiment is %.2f deg - the items sit\n' ...
                   'at 5 deg with a 1.5 deg scoring radius.'], ...
                   calInfo.avgDeg, maxAvg);
    return
end
if ~isnan(calInfo.maxDeg) && calInfo.maxDeg > maxWorst
    why = sprintf(['Worst validation point is %.2f deg.\n\n' ...
                   'The limit for this experiment is %.2f deg.'], ...
                   calInfo.maxDeg, maxWorst);
    return
end
ok = true; why = '';
end


% ---------------------------------------------------------------------------
function logResult(eyeTrack, calInfo)
%LOGRESULT  Put the outcome in the EDF, so a later session can audit it.
try
    if calInfo.validated
        eyeTrackMessage(eyeTrack, 'CAL_VALIDATED 1');
        if ~isnan(calInfo.avgDeg)
            eyeTrackMessage(eyeTrack, 'CAL_AVG_DEG %.2f', calInfo.avgDeg);
        end
        if ~isnan(calInfo.maxDeg)
            eyeTrackMessage(eyeTrack, 'CAL_MAX_DEG %.2f', calInfo.maxDeg);
        end
    else
        eyeTrackMessage(eyeTrack, 'CAL_VALIDATED 0');
    end
catch
end
end


% ---------------------------------------------------------------------------
function choice = askOperator(eyeTrack, why, calInfo)
%ASKOPERATOR  Full-screen, blocking, two-key prompt. Defaults to recalibrating.
choice = 'r';

win = [];
if isfield(eyeTrack, 'defaults') && isfield(eyeTrack.defaults, 'window')
    win = eyeTrack.defaults.window;
end
bg = 0.5;
if isfield(eyeTrack, 'bgLevel') && ~isempty(eyeTrack.bgLevel)
    bg = eyeTrack.bgLevel;
end

txt = sprintf([ ...
    'CALIBRATION PROBLEM\n\n%s\n\n' ...
    'Tracker said: %s\n\n\n' ...
    'Press  R  to go back and calibrate again   (recommended)\n' ...
    'Press  C  to continue anyway - this will be recorded in the data\n'], ...
    why, blankIfEmpty(calInfo.message));

drawn = false;
try
    if ~isempty(win)
        Screen('FillRect', win, bg);
        DrawFormattedText(win, txt, 'center', 'center', 0);
        Screen('Flip', win);
        drawn = true;
    end
catch
end
if ~drawn
    % No window to draw on: at least make the console version unmissable and
    % still require a decision.
    fprintf('\n**** CALIBRATION PROBLEM ****\n%s\nTracker said: %s\n', ...
            why, blankIfEmpty(calInfo.message));
    fprintf('Press R (recalibrate) or C (continue anyway) ...\n');
end

rKey = KbName('r');
cKey = KbName('c');
try, KbReleaseWait(-1); catch, end
while true
    [~, ~, keyCode] = KbCheck(-1);
    if keyCode(rKey), choice = 'r'; break, end
    if keyCode(cKey), choice = 'c'; break, end
    WaitSecs(0.01);
end
try, KbReleaseWait(-1); catch, end

try
    if ~isempty(win)
        Screen('FillRect', win, bg);
        Screen('Flip', win);
    end
catch
end
end


% ---------------------------------------------------------------------------
function s = blankIfEmpty(s)
if isempty(s), s = '(nothing)'; end
end
