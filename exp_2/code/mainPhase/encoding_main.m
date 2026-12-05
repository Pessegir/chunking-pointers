
Screen('FrameOval', window, black, circleRect, lineWidth);
[~, trial_onset] = Screen('Flip', window);

%%  Read this trial's plan

EncodingType    = DesignMatrix_main(trial, 3);  % 1 chunk+nonchunk, 2 chunk only, 3 nonchunk only
ChunkID         = DesignMatrix_main(trial, 4);  % 1 or 2; 0 if no chunk is shown
NonChunkSet     = DesignMatrix_main(trial, 5);  % vertex set for the nonchunk triplet; 0 if none
CueCount        = DesignMatrix_main(trial, 6);  % 1 or 2
FirstCue        = DesignMatrix_main(trial, 7);  % 1 chunk, 2 nonchunk
FirstCueIndex   = DesignMatrix_main(trial, 8);
SecondCue       = DesignMatrix_main(trial, 9);
SecondCueIndex  = DesignMatrix_main(trial, 10);
TransitionType  = DesignMatrix_main(trial, 11); % 0 one-cue, 1 within, 2 across

%%  Build the two triplets for this trial
%
% A triplet is 3 colors plus the 3 vertices they sit on. Slot 1 = chunk
% material, slot 2 = nonchunk material. A slot is empty when that material is
% not on screen this trial.

ChunkTripletColors = [];  ChunkTripletCorners = [];  ChunkTripletPoolIdx = [];
NonChunkColors_trial = []; NonChunkCorners = [];  NonChunkPoolIdx = [];

if ChunkID > 0
    ChunkTripletColors  = ChunkColorSet{ChunkID};        % 3x3, learned mapping
    ChunkTripletCorners = ChunkCornerSet(ChunkID, :);    % its learned vertices
    ChunkTripletPoolIdx = chunkIdx(ChunkID, :);
end

if NonChunkSet > 0
    % 3 colors drawn without replacement from the 6 nonchunk colors, fresh each trial
    pick = randperm(size(NonChunkColors, 1), dotNumber);
    NonChunkColors_trial = NonChunkColors(pick, :);
    NonChunkCorners      = ChunkCornerSet(NonChunkSet, :);
    NonChunkPoolIdx      = nonChunkIdx(pick);
end

%%  Encoding Screen

Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon
Screen('FrameOval', window, black, circleRect, lineWidth);

EncodingColorIndexes = [];
EncodingColorMatrix = [];

if ChunkID > 0
    for i = 1:dotNumber   % Draws the chunk at its learned location
        dotXpos = xPosVector(ChunkTripletCorners(i));
        dotYpos = yPosVector(ChunkTripletCorners(i));
        dotColor = ChunkTripletColors(i, :);
        Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);
        EncodingColorIndexes = [EncodingColorIndexes ChunkTripletPoolIdx(i)];
        EncodingColorMatrix = [EncodingColorMatrix; dotColor];
    end
end

if NonChunkSet > 0
    for i = 1:dotNumber   % Draws the nonchunk triplet
        dotXpos = xPosVector(NonChunkCorners(i));
        dotYpos = yPosVector(NonChunkCorners(i));
        dotColor = NonChunkColors_trial(i, :);
        Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);
        EncodingColorIndexes = [EncodingColorIndexes NonChunkPoolIdx(i)];
        EncodingColorMatrix = [EncodingColorMatrix; dotColor];
    end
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


%%  Cue Screen | First Cue

Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth);
Screen('FrameOval', window, black, circleRect, lineWidth);

[firstCorner, FirstCueColor, FirstCuePoolIdx] = ...
    pickCued(FirstCue, FirstCueIndex, ChunkTripletCorners, ChunkTripletColors, ChunkTripletPoolIdx, ...
             NonChunkCorners, NonChunkColors_trial, NonChunkPoolIdx);

arcAngleStart = anglesDeg(firstCorner + 1);
Screen('FillArc', window, black, circleRect, arcAngleStart, 60);

% Flip to the screen
[~, firstcue_onset] = Screen('Flip', window);
WaitSecs('UntilTime', firstcue_onset + firstCueDuration - 0.5*ifi);


%% ISI | Between first and second cue
Screen('FillRect', window, grey);
Screen('FrameOval', window, black, circleRect, lineWidth);

[~, ISI_onset_II] = Screen('Flip', window);
WaitSecs('UntilTime', ISI_onset_II + cueIntervalDuration - 0.5*ifi);


%% Cue Screen | Second Cue

Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth);
Screen('FrameOval', window, black, circleRect, lineWidth);

[secondCorner, SecondCueColor, SecondCuePoolIdx] = ...
    pickCued(SecondCue, SecondCueIndex, ChunkTripletCorners, ChunkTripletColors, ChunkTripletPoolIdx, ...
             NonChunkCorners, NonChunkColors_trial, NonChunkPoolIdx);

if CueCount == 1
    % One-cue trial: hold the screen blank for the same duration as a second
    % cue, so total trial length is matched across conditions.
    secondcue_onset = NaN;   % explicit, so no stale value is logged
    WaitSecs(secondCueDuration);
else
    arcAngleStart = anglesDeg(secondCorner + 1);
    Screen('FillArc', window, black, circleRect, arcAngleStart, 60);

    [~, secondcue_onset] = Screen('Flip', window);
    WaitSecs('UntilTime', secondcue_onset + secondCueDuration - 0.5*ifi);
end

% The probed color is always the last cued position.
TargetColor = SecondCueColor;
TargetPoolIdx = SecondCuePoolIdx;

%% ISI | Between second cue and response screen
Screen('FillRect', window, grey);
Screen('FrameOval', window, black, circleRect, lineWidth);
[~, ISI_onset_III] = Screen('Flip', window);


%% -----------------------------------------------------------------------
function [corner, color, poolIdx] = pickCued(whichSet, idx, ...
        chunkCorners, chunkColors, chunkPool, nonCorners, nonColors, nonPool)
    % whichSet: 1 = chunk triplet, 2 = nonchunk triplet
    if whichSet == 1
        if isempty(chunkCorners)
            error('encoding_main:cueAtAbsentChunk', ...
                  'Cue points at the chunk triplet but no chunk is on screen.');
        end
        corner = chunkCorners(idx);
        color = chunkColors(idx, :);
        poolIdx = chunkPool(idx);
    else
        if isempty(nonCorners)
            error('encoding_main:cueAtAbsentNonChunk', ...
                  'Cue points at the nonchunk triplet but none is on screen.');
        end
        corner = nonCorners(idx);
        color = nonColors(idx, :);
        poolIdx = nonPool(idx);
    end
end
