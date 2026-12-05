%%  Response Screen
Orderrand = DesignMatrix_main(trial, 11); % Randomly select the position of probe (target)

if foilSelection_all 
    ismatch = cellfun(@(x) isequal(x, SecondCueColor), ColorCells, 'UniformOutput', false);
    ismatch = cell2mat(ismatch);
    Targetindices = find(ismatch);
    
    ismatch2 = cellfun(@(x) isequal(x, FirstCueColor), ColorCells, 'UniformOutput', false);
    ismatch2 = cell2mat(ismatch2);
    Targetindices2 = find(ismatch2);
    
    targetIndices = [Targetindices Targetindices2];
    
    while true
        FoilRand = randi(12);
        %if ismember(FoilRand, EncodingColorIndexes) && ~ismember(FoilRand, targetIndices)
        if ~ismember(FoilRand, targetIndices)
           break
        end
    end
    
    FoilColor = ColorCells{FoilRand};
end


if Orderrand == 0 % The location of the target and the foil | if 0 target at left
    Screen('Drawdots', window, [xCenter - hexRadius*2/5; yCenter], dotSizePix, SecondCueColor, [], 3);
    Screen('Drawdots', window, [xCenter + hexRadius*2/5; yCenter], dotSizePix, FoilColor, [], 3);
else
    Screen('Drawdots', window, [xCenter + hexRadius*2/5; yCenter], dotSizePix, SecondCueColor, [], 3);
    Screen('Drawdots', window, [xCenter - hexRadius*2/5; yCenter], dotSizePix, FoilColor, [], 3);    
end

respToBeMade = true; % Assigns while loop to true

%Screen('Flip', window);
[~, startResp] = Screen('Flip', window);

%
% Response Screen | RT
%
%startResp = GetSecs; % Starts the time for response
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

WaitSecs(0.1);

%%

% Feedback
if response == Orderrand
    ResponseCheck = 1;
    DrawFormattedText(window, P2Feedback_Correct, 'center', 'center', black);

else
    ResponseCheck = 0;
    DrawFormattedText(window, P2Feedback_Incorrect, 'center', 'center', black);
end

[~, feedback_Onset] = Screen('Flip', window);
WaitSecs('UntilTime', feedback_Onset + interStimulusInterval - 0.5*ifi);

Screen('FillRect', window, grey);

%Screen('FrameOval', window, black, circleRect, lineWidth);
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
 