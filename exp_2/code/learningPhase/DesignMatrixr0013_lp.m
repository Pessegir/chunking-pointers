function [DesignMat] = DesignMatrixr0013_lp()
    % Learning-phase trial order for r0013 (TWO chunks).
    %
    % Columns:  1 trial   2 chunk (1 or 2)   3 cueIndex (1, 2 or 3)
    %
    % Layout (54 rows):
    %
    %   STUDY   - encoding screen is shown (r0013LearningPhase sets beginFromCue = 12)
    %     1-3     chunk 1 x3, cues a permutation of 1:3
    %     4-6     chunk 2 x3, cues a permutation of 1:3
    %     7-12    chunks 1 and 2 x3 each, order shuffled; each chunk's cues a permutation of 1:3
    %
    %   TEST    - cue only, no encoding screen
    %     13-24   block A: each chunk x6, each (chunk,cue) pair exactly twice
    %     25-36   block B: same
    %             -> accuracy checked at trial 36 over the last 12 trials
    %
    %   REMEDIAL
    %     37-42   all six (chunk,cue) pairs once, shuffled
    %             -> accuracy checked at trial 42 over the last 6 trials
    %     43-54   left as zeros; filled at runtime with 3 trials per failing chunk
    %
    % Over rows 13-36 every (chunk,cue) combination appears exactly four times.

    nChunks   = 2;
    nCues     = 3;
    nRows     = 54;

    DesignMat = zeros(nRows, 3);
    DesignMat(:, 1) = (1:nRows)';

    %% STUDY | rows 1-6 - each chunk on its own, three trials each
    for c = 1:nChunks
        rows = (c-1)*nCues + (1:nCues);          % 1-3 then 4-6
        DesignMat(rows, 2) = c;
        DesignMat(rows, 3) = randperm(nCues);
    end

    %% STUDY | rows 7-12 - both chunks interleaved, three trials each
    DesignMat(7:12, 2) = shuffle(repelem((1:nChunks)', nCues));
    DesignMat(7:12, :) = assignCuesPerChunk(DesignMat(7:12, :), nChunks, nCues, 1);

    %% TEST | rows 13-24 and 25-36 - each chunk x6, every (chunk,cue) twice
    for blockStart = [13, 25]
        rows = blockStart:blockStart+11;
        DesignMat(rows, 2) = shuffle(repelem((1:nChunks)', 2*nCues));
        DesignMat(rows, :) = assignCuesPerChunk(DesignMat(rows, :), nChunks, nCues, 2);
    end

    %% REMEDIAL | rows 37-42 - one trial per (chunk,cue) pair
    [chunk, cue] = ndgrid(1:nChunks, 1:nCues);   % creates all pairs
    pairs = [chunk(:), cue(:)];                  % 6x2 matrix
    DesignMat(37:42, 2:3) = pairs(randperm(size(pairs, 1)), :);

    %% rows 43-54 stay zero - filled at runtime for chunks below criterion
end

% -------------------------------------------------------------------------
function block = assignCuesPerChunk(block, nChunks, nCues, repsPerCue)
    % Give every chunk in this block each cue index exactly repsPerCue times,
    % in a random order. Leaves column 2 (chunk) untouched.
    for c = 1:nChunks
        idx = find(block(:, 2) == c);
        block(idx, 3) = shuffle(repmat((1:nCues)', repsPerCue, 1));
    end
end

% -------------------------------------------------------------------------
function v = shuffle(v)
    v = v(randperm(numel(v)));
end
