function DesignMatrix_main = DesignMatrixMainr0013(BlockNumber, TrialNum, SubjectNumber)
    %DESIGNMATRIXMAINR0013  Trial plan for the r0013 main phase.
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

    The ten design cells, 5 per cell per 50-trial block:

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

    if mod(TrialNum, nCells) ~= 0
        error('DesignMatrixMainr0013:trialNum', ...
              'TrialNum (%d) must be a multiple of %d so every cell is equally frequent.', ...
              TrialNum, nCells);
    end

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

    repsPerCell = TrialNum / nCells;          % 5 when TrialNum == 50
    totalTrials = BlockNumber * TrialNum;
    DesignMatrix_main = zeros(totalTrials, 18);

    % ---------------------------------------------------------------------
    % Session-wide balancing of ChunkID and NonChunkSet.
    % Each cell appears BlockNumber*repsPerCell times overall; give half of
    % those occurrences one value and half the other, then shuffle.
    % ---------------------------------------------------------------------
    occurrences = BlockNumber * repsPerCell;
    sideBalanced = cell(nCells, 1);
    for c = 1:nCells
        sideBalanced{c} = balancedPair(occurrences);
    end
    sideCounter = ones(nCells, 1);

    for block = 1:BlockNumber
        start_row = (block - 1) * TrialNum + 1;
        end_row   = block * TrialNum;

        % Every cell repsPerCell times, then shuffle the order within the block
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
