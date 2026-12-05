function [DesignMatrix_main, TrialNum] = DesignMatrixMainr0013(BlockNumber, repsOneCue, repsTwoCue, SubjectNumber)
    %DESIGNMATRIXMAINR0013  Trial plan for the r0013 main phase.
    %
    %   [DM, TrialNum] = DesignMatrixMainr0013(BlockNumber, repsOneCue, ...
    %                                          repsTwoCue, SubjectNumber)
    %
    %   repsOneCue  repetitions per block of each of the 4 ONE-cue cells
    %   repsTwoCue  repetitions per block of each of the 6 TWO-cue cells
    %   TrialNum    block size, returned because it is derived: 4*repsOneCue +
    %               6*repsTwoCue
    %
    %   The two rep counts are separate because one-cue and two-cue trials do
    %   different jobs. Two-cue trials carry the cue-pair contrasts the
    %   behavioural analysis rests on; one-cue trials mainly exist so the first
    %   cue cannot be ignored, and the pilot confirms participants attend it
    %   (A1 .75, A2 .80, B1 1.00, C1 .80 - far above the .17 chance rate). So
    %   one-cue trials can be thinner than two-cue ones without costing much.
    %   3 and 5 give a 42-trial block that is 28.6%% one-cue.
    %
    %{
    Columns:
     1  Block
     2  Trial                (within block)
     3  EncodingType         1 chunk+nonchunk (6 colors)
                             2 chunk only     (3 colors)
                             3 nonchunk only  (3 colors)
     4  ChunkID              1 or 2 - which learned chunk is shown; 0 if none
     5  NonChunkSet          1 or 2 - which vertex set the nonchunk triplet uses; 0 if none
     6  CueCount             1 or 2
     7  FirstCueTarget       1 chunk, 2 nonchunk
     8  FirstCueIndex        1-3, position within that triplet
     9  SecondCueTarget      1 chunk, 2 nonchunk (equals FirstCueTarget when CueCount == 1)
    10  SecondCueIndex       1-3 (equals FirstCueIndex when CueCount == 1)
    11  TransitionType       0 one-cue, 1 within-set, 2 across-set
    12  TargetProbe          0/1 - which side the target appears on in the 2AFC screen
    13  Response
    14  ResponseCheck
    15  RT
    16  ID
    17  TargetColorIndex     pool index 1-12 of the probed color   (filled at runtime)
    18  RespondedColorIndex  pool index 1-12 of the chosen color   (filled at runtime)
    19  FirstCueVertex       hexagon vertex 1-6 the first cue pointed at   (runtime)
    20  SecondCueVertex      hexagon vertex 1-6 the second cue pointed at  (runtime)
    21  FoilColorIndex       pool index 1-12 of the 2AFC foil; NaN on wheels (runtime)
    22  TargetHueDeg         continuousWheel only, NaN otherwise           (runtime)
    23  RespondedHueDeg      continuousWheel only, NaN otherwise           (runtime)
    24  HueErrorDeg          signed error, wrapped to +-180; NaN otherwise (runtime)

    Columns 19-20 are the key link to the eye-tracking data: they name the
    vertex, so a fixation can be scored against the cued location without
    re-deriving the participant's rotation.

    The ten design cells. Four are one-cue and six are two-cue, so at
    repsOneCue = 3 and repsTwoCue = 5 a block is 4*3 + 6*5 = 42 trials, of
    which 28.6%% are one-cue:

      EncodingType 1 (6 colors)   one-cue  cue -> chunk              A1
                                  one-cue  cue -> nonchunk           A2
                                  two-cue  chunk    -> chunk         A3  within
                                  two-cue  nonchunk -> nonchunk      A4  within
                                  two-cue  chunk    -> nonchunk      A5  across
                                  two-cue  nonchunk -> chunk         A6  across
      EncodingType 2 (chunk)      one-cue                            B1
                                  two-cue  chunk -> chunk            B2  within
      EncodingType 3 (nonchunk)   one-cue                            C1
                                  two-cue  nonchunk -> nonchunk      C2  within

    ChunkID and NonChunkSet are balanced across the whole session within each
    cell, not within a block, so that a block still holds every cell equally.
    %}

    nCells = 10;

    validateattributes(repsOneCue, {'numeric'}, {'scalar','integer','positive'}, ...
        mfilename, 'repsOneCue');
    validateattributes(repsTwoCue, {'numeric'}, {'scalar','integer','positive'}, ...
        mfilename, 'repsTwoCue');

    % cellSpec rows: [EncodingType, CueCount, FirstCueTarget, SecondCueTarget, TransitionType]
    cellSpec = [ ...
        1, 1, 1, 1, 0; ...   % A1  6-color, one-cue,  chunk
        1, 1, 2, 2, 0; ...   % A2  6-color, one-cue,  nonchunk
        1, 2, 1, 1, 1; ...   % A3  6-color, two-cue,  chunk    -> chunk      within
        1, 2, 2, 2, 1; ...   % A4  6-color, two-cue,  nonchunk -> nonchunk   within
        1, 2, 1, 2, 2; ...   % A5  6-color, two-cue,  chunk    -> nonchunk   across
        1, 2, 2, 1, 2; ...   % A6  6-color, two-cue,  nonchunk -> chunk      across
        2, 1, 1, 1, 0; ...   % B1  chunk only,    one-cue
        2, 2, 1, 1, 1; ...   % B2  chunk only,    two-cue  within
        3, 1, 2, 2, 0; ...   % C1  nonchunk only, one-cue
        3, 2, 2, 2, 1];      % C2  nonchunk only, two-cue within

    % Reps per cell, read off each cell's own CueCount rather than hardcoded
    % indices, so reordering cellSpec cannot silently mis-assign them.
    repsPerCell = repsTwoCue * ones(nCells, 1);
    repsPerCell(cellSpec(:,2) == 1) = repsOneCue;

    TrialNum    = sum(repsPerCell);           % 42 at 3 and 5
    totalTrials = BlockNumber * TrialNum;
    DesignMatrix_main = zeros(totalTrials, 24);

    % ---------------------------------------------------------------------
    % Session-wide balancing of ChunkID and NonChunkSet.
    % Cell c appears BlockNumber*repsPerCell(c) times overall; give half of
    % those occurrences one value and half the other, then shuffle. The count
    % is per cell now that cells are no longer equally frequent.
    % ---------------------------------------------------------------------
    sideBalanced = cell(nCells, 1);
    for c = 1:nCells
        sideBalanced{c} = balancedPair(BlockNumber * repsPerCell(c));
    end
    sideCounter = ones(nCells, 1);

    for block = 1:BlockNumber
        start_row = (block - 1) * TrialNum + 1;
        end_row   = block * TrialNum;

        % Each cell its own number of times, then shuffle within the block
        cellOrder = repelem((1:nCells)', repsPerCell);
        cellOrder = cellOrder(randperm(numel(cellOrder)));

        for t = 1:TrialNum
            row = start_row + t - 1;
            c   = cellOrder(t);

            EncodingType   = cellSpec(c, 1);
            CueCount       = cellSpec(c, 2);
            FirstCueTarget = cellSpec(c, 3);
            SecondCueTarget = cellSpec(c, 4);
            TransitionType = cellSpec(c, 5);

            % Which chunk / which vertex set, from this cell's balanced list
            side = sideBalanced{c}(sideCounter(c));
            sideCounter(c) = sideCounter(c) + 1;

            switch EncodingType
                case 1   % chunk + nonchunk: chunk on `side`, nonchunk on the other set
                    ChunkID     = side;
                    NonChunkSet = 3 - side;
                case 2   % chunk only
                    ChunkID     = side;
                    NonChunkSet = 0;
                case 3   % nonchunk only, placed on either vertex set
                    ChunkID     = 0;
                    NonChunkSet = side;
            end

            % Cue positions within the triplets
            FirstCueIndex = randi(3);
            if CueCount == 1
                SecondCueIndex = FirstCueIndex;
            elseif TransitionType == 1
                % within-set: must be a different position in the same triplet
                remaining = setdiff(1:3, FirstCueIndex);
                SecondCueIndex = remaining(randi(2));
            else
                % across-set: different triplet, any position in it
                SecondCueIndex = randi(3);
            end

            DesignMatrix_main(row, 1)  = block;
            DesignMatrix_main(row, 2)  = t;
            DesignMatrix_main(row, 3)  = EncodingType;
            DesignMatrix_main(row, 4)  = ChunkID;
            DesignMatrix_main(row, 5)  = NonChunkSet;
            DesignMatrix_main(row, 6)  = CueCount;
            DesignMatrix_main(row, 7)  = FirstCueTarget;
            DesignMatrix_main(row, 8)  = FirstCueIndex;
            DesignMatrix_main(row, 9)  = SecondCueTarget;
            DesignMatrix_main(row, 10) = SecondCueIndex;
            DesignMatrix_main(row, 11) = TransitionType;
            DesignMatrix_main(row, 12) = randi([0, 1]);
        end
    end

    DesignMatrix_main(:, 16) = SubjectNumber;
end

% -------------------------------------------------------------------------
function v = balancedPair(n)
    % n values of 1 and 2, as evenly as possible, in random order.
    nOnes = floor(n/2);
    v = [ones(nOnes,1); 2*ones(n-nOnes,1)];
    v = v(randperm(n));
end
