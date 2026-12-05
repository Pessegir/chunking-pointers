% Parameters for drawing (ensure xPosVector, yPosVector, PolyColor, PolyLineWidth, dotNumber, ChunkCornerSet, ChunkColorSet, dotSizePix, lineWidth are defined)
% Chunk count and layout are derived from ChunkCornerSet, so this works
% unchanged if the number of chunks changes.
nChunks = size(ChunkCornerSet, 1);
chunkSpacing = 300;
chunkScale = 0.7;

% Base positions of chunk centers, spread symmetrically about the screen centre.
% For 2 chunks this gives [-150, +150].
chunkOffsets = ((1:nChunks) - (nChunks+1)/2) * chunkSpacing;

for ChunkRand = 1:nChunks
    % Define center position for this chunk (centered vertically)
    chunkCenterX = xCenter + chunkOffsets(ChunkRand);
    chunkCenterY = yCenter-150;
    
    % --- Draw hexagon ---
    scaledHexX = xPosVector * chunkScale + chunkCenterX;
    scaledHexY = yPosVector * chunkScale + chunkCenterY;
    Screen('FramePoly', window, PolyColor, [scaledHexX; scaledHexY]', PolyLineWidth);
    
    % --- Draw 3 dots on chunk corners ---
    for i = 1:dotNumber
        % Get dot position based on chunk's assigned corners
        cornerIdx = ChunkCornerSet(ChunkRand, i);
        dotX = xPosVector(cornerIdx) * chunkScale + chunkCenterX;
        dotY = yPosVector(cornerIdx) * chunkScale + chunkCenterY;
        
        % Get dot color for this specific dot
        dotColor = ChunkColorSet{ChunkRand}(i,:);
        
        % Draw colored dot
        Screen('DrawDots', window, [dotX; dotY], dotSizePix, dotColor, [], 3);
    end
end


% Flip the screen to show text and all graphics
Screen('Flip', window);

