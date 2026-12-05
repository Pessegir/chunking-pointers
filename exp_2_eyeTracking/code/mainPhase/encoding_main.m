
%%  Baseline / trial onset - the frame is now identical in every interval
drawHexFrame(window, showHexagon, fixBaseline, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);
[~, trial_onset] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'TRIALFIX_ONSET');
% The wait for this period lives just above the encoding flip, NOT here. All the
% condition markers and the encoding drawing happen first, so their cost is
% absorbed by the fixation period instead of delaying the display. See there.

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

%%  Eye tracking | condition codes and where every item will be drawn

eyeTrackMessage(eyeTrack, 'ENCODING_TYPE %d', EncodingType);
eyeTrackMessage(eyeTrack, 'CHUNK_ID %d', ChunkID);
eyeTrackMessage(eyeTrack, 'NONCHUNK_SET %d', NonChunkSet);
eyeTrackMessage(eyeTrack, 'CUE_COUNT %d', CueCount);
eyeTrackMessage(eyeTrack, 'FIRST_CUE %d %d', FirstCue, FirstCueIndex);
eyeTrackMessage(eyeTrack, 'SECOND_CUE %d %d', SecondCue, SecondCueIndex);
eyeTrackMessage(eyeTrack, 'TRANSITION_TYPE %d', TransitionType);

% ITEM_POS <set> <slot> <poolIdx> <x> <y>   set: 1 = chunk, 2 = nonchunk
for i = 1:dotNumber
    if ChunkID > 0
        v = ChunkTripletCorners(i);
        eyeTrackMessage(eyeTrack, 'ITEM_POS 1 %d %d %d %d', i, ChunkTripletPoolIdx(i), ...
            round(xPosVector(v)), round(yPosVector(v)));
    end
    if NonChunkSet > 0
        v = NonChunkCorners(i);
        eyeTrackMessage(eyeTrack, 'ITEM_POS 2 %d %d %d %d', i, NonChunkPoolIdx(i), ...
            round(xPosVector(v)), round(yPosVector(v)));
    end
end

%%  Encoding Screen

drawHexFrame(window, showHexagon, fixTrial, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);

EncodingColorIndexes = [];
EncodingColorMatrix = [];
DisplayDotColors = [];   % every disc on screen, incl. placeholders - for the luminance covariate

if ChunkID > 0
    for i = 1:dotNumber   % Draws the chunk at its learned location
        dotXpos = xPosVector(ChunkTripletCorners(i));
        dotYpos = yPosVector(ChunkTripletCorners(i));
        dotColor = ChunkTripletColors(i, :);
        Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);
        EncodingColorIndexes = [EncodingColorIndexes ChunkTripletPoolIdx(i)];
        EncodingColorMatrix = [EncodingColorMatrix; dotColor];
        DisplayDotColors = [DisplayDotColors; dotColor];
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
        DisplayDotColors = [DisplayDotColors; dotColor];
    end
end

% Optional neutral placeholders at the vertices with no colour on them, so
% 3-item and 6-item displays occupy the same positions. See docs/ANALYSIS_PLAN.md
% for what this does and does not equate.
if usePlaceholders
    usedCorners = [];
    if ChunkID > 0,     usedCorners = [usedCorners ChunkTripletCorners]; end
    if NonChunkSet > 0, usedCorners = [usedCorners NonChunkCorners];     end
    freeCorners = setdiff(1:6, usedCorners);
    for v = freeCorners
        Screen('DrawDots', window, [xPosVector(v); yPosVector(v)], dotSizePix, placeholderColor, [], 3);
        DisplayDotColors = [DisplayDotColors; placeholderColor];
        eyeTrackMessage(eyeTrack, 'PLACEHOLDER_POS %d %d %d', v, ...
            round(xPosVector(v)), round(yPosVector(v)));
    end
end

% Optional teaching aid: outline the learned chunk while the display is up.
% Only ever true for the first few six-colour PRACTICE trials - `highlightChunk`
% does not exist in the main phase workspace, so this is a no-op there and the
% real trials are untouched.
if exist('highlightChunk', 'var') && highlightChunk && ChunkID > 0
    % 1.24x the disc diameter. dotSizePix is a DIAMETER (DrawDots convention),
    % so the factor is halved. At the measured geometry that is a 93 px ring on a
    % 75 px disc with 70 px clear to the next vertex - unmistakably a halo on
    % THAT item. A larger ring starts closing the 163 px vertex gap and reads as
    % enclosing the space between items instead.
    ringR = dotSizePix * 0.62;
    for i = 1:numel(ChunkTripletCorners)
        v = ChunkTripletCorners(i);
        Screen('FrameOval', window, black, ...
            [xPosVector(v)-ringR, yPosVector(v)-ringR, ...
             xPosVector(v)+ringR, yPosVector(v)+ringR], 3);
    end
end

% Per-trial luminance covariate for the pupillometry. `encodingLuminance` is the
% area-weighted mean screen luminance with the discs present; `retentionLuminance`
% is the same screen once they are removed. Their difference is what drives the
% pupillary light reflex at retention onset. See docs/ANALYSIS_PLAN.md, Flag 4.
[encodingLuminance, dotLuminances] = computeDisplayLuminance(DisplayDotColors, ...
    dotSizePix, grey, screenXpixels, screenYpixels);
retentionLuminance = computeDisplayLuminance([], dotSizePix, grey, screenXpixels, screenYpixels);
luminanceDelta = retentionLuminance - encodingLuminance;

