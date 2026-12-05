
% Between-block screen. All blocks are equivalent in r0013 - there are no
% weighted block types - so this only reports accuracy and waits for SPACE.

if iBlock > 1

    blockAccuracy = mean(DesignMatrix_main(((iBlock-1)*TrialNum)-(TrialNum-1):((iBlock-1)*TrialNum), 14));
    blockAccuracy_percent = round(blockAccuracy * 100); % Convert to percentage and round

    BlockInterval_text = sprintf([...
        '\n\n\n\nEnd of Block %d.\n\n' ...
        'Your accuracy in this block was: %d%%\n\n' ...
        'Remaining blocks: %d\n\n' ...
        'Press the SPACE key to continue.'], ...
        (iBlock-1), blockAccuracy_percent, Blocks - (iBlock-1));

    textY = yCenter - 400;
    DrawFormattedText(window, BlockInterval_text, 'center', textY, black);
    drawAllChunks;   % remind them of the two learned chunks

    keyboardIndex = -1; % default -1 (all keyboards)
    keyboardIndices = GetKeyboardIndices;
    % Wait for space key to proceed
    while true
        [keyIsDown, ~, keyCode] = KbCheck(keyboardIndex); % keyCode is a logical array
        if keyIsDown && keyCode(space) % Check if space key is pressed
            break; % Exit loop if space is pressed
        end
        WaitSecs(0.01); % Small pause to reduce CPU usage
    end

    WaitSecs(0.5);
    KbReleaseWait(1); % When you did not provide the devicenumber, it might break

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
            break; % Exit loop if space is pressed
        end
    end

    WaitSecs(0.5);

elseif iBlock == 1
    WaitSecs(0.5);
    KbReleaseWait(1); % When you did not provide the devicenumber, it might break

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
            break; % Exit loop if space is pressed
        end
    end
    Screen('FrameOval', window, black, circleRect, lineWidth); % Draw an outlined circle
    Screen('Flip', window); % Update screen with the drawn shape

    WaitSecs(1); % Pause for 1 second

end

    %%
