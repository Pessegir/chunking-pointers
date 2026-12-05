%%  Response Screen
%
% Two response modes, selected by `responseMode` in r0013MainPhase.m:
%   'twoAFC'     - target vs foil, a/d keys (default, as in r0012)
%   'colorWheel' - 12-segment wheel, as in the learning phase
%
% Both modes leave `response`, `ResponseCheck`, `rt` and `respondedColorIndex`
% in the workspace, so the trial loop and the saved data do not depend on mode.

Orderrand = DesignMatrix_main(trial, 12); % Which side the target appears on

% The foil is a pool color that was NOT shown during this trial's encoding.
foilCandidates = setdiff(1:size(ColorPool, 1), EncodingColorIndexes);
FoilPoolIdx = foilCandidates(randi(numel(foilCandidates)));
FoilColor = ColorPool(FoilPoolIdx, :);

if strcmp(responseMode, 'colorWheel')

    responseColorWheel_main

elseif strcmp(responseMode, 'continuousWheel')

    responseContinuousWheel_main

else

    drawHexFrame(window, showHexagon, fixTrial, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);

    probeLeftX  = xCenter - hexRadius*2/5;
    probeRightX = xCenter + hexRadius*2/5;

    if Orderrand == 0 % The location of the target and the foil | if 0 target at left
        Screen('Drawdots', window, [xCenter - hexRadius*2/5; yCenter], dotSizePix, TargetColor, [], 3);
        Screen('Drawdots', window, [xCenter + hexRadius*2/5; yCenter], dotSizePix, FoilColor, [], 3);
    else
        Screen('Drawdots', window, [xCenter + hexRadius*2/5; yCenter], dotSizePix, TargetColor, [], 3);
        Screen('Drawdots', window, [xCenter - hexRadius*2/5; yCenter], dotSizePix, FoilColor, [], 3);
    end

    respToBeMade = true; % Assigns while loop to true

    % PROBE_POS <side> <role> <poolIdx> <x> <y>   side: 0 = left, 1 = right
    if Orderrand == 0
        eyeTrackMessage(eyeTrack, 'PROBE_POS 0 TARGET %d %d %d', TargetPoolIdx, round(probeLeftX), round(yCenter));
        eyeTrackMessage(eyeTrack, 'PROBE_POS 1 FOIL %d %d %d', FoilPoolIdx, round(probeRightX), round(yCenter));
    else
        eyeTrackMessage(eyeTrack, 'PROBE_POS 1 TARGET %d %d %d', TargetPoolIdx, round(probeRightX), round(yCenter));
        eyeTrackMessage(eyeTrack, 'PROBE_POS 0 FOIL %d %d %d', FoilPoolIdx, round(probeLeftX), round(yCenter));
    end

    [~, startResp] = Screen('Flip', window);
    eyeTrackMessage(eyeTrack, 'RESPONSE_ONSET');

    %
    % Response Screen | RT
    %
    while respToBeMade
        [keyIsDown, secs, keyCode] = KbCheck(-1);
        if keyCode(leftKey)
            response = 0;
            respToBeMade = false;
        elseif keyCode(rightKey)
            response = 1;
            respToBeMade = false;
        end
    end

    endResp = GetSecs;
    rt = endResp - startResp;

    ResponseCheck = double(response == Orderrand);

    % Which pool color the participant actually picked
    if ResponseCheck == 1
        respondedColorIndex = TargetPoolIdx;
    else
        respondedColorIndex = FoilPoolIdx;
    end

    WaitSecs(0.1);
end

%%

% Feedback. On continuous-report trials a correct/incorrect judgement is only
% as meaningful as the tolerance behind it, so the mode is selectable. The
% screen is held for the same duration whichever mode is used, so trial length
% and the pupil trace stay comparable.
if strcmp(responseMode, 'continuousWheel')
    switch continuousFeedback
        case 'none'
            % blank hold - nothing drawn, timing preserved
        case 'threshold'
            if ResponseCheck == 1
                DrawFormattedText(window, P2Feedback_Correct, 'center', 'center', black);
            else
                DrawFormattedText(window, P2Feedback_Incorrect, 'center', 'center', black);
            end
        case 'deviation'
            % hueErrorDeg is NaN on a response-deadline timeout, and "Off by NaN"
            % is not something to put in front of a participant.
            if isnan(hueErrorDeg)
                DrawFormattedText(window, 'No response recorded.', 'center', 'center', black);
            else
                DrawFormattedText(window, sprintf('Off by %.0f deg', abs(hueErrorDeg)), ...
                                  'center', 'center', black);
            end
        otherwise
            error('response_and_feedbackScreen_main:continuousFeedback', ...
                  ['continuousFeedback must be ''none'', ''threshold'' or ''deviation'', ' ...
                   'got ''%s''.'], continuousFeedback);
    end
