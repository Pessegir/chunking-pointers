%% ColorWheel response for the main phase
%
% Adapted from code/learningPhase/discreteColorWheel.m. The learning-phase
% version derives the target from ChunkRand/CueIndex; here the target is already
% resolved by encoding_main as TargetColor / TargetPoolIdx, because the cued
% item may belong to either the chunk or the nonchunk triplet.
%
% Leaves: response, ResponseCheck, rt, respondedColorIndex

Screen('FillRect', window, grey);
if showHexagon, Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); end % Draw the Hexagon

% Shuffle the wheel so segment position carries no information across trials
ColorCells_shuffled = [ColorPool (1:size(ColorPool,1))'];
ColorCells_shuffled = ColorCells_shuffled(randperm(size(ColorCells_shuffled, 1)), :);

nSegments = size(ColorCells_shuffled, 1);   % 12
segArc = 360 / nSegments;                   % 30 degrees

SetMouse(xCenter, yCenter, window);
ShowCursor();
[curX, curY] = GetMouse(window);

[~, ResponseOnset] = Screen('Flip', window);
eyeTrackMessage(eyeTrack, 'RESPONSE_ONSET');

buttons = [];
while ~any(buttons)
    [curX, curY, buttons] = GetMouse(window);
    curAngle = GetPolarCoordinates(curX, curY, xCenter, yCenter);
    if showHexagon, Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); end % Draw the Hexagon

    for i = 1:nSegments
        thisColor = ColorCells_shuffled(i, 1:3);

        angle1 = deg2rad((i - 1) * segArc);
        angle2 = deg2rad(i * segArc);

        nPoints = 100;  % Resolution of the arc
        angles = linspace(angle1, angle2, nPoints);

        xArc = xCenter + cos(angles) * colorWheelRadius;
        yArc = yCenter + sin(angles) * colorWheelRadius;

        for j = 1:(length(xArc)-1)
            Screen('DrawLine', window, thisColor, ...
                xArc(j), yArc(j), xArc(j+1), yArc(j+1), 4);
        end
    end

    % Determine the segment the mouse is pointing at
    segmentIndex = floor(mod(curAngle, 360) / segArc) + 1;
    SegmentColor = ColorCells_shuffled(segmentIndex, 1:3);

    % Preview the current choice at the centre and at the cued location
    Screen('DrawDots', window, [xCenter; yCenter], dotSizePix, SegmentColor, [], 3);

    dotXpos = xPosVector(secondCorner);
    dotYpos = yPosVector(secondCorner);
    Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, SegmentColor, [], 3);

    [dotX1, dotY1] = polar2xy(curAngle, colorWheelRadius-5,  xCenter, yCenter);
    [dotX2, dotY2] = polar2xy(curAngle, colorWheelRadius+15, xCenter, yCenter);
    Screen('DrawLine', window, [0 0 0], dotX1, dotY1, dotX2, dotY2, lineWidth);

    Screen('Flip', window);
end

% Wait for release of mouse button
while any(buttons), [~,~,buttons] = GetMouse(window); end
endResp = GetSecs;
rt = endResp - ResponseOnset;
startResp = ResponseOnset;
HideCursor();

respondedColorIndex = ColorCells_shuffled(segmentIndex, 4);  % pool index 1-12
response = respondedColorIndex;
ResponseCheck = double(respondedColorIndex == TargetPoolIdx);


%% Functions

function [angle, radius] = GetPolarCoordinates(h,v,centerH,centerV)
  % get polar coordinates
  hdist   = h-centerH;
  vdist   = v-centerV;
  radius    = sqrt(hdist.*hdist + vdist.*vdist)+eps;

  % determine angle using cosine (hyp will never be zero)
  angle = acos(hdist./radius)./pi*180;

  % correct angle depending on quadrant
  angle(hdist == 0 & vdist > 0) = 90;
  angle(hdist == 0 & vdist < 0) = 270;
  angle(vdist == 0 & hdist > 0) = 0;
  angle(vdist == 0 & hdist < 0) = 180;
  angle(hdist < 0 & vdist < 0)=360-angle(hdist < 0 & vdist < 0);
  angle(hdist > 0 & vdist < 0)=360-angle(hdist > 0 & vdist < 0);
end

% ----------------------------------------------------------
function [x, y] = polar2xy(angle,radius,centerH,centerV)
  x = round(centerH + radius.*cosd(angle));
  y = round(centerV + radius.*sind(angle));
end
