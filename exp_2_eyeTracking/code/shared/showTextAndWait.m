function showTextAndWait(window, txt, textColor, spaceKey, keyboardIndex, bgColor)
%SHOWTEXTANDWAIT  Draw a centred message and wait for SPACE.
%
%   showTextAndWait(window, txt, textColor, spaceKey, keyboardIndex, bgColor)
%
%   Used for the practice phase's interstitial screens, where each new trial
%   type is introduced before the participant meets it. The wait is deliberate:
%   it lets the experimenter talk the participant through the new thing rather
%   than the screen scrolling past on a timer.
%
%   `\n` in txt is honoured, so callers can write multi-line strings the same
%   way the other instruction text in this experiment does.

if nargin < 6 || isempty(bgColor), bgColor = []; end

if ~isempty(bgColor)
    Screen('FillRect', window, bgColor);
end
% Passed through unchanged: DrawFormattedText interprets a literal \n itself,
% which is how BlockStarts_text and the other instruction strings here work.
DrawFormattedText(window, txt, 'center', 'center', textColor);
Screen('Flip', window);

WaitSecs(0.3);          % swallow a keypress carried over from the last trial
KbReleaseWait(keyboardIndex);

while true
    [keyIsDown, ~, keyCode] = KbCheck(keyboardIndex);
    if keyIsDown && keyCode(spaceKey)
        break
    end
    WaitSecs(0.01);
end
KbReleaseWait(keyboardIndex);
end
