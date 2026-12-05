% Parameters for drawing (ensure xPosVector, yPosVector, PolyColor, PolyLineWidth, dotNumber, ChunkCornerSet, dotSizePix, lineWidth are defined)
chunkSpacing = 300;
chunkScale = 0.7;

% Base positions of chunk centers (left to right) - keep graphics in middle
chunkOffsets = [-5, -3.5, -2, -0.5] * chunkSpacing;

for ChunkRand = 1:4
    % Define center position for this chunk (centered vertically)
    chunkCenterX = xCenter + chunkOffsets(ChunkRand)+(xCenter/7.5);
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

