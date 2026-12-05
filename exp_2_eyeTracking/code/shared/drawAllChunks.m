% Draw every learned chunk side by side, as a reminder screen.
% Requires: xPosVector, yPosVector, xCenter, yCenter, hexRadius, PolyColor,
%           PolyLineWidth, dotNumber, ChunkCornerSet, ChunkColorSet, dotSizePix.
%
% Everything scales with hexRadius, which itself scales with screen width, so
% the layout is correct on any monitor.
%
% NOTE ON THE COORDINATE BUG THIS FIXES: xPosVector/yPosVector already have
% xCenter/yCenter added in. The previous version scaled them directly
% (`xPosVector * chunkScale + chunkCenterX`), which re-added 0.7 * xCenter to
% every point and pushed the whole row far to the right - on a 1920 screen the
% chunks landed at x = 1482 and 1782 instead of 810 and 1110. The r0012
% original hid this with hand-tuned offsets ([-5 -3.5 -2 -0.5] * 300 plus an
% xCenter/7.5 nudge) that only happened to work at one resolution. The centre
% must be subtracted before scaling and added back afterwards.

nChunks = size(ChunkCornerSet, 1);
chunkScale = 0.7;

scaledRadius = hexRadius * chunkScale;
chunkSpacing = scaledRadius * 2.4;   % centre to centre, leaves a clear gap

% Shrink everything if the row would not fit across the screen
rowWidth = (nChunks - 1) * chunkSpacing + 2 * scaledRadius;
maxWidth = screenXpixels * 0.9;
if rowWidth > maxWidth
    shrink = maxWidth / rowWidth;
    chunkScale = chunkScale * shrink;
    scaledRadius = scaledRadius * shrink;
    chunkSpacing = chunkSpacing * shrink;
end

% Chunk centres, spread symmetrically about the screen centre
chunkOffsets = ((1:nChunks) - (nChunks+1)/2) * chunkSpacing;

% Vertical placement. Every caller draws its instruction text first, starting at
% yCenter-400 and running several lines down (BlockInterval_text is the longest
% at ~8 lines, reaching roughly yCenter-60). The chunk row therefore sits in the
% LOWER half of the screen so it never lands on top of the text.
chunkCenterY = yCenter + screenYpixels * 0.18;

% Keep the row on screen if the hexagons are large
bottomMargin = screenYpixels * 0.03;
if chunkCenterY + scaledRadius > screenYpixels - bottomMargin
    chunkCenterY = screenYpixels - bottomMargin - scaledRadius;
end

for ChunkRand = 1:nChunks
    chunkCenterX = xCenter + chunkOffsets(ChunkRand);

    % --- Draw hexagon ---
    scaledHexX = (xPosVector - xCenter) * chunkScale + chunkCenterX;
    scaledHexY = (yPosVector - yCenter) * chunkScale + chunkCenterY;
    Screen('FramePoly', window, PolyColor, [scaledHexX; scaledHexY]', PolyLineWidth);

    % --- Draw the chunk's dots on its own corners ---
    for i = 1:dotNumber
        cornerIdx = ChunkCornerSet(ChunkRand, i);
        dotX = (xPosVector(cornerIdx) - xCenter) * chunkScale + chunkCenterX;
        dotY = (yPosVector(cornerIdx) - yCenter) * chunkScale + chunkCenterY;

        dotColor = ChunkColorSet{ChunkRand}(i,:);

        Screen('DrawDots', window, [dotX; dotY], dotSizePix * chunkScale, dotColor, [], 3);
    end
end


% Flip the screen to show text and all graphics
Screen('Flip', window);
