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

else

    if Orderrand == 0 % The location of the target and the foil | if 0 target at left
        Screen('Drawdots', window, [xCenter - hexRadius*2/5; yCenter], dotSizePix, TargetColor, [], 3);
        Screen('Drawdots', window, [xCenter + hexRadius*2/5; yCenter], dotSizePix, FoilColor, [], 3);
    else
        Screen('Drawdots', window, [xCenter + hexRadius*2/5; yCenter], dotSizePix, TargetColor, [], 3);
        Screen('Drawdots', window, [xCenter - hexRadius*2/5; yCenter], dotSizePix, FoilColor, [], 3);
    end

    respToBeMade = true; % Assigns while loop to true

    [~, startResp] = Screen('Flip', window);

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

% Feedback
if ResponseCheck == 1
    DrawFormattedText(window, P2Feedback_Correct, 'center', 'center', black);
else
    DrawFormattedText(window, P2Feedback_Incorrect, 'center', 'center', black);
end

[~, feedback_Onset] = Screen('Flip', window);
WaitSecs('UntilTime', feedback_Onset + interStimulusInterval - 0.5*ifi);

Screen('FillRect', window, grey);

[~, ITI_onset] = Screen('Flip', window);

while (GetSecs - ITI_onset) < interTrialInterval
    [keyIsDown, ~, keyCode] = KbCheck(-1);

    if keyCode(pauseKey)
        % Pause routine
        DrawFormattedText(window, pauseScreen, 'center', 'center', [255 255 255]);
        Screen('Flip', window);
        WaitSecs(0.3);
        KbStrokeWait;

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
