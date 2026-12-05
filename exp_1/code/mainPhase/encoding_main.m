
Screen('FrameOval', window, black, circleRect, lineWidth);
[~, trial_onset] = Screen('Flip', window);  

% Encoding Screen
Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon 
Screen('FrameOval', window, black, circleRect, lineWidth);

ChunkXgroup = [1, 2]; 
ChunkYgroup = [3, 4]; 

ChunkX = DesignMatrix_main(trial,3);
ChunkY = DesignMatrix_main(trial, 4);

chunkXforFoil = setdiff(ChunkXgroup, ChunkX);
chunkYforFoil = setdiff(ChunkYgroup, ChunkY);

EncodingColorIndexes = [];
EncodingColorMatrix = zeros(6, 3);

%%
Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon 
Screen('FrameOval', window, black, circleRect, lineWidth);

for i = 1:dotNumber % Draws chunk at assigned location
    dotXpos = xPosVector(ChunkCornerSet(ChunkX, i)); 
    dotYpos = yPosVector(ChunkCornerSet(ChunkX, i));
    dotColor = ChunkColorSet{ChunkX}(i,:);
    Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);  
    EncodingColorIndexes = [EncodingColorIndexes ChunkX+(i-1)*4];
    EncodingColorMatrix(i, :) = dotColor;
end

for i = 1:dotNumber % Draws chunk at assigned location
    dotXpos = xPosVector(ChunkCornerSet(ChunkY, i)); 
    dotYpos = yPosVector(ChunkCornerSet(ChunkY, i));
    dotColor = ChunkColorSet{ChunkY}(i,:);
    Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);  
    EncodingColorIndexes = [EncodingColorIndexes ChunkY+(i-1)*4];
    EncodingColorMatrix(i+3, :) = dotColor;
end

[~, encoding_onset] = Screen('Flip', window);
WaitSecs('UntilTime', encoding_onset + encodingDuration - 0.5*ifi);

%%
% Inter-stimulus - Retention
Screen('FillRect', window, grey);
Screen('FrameOval', window, black, circleRect, lineWidth);
Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon 

[~, ISI_onset_I] = Screen('Flip', window);
WaitSecs('UntilTime', ISI_onset_I + retentionDuration - 0.5*ifi);
    


%%  Cue Screen | Invalid (first) Cue

Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth);
Screen('FrameOval', window, black, circleRect, lineWidth);

FirstCue = DesignMatrix_main(trial, 7); % 1: chunkX group; 2: chunkY group
FirstCueIndex = DesignMatrix_main(trial, 8); % Selects one color within the chunk to ask

if FirstCue == 1

    dotXpos = xPosVector(ChunkCornerSet(ChunkX, FirstCueIndex));
    dotYpos = yPosVector(ChunkCornerSet(ChunkX, FirstCueIndex));

    arcAngleStart = anglesDeg((ChunkCornerSet(ChunkX, FirstCueIndex))+1);
    FirstCueColor = ChunkColorSet{ChunkX}(FirstCueIndex,:);
else
    dotXpos = xPosVector(ChunkCornerSet(ChunkY, FirstCueIndex));
    dotYpos = yPosVector(ChunkCornerSet(ChunkY, FirstCueIndex));

    arcAngleStart = anglesDeg((ChunkCornerSet(ChunkY, FirstCueIndex))+1);
    FirstCueColor = ChunkColorSet{ChunkY}(FirstCueIndex,:);

end


Screen('FillArc', window, black, circleRect, arcAngleStart, 60);

% Flip to the screen
[~, firstcue_onset] = Screen('Flip', window);
WaitSecs('UntilTime', firstcue_onset + firstCueDuration - 0.5*ifi);



%% ISI | Between Invalid-Valid Cue
Screen('FillRect', window, grey);
Screen('FrameOval', window, black, circleRect, lineWidth);

[~, ISI_onset_II] = Screen('Flip', window);
WaitSecs('UntilTime', ISI_onset_II + cueIntervalDuration - 0.5*ifi);   


%% Cue Screen | Valid (second) Cue
  
Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth);
Screen('FrameOval', window, black, circleRect, lineWidth);

SecondCue = DesignMatrix_main(trial, 9);
Condition = DesignMatrix_main(trial, 5);  % 0: constant; 1: change 
ConditionType = DesignMatrix_main(trial, 6);  % 0: constant; 2: between group; 3: within group % I don't use this I think:D
SecondCueIndex = DesignMatrix_main(trial, 10);


if SecondCue == 1
    dotXpos = xPosVector(ChunkCornerSet(ChunkX, SecondCueIndex));
    dotYpos = yPosVector(ChunkCornerSet(ChunkX, SecondCueIndex));

    arcAngleStart = anglesDeg((ChunkCornerSet(ChunkX, SecondCueIndex))+1);
    SecondCueColor = ChunkColorSet{ChunkX}(SecondCueIndex,:);
    FoilColor = ChunkColorSet{chunkXforFoil}(SecondCueIndex,:);
else
    dotXpos = xPosVector(ChunkCornerSet(ChunkY, SecondCueIndex));
    dotYpos = yPosVector(ChunkCornerSet(ChunkY, SecondCueIndex));

    arcAngleStart = anglesDeg((ChunkCornerSet(ChunkY, SecondCueIndex))+1);
    SecondCueColor = ChunkColorSet{ChunkY}(SecondCueIndex,:);
    FoilColor = ChunkColorSet{chunkYforFoil}(SecondCueIndex,:);
end

if Condition == 0 
    WaitSecs(secondCueDuration);
else
    Screen('FillArc', window, black, circleRect, arcAngleStart, 60);

    [~, secondcue_onset] = Screen('Flip', window);
    WaitSecs('UntilTime', secondcue_onset + secondCueDuration - 0.5*ifi);
end

%% ISI | Between SecondCue - Response Screen
% Inter-stimulus
Screen('FillRect', window, grey);
Screen('FrameOval', window, black, circleRect, lineWidth);
[~, ISI_onset_III] = Screen('Flip', window);
%WaitSecs('UntilTime', ISI_onset_III + P2InterStimulusInterval - 0.5*ifi);