eyeTrackMessage(eyeTrack, 'LUM_ENCODING %.6f', encodingLuminance);
eyeTrackMessage(eyeTrack, 'LUM_RETENTION %.6f', retentionLuminance);
eyeTrackMessage(eyeTrack, 'LUM_DELTA %.6f', luminanceDelta);
eyeTrackMessage(eyeTrack, 'LUM_NDOTS %d', size(DisplayDotColors, 1));

% Hold the trial-fixation screen for the rest of preEncodingDuration.
%
% This wait used to sit immediately after the trialfix flip, which put the 17
% condition markers above (ENCODING_TYPE .. LUM_NDOTS) and all of the encoding
% drawing BETWEEN the wait and this flip. At eyeTrack.msgGapMs = 2 that burst
% costs ~34 ms, four times the 0.5*ifi (8.3 ms at 60 Hz) margin the idiom
% allows, so the flip missed its vsync by two frames every trial: sbj_51's EDF
% shows TRIALFIX -> ENCODING at a median 533 ms against a nominal 500, min 532,
% max 546. Consistent, so it was an offset rather than jitter - but it made
% p.durations.preEncoding wrong by 6.6%.
%
% Waiting HERE absorbs both the markers and the drawing into the fixation
% period. The -0.5*ifi term is unchanged and still does its job: wake half a
% frame early so this Flip catches the vsync at the target time rather than the
% one after it. The other five waits in this file are already in the right place
% relative to their flips - their drawing costs ~1 ms and fits the margin, which
% is why every other interval measures within 3 ms of nominal.
WaitSecs('UntilTime', trial_onset + preEncodingDuration - 0.5*ifi);

[~, encoding_onset] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'ENCODING_ONSET');
WaitSecs('UntilTime', encoding_onset + encodingDuration - 0.5*ifi);

%%
% Inter-stimulus - Retention
Screen('FillRect', window, grey);
drawHexFrame(window, showHexagon, fixTrial, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);

[~, ISI_onset_I] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'RETENTION_ONSET');
WaitSecs('UntilTime', ISI_onset_I + retentionDuration - 0.5*ifi);


%%  Cue Screen | First Cue

drawHexFrame(window, showHexagon, fixCue, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);

[firstCorner, FirstCueColor, FirstCuePoolIdx] = ...
    pickCued(FirstCue, FirstCueIndex, ChunkTripletCorners, ChunkTripletColors, ChunkTripletPoolIdx, ...
             NonChunkCorners, NonChunkColors_trial, NonChunkPoolIdx);

arcAngleStart = anglesDeg(firstCorner + 1);
Screen('FillArc', window, black, circleRect, arcAngleStart, 60);

% Flip to the screen
[~, firstcue_onset] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'FIRSTCUE_ONSET %d %d', round(xPosVector(firstCorner)), round(yPosVector(firstCorner)));
WaitSecs('UntilTime', firstcue_onset + firstCueDuration - 0.5*ifi);


%% ISI | Between first and second cue
Screen('FillRect', window, grey);
drawHexFrame(window, showHexagon, fixTrial, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);

[~, ISI_onset_II] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'CUEINTERVAL_ONSET');
WaitSecs('UntilTime', ISI_onset_II + cueIntervalDuration - 0.5*ifi);


%% Cue Screen | Second Cue

[secondCorner, SecondCueColor, SecondCuePoolIdx] = ...
    pickCued(SecondCue, SecondCueIndex, ChunkTripletCorners, ChunkTripletColors, ChunkTripletPoolIdx, ...
             NonChunkCorners, NonChunkColors_trial, NonChunkPoolIdx);

if CueCount == 1
    % One-cue trial: hold the screen blank for the same duration as a second
    % cue, so total trial length is matched across conditions.
    secondcue_onset = NaN;   % explicit, so no stale value is logged
    eyeTrackMessage(eyeTrack, 'SECONDCUE_SKIPPED');
    WaitSecs(secondCueDuration);
else
    drawHexFrame(window, showHexagon, fixCue, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);
    arcAngleStart = anglesDeg(secondCorner + 1);
    Screen('FillArc', window, black, circleRect, arcAngleStart, 60);

    [~, secondcue_onset] = Screen('Flip', window);
    eyeTrackMessage(eyeTrack, 'SECONDCUE_ONSET %d %d', round(xPosVector(secondCorner)), round(yPosVector(secondCorner)));
    WaitSecs('UntilTime', secondcue_onset + secondCueDuration - 0.5*ifi);
end

% The probed color is always the last cued position.
TargetColor = SecondCueColor;
TargetPoolIdx = SecondCuePoolIdx;

% Everything needed to reconstruct this trial's display offline, and to line the
% behavioural record up with the gaze data without re-deriving the rotation.
TrialItemVertices = [ChunkTripletCorners, NonChunkCorners];       % 3 or 6 vertices
TrialItemPoolIdx  = [ChunkTripletPoolIdx, NonChunkPoolIdx];       % matching pool colours
TrialItemIsChunk  = [ones(1, numel(ChunkTripletCorners)), ...
                     2*ones(1, numel(NonChunkCorners))];          % 1 = chunk, 2 = nonchunk

%% ISI | Between second cue and response screen
Screen('FillRect', window, grey);
drawHexFrame(window, showHexagon, fixTrial, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);
[~, ISI_onset_III] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'PRERESPONSE_ISI_ONSET');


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
