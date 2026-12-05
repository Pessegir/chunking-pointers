
if iBlock > 1

    blockAccuracy = mean(DesignMatrix_main(((iBlock-1)*TrialNum)-(TrialNum-1):((iBlock-1)*TrialNum), 13));
    blockAccuracy_percent = round(blockAccuracy * 100); % Convert to percentage and round
    
    BlockInterval_text = sprintf([...
        '\n\n\n\nEnd of Block %d.\n\n' ...
        'Your accuracy in this block was: %d%%\n\n' ...
        'Remaining blocks: %d\n\n' ...
        'Press the SPACE key to continue.'...
        '\n\n\n Attention: Please read the instruction on the next screen carefully!'], ...
        (iBlock-1), blockAccuracy_percent, Blocks - (iBlock-1));
    
    
    textY = yCenter - 400;
    DrawFormattedText(window, BlockInterval_text, 'center', textY, black);
    drawAllChunks;   
     
    keyboardIndex = -1; % default -1 (all keyboards); For external keyboars, check GetKeyboardIndices then assign a values from that array 
    keyboardIndices = GetKeyboardIndices;   % This is not working properly I think, instead I  use manuel assignment of keyboards.    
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
    if iBlock == 5 
        Attention_text = '\n\n\n Attention: \n\nBlock Type Changed!\n\nPlease read the instruction on the next screen carefully!\n\nPress space to continue';
        Screen('TextSize', window, 45); 
        DrawFormattedText(window, Attention_text, 'center', 'center', black);
        Screen('TextSize', window, 32); % Reset to normal
        Screen('Flip', window);
        WaitSecs(2);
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
    end
    if DesignMatrix_main(trial+1, 16) == 1
        DrawFormattedText(window, BlockStarts_betweenWeighted, 'center', 'center', black);
    elseif DesignMatrix_main(trial+1, 16) == 2
        DrawFormattedText(window, BlockStarts_withinWeighted, 'center', 'center', black);
    else
        DrawFormattedText(window, BlockStarts_text, 'center', 'center', black);
    end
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

    if DesignMatrix_main(iBlock*TrialNum, 16) == 1
        DrawFormattedText(window, BlockStarts_betweenWeighted, 'center', 'center', black);
    elseif DesignMatrix_main(iBlock*TrialNum, 16) == 2
        DrawFormattedText(window, BlockStarts_withinWeighted, 'center', 'center', black);
    else
        DrawFormattedText(window, BlockStarts_text, 'center', 'center', black);
    end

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
    %Screen('FillArc', window, black, circleRect, startAngle, endAngle); % Uncomment to fill arc instead
    Screen('Flip', window); % Update screen with the drawn shape
       
    WaitSecs(1); % Pause for 1 second 


end

    %%