else
    if ResponseCheck == 1
        DrawFormattedText(window, P2Feedback_Correct, 'center', 'center', black);
    else
        DrawFormattedText(window, P2Feedback_Incorrect, 'center', 'center', black);
    end
end

[~, feedback_Onset] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'FEEDBACK_ONSET');
WaitSecs('UntilTime', feedback_Onset + interStimulusInterval - 0.5*ifi);

Screen('FillRect', window, grey);
drawHexFrame(window, showHexagon, fixBaseline, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);

% The ITI doubles as the pupil baseline window for the NEXT trial: it is the
% last stable, stimulus-free period before encoding. It carries the fixation
% frame so gaze is held and pupil foreshortening stays constant.
[~, ITI_onset] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'ITI_ONSET');
eyeTrackMessage(eyeTrack, 'BASELINE_WINDOW_START');

while (GetSecs - ITI_onset) < interTrialInterval
    [keyIsDown, ~, keyCode] = KbCheck(-1);

    if keyCode(pauseKey)
        % Pause routine. Two things are marked in the EDF around it. First, this
        % interval is the NEXT trial's pupil baseline, and a pause replaces the
        % fixation frame with a text screen for an arbitrary length of time, so
        % the baseline has to be re-run rather than averaged over the pause.
        % Second, 'c' here is the only way to recalibrate without waiting for
        % the next block - it does not calibrate now, it asks the trial loop to
        % do it once this trial's recording has been stopped.
        eyeTrackMessage(eyeTrack, 'PAUSE_START');
        DrawFormattedText(window, pauseScreen, 'center', 'center', [255 255 255]);
        Screen('Flip', window);
        WaitSecs(0.3);
        KbReleaseWait(-1);

        while true
            [~, ~, keyCodePause] = KbCheck(-1);
            if keyCodePause(space)
                break
            elseif keyCodePause(recalKey) && ~recalRequested
                recalRequested = true;
                eyeTrackMessage(eyeTrack, 'RECAL_REQUESTED');
                DrawFormattedText(window, ['Recalibration is scheduled for the end of ' ...
                    'this trial.\n\nPress the SPACE key to carry on.'], ...
                    'center', 'center', [255 255 255]);
                Screen('Flip', window);
                WaitSecs(0.3);
                KbReleaseWait(-1);
            end
            WaitSecs(0.01);
        end
        KbReleaseWait(-1);
        eyeTrackMessage(eyeTrack, 'PAUSE_END');

        % Restart the interval from scratch so the next trial still gets a
        % full-length baseline on the fixation frame. The spoiled one stays in
        % the EDF between PAUSE_START and PAUSE_END, bounded by its own
        % ITI_ONSET / BASELINE_WINDOW_START pair, so the analysis can take the
        % last pair before encoding and ignore the rest.
        Screen('FillRect', window, grey);
        drawHexFrame(window, showHexagon, fixBaseline, PolyColor, xPosVector, ...
            yPosVector, PolyLineWidth, black, circleRect, lineWidth);
        [~, ITI_onset] = Screen('Flip', window);
        eyeTrackMessage(eyeTrack, 'ITI_ONSET');
        eyeTrackMessage(eyeTrack, 'BASELINE_WINDOW_START');

    elseif keyCode(ESC)
        % Ask for confirmation
        confirmText = 'Are you sure you want to quit? (Y/N)';
        DrawFormattedText(window, confirmText, 'center', 'center', [255 255 255]);
        Screen('Flip', window);

        KbReleaseWait;  % Wait for key release first (prevents accidental confirm)

        while true
            [~, ~, keyCodeConfirm] = KbCheck(-1);
            if keyCodeConfirm(KbName('y'))
                commandwindow;
                WaitSecs(1);
                sca;
                return
            elseif keyCodeConfirm(KbName('n'))
                break  % Just go back to the main loop
            end
        end
    end
end

%%
