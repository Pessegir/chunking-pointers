function eyeTrackLogGeometry(eyeTrack, xPosVector, yPosVector, xCenter, yCenter, hexRadius, ChunkConfig)
%EYETRACKLOGGEOMETRY  Write the display layout into the EDF header.
%
%   The hexagon vertices are rotated per participant, so gaze data cannot be
%   scored into areas of interest without knowing where the vertices actually
%   were. Logging them once at the start makes each EDF self-contained.
%
%   Messages written:
%       HEX_CENTER <x> <y>
%       HEX_RADIUS <r>
%       VERTEX_POS <i> <x> <y>              for i = 1..6
%       ROTATION_OFFSET <k>
%       CHUNK_CORNERS <chunk> <v1> <v2> <v3>
%
%   A no-op when eye tracking is disabled or failed to initialize.

if ~eyeTrack.enabled || ~eyeTrack.initialized
    return
end

eyeTrackMessage(eyeTrack, 'HEX_CENTER %d %d', round(xCenter), round(yCenter));
eyeTrackMessage(eyeTrack, 'HEX_RADIUS %d', round(hexRadius));

% xPosVector/yPosVector hold 7 points (the last closes the polygon); only the
% first 6 are real vertices.
for v = 1:6
    eyeTrackMessage(eyeTrack, 'VERTEX_POS %d %d %d', v, round(xPosVector(v)), round(yPosVector(v)));
end

if nargin >= 7 && ~isempty(ChunkConfig)
    eyeTrackMessage(eyeTrack, 'ROTATION_OFFSET %d', ChunkConfig.rotationOffset);
    for c = 1:size(ChunkConfig.ChunkCornerSet, 1)
        % Pass the three vertices as separate scalars. Handing the 1x3 row
        % straight in made it a single vector argument, which the Eyelink mex
        % rejects.
        v = ChunkConfig.ChunkCornerSet(c, :);
        eyeTrackMessage(eyeTrack, 'CHUNK_CORNERS %d %d %d %d', c, v(1), v(2), v(3));
    end
end
end
