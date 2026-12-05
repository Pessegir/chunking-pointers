%%          7| Drawing | Introduction Page - Texts
% Combine and draw with mixed formatting
 
if practiceSession == 1
    DrawFormattedText(window, P2Instruction_practice, 'center', yCenter-400, white);
else
    DrawFormattedText(window, P2Instruction_welcome, 'center', yCenter-400, white);
end
Screen('TextStyle', window, 0); % Reset to normal
DrawFormattedText(window, P2Instruction_text_part1, 'center', 'center', white);
Screen('TextStyle', window, 1); % 1 = bold
DrawFormattedText(window, P2Instruction_boldPart, 'center', yCenter+200, white); % Adjust Y offset as needed
Screen('TextStyle', window, 0); % Reset to normal
DrawFormattedText(window, P2Instruction_text_end, 'center', yCenter+300, white);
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
startAngle = 330; % Starting angle of the arc in degrees
endAngle = 30;  
Screen('FrameOval', window, black, circleRect, lineWidth); 

Screen('Flip', window);
   
WaitSecs(1);

if practiceSession ~= 1
    if DesignMatrix_main(TrialNum, 16) == 1
        DrawFormattedText(window, BlockStarts_betweenWeighted, 'center', 'center', black);
    elseif DesignMatrix_main(TrialNum, 16) == 2
        DrawFormattedText(window, BlockStarts_withinWeighted, 'center', 'center', black);
    else
        DrawFormattedText(window, BlockStarts_text, 'center', 'center', black);
    end
    Screen('Flip', window);


    WaitSecs(1);
    while true
        [keyIsDown, ~, keyCode] = KbCheck(keyboardIndex);    
        
        if keyIsDown && keyCode(space)
            break; % Exit loop if space is pressed
        end
    end
end