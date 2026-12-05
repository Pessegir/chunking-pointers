%%          7| Drawing | Introduction Page - Texts
% Combine and draw with mixed formatting

% Clear to the task background first - this can follow EyelinkDoTrackerSetup,
% which leaves the window in its own state. See interBlockScreen.
%
% Text is BLACK, like every other instruction screen in the experiment. It was
% white here, which on the isoluminant palette's 0.618 background is a contrast
% ratio of about 2.7:1 - below the 4.5:1 usually asked of body text, and the one
% screen a participant has to read carefully. Black on the same background is
% 7.8:1.
Screen('FillRect', window, grey);

if practiceSession == 1
    DrawFormattedText(window, P2Instruction_practice, 'center', yCenter-400, black);
else
    DrawFormattedText(window, P2Instruction_welcome, 'center', yCenter-400, black);
end
Screen('TextStyle', window, 0); % Reset to normal
DrawFormattedText(window, P2Instruction_text_part1, 'center', 'center', black);
Screen('TextStyle', window, 1); % 1 = bold
DrawFormattedText(window, P2Instruction_boldPart, 'center', yCenter+200, black); % Adjust Y offset as needed
Screen('TextStyle', window, 0); % Reset to normal
DrawFormattedText(window, P2Instruction_text_end, 'center', yCenter+300, black);
Screen('TextStyle', window, 0); % Reset to normal
Screen('Flip', window);

WaitSecs(0.01);

while true
    [keyIsDown, ~, keyCode] = KbCheck(keyboardIndex); % keyCode is a logical array
    if keyIsDown && keyCode(space) % Check if space key is pressed
        break; % Exit loop if space is pressed
    end
    WaitSecs(0.01); % Small pause to reduce CPU usage
end

KbReleaseWait(1); % When you did not provide the devicenumber, it might break

% Remind the participant of the two chunks they learned
textY = yCenter - 400;
DrawFormattedText(window, BlockStarts_text, 'center', textY, black);
drawAllChunks

WaitSecs(1);
while true
    [keyIsDown, ~, keyCode] = KbCheck(keyboardIndex);

    if keyIsDown && keyCode(space)
        break; % Exit loop if space is pressed
    end
end

WaitSecs(0.01);
Screen('FrameOval', window, black, circleRect, lineWidth);

Screen('Flip', window);

WaitSecs(1);
