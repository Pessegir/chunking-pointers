    %% Feedback
    Screen('FillRect', window, grey);

    if response == CuedColor
        ResponseCheck = 1;
        Screen('FrameOval', window, black, circleRect, lineWidth);
        DrawFormattedText(window, P1Feedback_Correct, 'center', 150, black);
        if showHexagon, Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); end
        for i = 1:dotNumber % Draws chunk at assigned location
            dotXpos = xPosVector(ChunkCornerSet(ChunkRand, i)); % turn these into mod()
            dotYpos = yPosVector(ChunkCornerSet(ChunkRand, i));
            dotColor = ChunkColorSet{ChunkRand}(i,:);
            Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);  
        end  

    else
        ResponseCheck = 0;
        Screen('FrameOval', window, black, circleRect, lineWidth);
        DrawFormattedText(window, P1Feedback_Incorrect, 'center', 150, black);
        if showHexagon, Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); end
        for i = 1:dotNumber % Draws chunk at assigned location
            dotXpos = xPosVector(ChunkCornerSet(ChunkRand, i)); % turn these into mod()
            dotYpos = yPosVector(ChunkCornerSet(ChunkRand, i));
            dotColor = ChunkColorSet{ChunkRand}(i,:);
            Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);  
        end  
    end
    
    [~, feedback_onset] = Screen('Flip', window);
    eyeTrackMessage(eyeTrack, 'FEEDBACK_ONSET');

    % RESTUDY ON ERROR. The screen above already shows the whole chunk at its
    % vertices whether the answer was right or wrong; the only thing that
    % changes is how long it stays up. A failed retrieval followed immediately
    % by study is the strongest single lever in paired-associate learning, and
    % it costs nothing on correct trials.
    if ResponseCheck == 1
        holdFor = feedbackDuration;
    else
        holdFor = restudyDuration;
    end
    eyeTrackMessage(eyeTrack, 'RESTUDY %d', double(ResponseCheck == 0));

    while (GetSecs - feedback_onset) < holdFor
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
                    is_quit = 1;
                    return
                elseif keyCodeConfirm(KbName('n'))
                    break  % Just go back to the main loop
                end
            end
        end
    end

    Screen('FillRect', window, grey);
    [~,ITI_onset] = Screen('Flip', window);
    eyeTrackMessage(eyeTrack, 'ITI_ONSET');
    WaitSecs('UntilTime', ITI_onset + ITI - 0.5*ifi);