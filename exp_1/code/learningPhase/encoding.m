% Encoding Screen
Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon 
Screen('FrameOval', window, black, circleRect, lineWidth);

ChunkRand = DesignMat(trial,2);

for i = 1:dotNumber
    dotXpos = xPosVector(ChunkCornerSet(ChunkRand, i));
    dotYpos = yPosVector(ChunkCornerSet(ChunkRand, i));
    circleR = [dotXpos - dotSizePix/2, dotYpos - dotSizePix/2, dotXpos + dotSizePix/2, dotYpos + dotSizePix/2];
    Screen('FrameOval', window, black, circleR, lineWidth);
end

[~, pre_encoding_onset] = Screen('Flip', window);

if trial <= beginFromCue
    WaitSecs('UntilTime', pre_encoding_onset + P1PreEncodingDuration - 0.5*ifi);
    Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon 
    Screen('FrameOval', window, black, circleRect, lineWidth);
    
    for i = 1:dotNumber % Draws chunk at assigned location
        dotXpos = xPosVector(ChunkCornerSet(ChunkRand, i)); 
        dotYpos = yPosVector(ChunkCornerSet(ChunkRand, i));
        dotColor = ChunkColorSet{ChunkRand}(i,:);
        Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);  
    end
    
    [~, encoding_onset] = Screen('Flip', window);
    WaitSecs('UntilTime', encoding_onset + P1EncodingDuration - 0.5*ifi);
    
    % Inter-stimulus - Retention
    Screen('FillRect', window, grey);
    Screen('FrameOval', window, black, circleRect, lineWidth);
    Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon 
    
    [~, ISI_onset_I] = Screen('Flip', window);
    WaitSecs('UntilTime', ISI_onset_I + P1InterStimulusInterval_retention - 0.5*ifi);
else
    WaitSecs('UntilTime', pre_encoding_onset + P1EncodingDuration - 0.5*ifi);

end
% Cue Screen

Screen('FillRect', window, grey);
Screen('FrameOval', window, black, circleRect, lineWidth);
Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth);
Screen('FrameOval', window, black, circleRect, lineWidth);

CueIndex = DesignMat(trial, 3);

CueArray = [1 2 3];
CueArray = setdiff(CueArray, CueIndex);
FoilRand = CueArray(randi(length(CueArray)));              
Rest = setdiff(CueArray, [CueIndex, FoilRand]);

arcAngleStart = anglesDeg((ChunkCornerSet(ChunkRand, CueIndex))+1);

Screen('FillArc', window, black, circleRect, arcAngleStart, 60);  

[~, cue_onset] = Screen('Flip', window);
WaitSecs('UntilTime', cue_onset + P1CueDuration - 0.5*ifi);   

% Inter-stimulus
Screen('FillRect', window, grey);
Screen('FrameOval', window, black, circleRect, lineWidth);

[~, ISI_onset_II] = Screen('Flip', window);
WaitSecs('UntilTime', ISI_onset_II + P1InterStimulusInterval - 0.5*ifi);

  