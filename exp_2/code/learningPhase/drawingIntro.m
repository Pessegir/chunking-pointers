%%                7| Drawing - Introduction Page - Texts
     
DrawFormattedText(window, P1Instruction_text, 'center', 'center', black); % Display instructions
Screen('Flip', window); % Update screen with the instruction text

WaitSecs(0.01); % Brief pause
   
% Wait for space key to proceed
while true
    [keyIsDown, ~, keyCode] = KbCheck(-1); % Check for key press
    if keyIsDown && keyCode(space) % If space key is pressed
        break; % Exit loop
    end
    WaitSecs(0.01); % Small pause to reduce CPU usage
end   
KbReleaseWait;  % waits for all keys to be released on all devices
    
DrawFormattedText(window, Welcoming, 'center', 'center', black); % Display welcoming message
Screen('Flip', window); % Update screen
WaitSecs(1); % Brief pause 
   
% Wait for space key to proceed
while true
    [keyIsDown, ~, keyCode] = KbCheck(-1); % Check for key press  
    if keyIsDown && keyCode(space) % If space key is pressed
        break; % Exit loop
    end
end    
WaitSecs(0.03); % Brief pause
KbReleaseWait(1); % Wait until all keys are released
 
   
Screen('FrameOval', window, black, circleRect, lineWidth); % Draw an outlined circle
%Screen('FillArc', window, black, circleRect, startAngle, endAngle); % Uncomment to fill arc instead
Screen('Flip', window); % Update screen with the drawn shape
   
WaitSecs(1); % Pause for 1 second 
  
% Encoding Screen
Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon 
Screen('FrameOval', window, black, circleRect, lineWidth);  