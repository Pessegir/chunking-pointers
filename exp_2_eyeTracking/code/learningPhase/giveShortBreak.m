% Text is BLACK to match every other screen. It was white, which on the
% isoluminant palette's 0.618 background is ~2.7:1 contrast - see
% drawingIntro_main.m.

% Display initial break message at the top of the screen
textY = yCenter - 300; % Position text 300 pixels above center (adjust as needed)
DrawFormattedText(window, 'You are doing well. Please rest a bit.\n\nYou can continue after 30 seconds.\nAfter 1 minute, the experiment will resume automatically.', 'center', textY, black);
Screen('Flip', window);
WaitSecs(0.01); % Brief pause

% Clear screen with default background color
Screen('FillRect', window, grey); % Using default background

% Draw text at the top
textY = 100; % Position text 100 pixels from top of screen (adjust as needed)
DrawFormattedText(window, 'You are doing well. Please rest a bit.\n\nYou can continue after 30 seconds.\nAfter 1 minute, the experiment will resume automatically.', 'center', textY, black);

drawAllChunks
WaitSecs(1); % Pause for 1 second

% Wait for 30 seconds, experiment will resume automatically after 1 minute
WaitSecs(30); % Changed back to 30 seconds as per the message


% Draw prompt text at the top
textY = yCenter-300; % Keep text at top
DrawFormattedText(window, 'Now you can continue. Please press the spacebar.\n\nIf you do not press it, the experiment will continue automatically in 30 seconds.', 'center', textY, black);

drawAllChunks
WaitSecs(0.01); % Brief pause

% Wait for space key to proceed, or timeout after 30 seconds
startTime = GetSecs;
spacebarPressed = false;

while GetSecs - startTime < 30
    [keyIsDown, ~, keyCode] = KbCheck(-1); % Check for key press
    if keyIsDown && keyCode(KbName('space')) % If space key is pressed
        spacebarPressed = true;
        break; % Exit loop
    end
    WaitSecs(0.01); % Small pause to reduce CPU usage
end

KbReleaseWait; % waits for all keys to be released on all devices

% Display resume message
DrawFormattedText(window, 'Experiment resuming...', 'center', 'center', black);
Screen('Flip', window);
WaitSecs(1); % Brief pause