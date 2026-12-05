
% Between-block screen. All blocks are equivalent in r0013 - there are no
% weighted block types - so this only reports the last block and hands over.
%
% ORDER MATTERS, and it changed on 2026-08-21:
%
%     summary of the block that just ended  ->  SPACE
%     calibration (drift check only when the block skips calibration)
%     "press SPACE to start"                ->  SPACE
%
% Calibration used to run FIRST, so the participant saw their previous block's
% score only after sitting through a recalibration. That reads as feedback about
% the wrong thing, and it leaves the experimenter unable to talk about the score
% while it is on screen. The summary now closes the block it describes, and
% calibration opens the block it serves.
%
% The drift check runs only when this block skips calibration - see
% eyeTrackDriftCorrect. With calibrateEveryNBlocks = 1 it never fires, because a
% nine-point validation has just measured the same thing.

eyeTrackMessage(eyeTrack, 'BLOCK_START %d', iBlock);

keyboardIndex = -1;              % -1 = all keyboards

%% 1 | Close the block that just ended
if iBlock > 1
    blockRows = ((iBlock-1)*TrialNum)-(TrialNum-1):((iBlock-1)*TrialNum);
    blockAccuracy = mean(DesignMatrix_main(blockRows, 14));
    blockAccuracy_percent = round(blockAccuracy * 100);

    % On continuous report, mean absolute deviation is the informative summary.
    % Reporting it once per block keeps the participant engaged without giving a
    % per-trial error signal that would teach the response mapping.
    if strcmp(responseMode, 'continuousWheel')
        meanAbsDev = mean(abs(blockHueErrors));
        BlockInterval_text = sprintf([...
            '\n\n\n\nEnd of Block %d.\n\n' ...
            'Your average error in this block was: %d degrees\n\n' ...
            'Remaining blocks: %d\n\n' ...
            'Press the SPACE key to continue.'], ...
            (iBlock-1), round(meanAbsDev), Blocks - (iBlock-1));
    else
        BlockInterval_text = sprintf([...
            '\n\n\n\nEnd of Block %d.\n\n' ...
            'Your accuracy in this block was: %d%%\n\n' ...
            'Remaining blocks: %d\n\n' ...
            'Press the SPACE key to continue.'], ...
            (iBlock-1), blockAccuracy_percent, Blocks - (iBlock-1));
    end

    Screen('FillRect', window, grey);
    textY = yCenter - 400;
    DrawFormattedText(window, BlockInterval_text, 'center', textY, black);
    drawAllChunks;   % remind them of the two learned chunks

    while true
        [keyIsDown, ~, keyCode] = KbCheck(keyboardIndex);
        if keyIsDown && keyCode(space), break; end
        WaitSecs(0.01);
    end
    WaitSecs(0.5);
    KbReleaseWait(1);
end

%% 2 | Set the tracker up for the block about to start
calibratedNow = mod(iBlock - 1, calibrateEveryNBlocks) == 0;
if calibratedNow
    eyeTrackCalibrate(eyeTrack)
end
if ~calibratedNow && isfield(eyeTrack, 'driftCorrect') && eyeTrack.driftCorrect
    eyeTrackDriftCorrect(eyeTrack, xCenter, yCenter)
end

% EyelinkDoTrackerSetup draws its own graphics into this window and hands it
% back in whatever state it likes, so clear to the TASK background before
% anything is drawn on top.
Screen('FillRect', window, grey);

%% 3 | Hand over to the block
WaitSecs(0.5);
KbReleaseWait(1);

DrawFormattedText(window, BlockStarts_text, 'center', 'center', black);
Screen('Flip', window);

WaitSecs(0.3);
while true
    [keyIsDown, ~, keyCode] = KbCheck(keyboardIndex);
    if keyCode(ESC)
        ShowCursor;
        sca;
        return
    elseif keyIsDown && keyCode(space)
        break;
    end
end

WaitSecs(0.5);

Screen('FrameOval', window, black, circleRect, lineWidth);
Screen('Flip', window);
WaitSecs(1);
