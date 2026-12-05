function DesignMat = DesignMatrixr0013_lp(nStudy, nTestMax)
%DESIGNMATRIXR0013_LP  Learning-phase trial order for r0013 (TWO chunks).
%
%   DesignMat = DesignMatrixr0013_lp(nStudy, nTestMax)
%
%   Columns:  1 trial   2 chunk (1 or 2)   3 cueIndex (1, 2 or 3)
%
%   STUDY  rows 1..nStudy          encoding display shown
%     1-6         each chunk on its own, three trials each - the two sets are
%                 introduced separately before they ever compete
%     7..nStudy   both chunks interleaved, cues balanced
%
%   TEST   rows nStudy+1 .. end    cue only, no encoding display
%     every (chunk, cue) pair equally often, shuffled in balanced sweeps so no
%     pair can go missing from any stretch of the phase
%
%   The phase stops as soon as the criterion is met, so nTestMax is a ceiling
%   rather than a plan. There is no separate "remedial" section any more: the
%   old version reserved rows 43-54 and filled them at runtime for whichever
%   chunk had failed, which only existed because the criterion was evaluated at
%   fixed checkpoints. A running streak makes all of that unnecessary.

if nargin < 1 || isempty(nStudy),   nStudy = 24;  end
if nargin < 2 || isempty(nTestMax), nTestMax = 48; end

nChunks = 2; nCues = 3; nPairs = nChunks * nCues;

if mod(nStudy - 6, nPairs) ~= 0 || nStudy < 6
    error('DesignMatrixr0013_lp:nStudy', ...
        'nStudy must be 6 + a multiple of %d (got %d).', nPairs, nStudy);
end
if mod(nTestMax, nPairs) ~= 0
    error('DesignMatrixr0013_lp:nTestMax', ...
        'nTestMax must be a multiple of %d (got %d).', nPairs, nTestMax);
end

DesignMat = zeros(nStudy + nTestMax, 3);
DesignMat(:,1) = (1:size(DesignMat,1))';

%% STUDY | rows 1-6: each chunk alone, its three cues in random order
for c = 1:nChunks
    rows = (c-1)*nCues + (1:nCues);
    DesignMat(rows, 2) = c;
    DesignMat(rows, 3) = randperm(nCues);
end

%% STUDY | rows 7..nStudy: interleaved, balanced sweeps of all six pairs
DesignMat(7:nStudy, 2:3) = balancedSweeps(nStudy - 6, nChunks, nCues);

%% TEST | balanced sweeps again, so any prefix is close to balanced
DesignMat(nStudy+1:end, 2:3) = balancedSweeps(nTestMax, nChunks, nCues);
end

% -------------------------------------------------------------------------
function P = balancedSweeps(n, nChunks, nCues)
% n rows of [chunk cue], built as complete shuffled passes through all pairs.
% Sweeping rather than sampling matters because the phase can stop at any
% point: a prefix of a sweep sequence is always near-balanced, whereas a
% prefix of a random sample need not be.
[cc, uu] = ndgrid(1:nChunks, 1:nCues);
pairs = [cc(:), uu(:)];
nPairs = size(pairs, 1);
P = zeros(n, 2);
for s = 1:ceil(n / nPairs)
    rows = (s-1)*nPairs + (1:nPairs);
    rows = rows(rows <= n);
    sweep = pairs(randperm(nPairs), :);
    P(rows, :) = sweep(1:numel(rows), :);
end
end
