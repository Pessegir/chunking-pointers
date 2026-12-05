%% ColorWheel
CuedColor = ChunkColorSet{ChunkRand}(CueIndex,:);
CueIndexes = [1,2,3];
randCuedIndexes = setdiff(CueIndexes, CueIndex);
randCue = randi(2);
randCuedIndex = randCuedIndexes(randCue);

Screen('FillRect', window, grey);
colorWheelRect = [xCenter - colorWheelRadius, yCenter - colorWheelRadius, xCenter + colorWheelRadius, yCenter + colorWheelRadius];

Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon 

%{
for i = 1:dotNumber
    dotXpos = xPosVector(ChunkCornerSet(ChunkRand, i));
    dotYpos = yPosVector(ChunkCornerSet(ChunkRand, i));
    circleR = [dotXpos - dotSizePix/2, dotYpos - dotSizePix/2, dotXpos + dotSizePix/2, dotYpos + dotSizePix/2];
    if ismember(i, randCuedIndexes)
        dotColor = ChunkColorSet{ChunkRand}(i,:);
        Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);
    end    
    %Screen('FrameOval', window, black, circleR, lineWidth);
    
end
%}
% Shuffle ColorCells and create the shuffled color mapping
ColorCells_shuffled = ColorCells_shuffled(randperm(size(ColorCells_shuffled, 1)), :);
colorOrder = ColorCells_shuffled(:, 4); % Extract the shuffled order of indices (1-12)

%{
for i = 1:12
    % Get color
    thisColor = ColorCells_shuffled(i, 1:3);

    % Angle range for this segment (in radians)
    angle1 = deg2rad((i - 1) * 30);
    angle2 = deg2rad(i * 30);

    % Arc points for this segment
    nPoints = 100;  % Resolution of the arc
    angles = linspace(angle1, angle2, nPoints);

    % Arc coordinates
    xArc = xCenter + cos(angles) * colorWheelRadius;
    yArc = yCenter + sin(angles) * colorWheelRadius;

    % Draw line segments connecting arc points in this section
    for j = 1:(length(xArc)-1)
        Screen('DrawLine', window, thisColor, ...
            xArc(j), yArc(j), xArc(j+1), yArc(j+1), 8);  % 2 = line width
    end
end
%}
SetMouse(xCenter, yCenter, window);
ShowCursor();
[curX,curY] = GetMouse(window);
%{
while (curX == xCenter && curY == yCenter)
  [curX,curY] = GetMouse(window);
end
%}
[~, ResponseOnset] = Screen('Flip', window);    

buttons = [];
oldAngle = -1;
while ~any(buttons)
    [curX,curY, buttons] = GetMouse(window);
    curAngle = GetPolarCoordinates(curX,curY,xCenter,yCenter);
    Screen('FramePoly', window, PolyColor, [xPosVector; yPosVector]', PolyLineWidth); % Draw the Hexagon

    for i = 1:12
        % Get color
        thisColor = ColorCells_shuffled(i, 1:3);

        % Angle range for this segment (in radians)
        angle1 = deg2rad((i - 1) * 30);
        angle2 = deg2rad(i * 30);

        % Arc points for this segment
        nPoints = 100;  % Resolution of the arc
        angles = linspace(angle1, angle2, nPoints);

        % Arc coordinates
        xArc = xCenter + cos(angles) * colorWheelRadius;
        yArc = yCenter + sin(angles) * colorWheelRadius;

        % Draw line segments connecting arc points in this section
        for j = 1:(length(xArc)-1)
            Screen('DrawLine', window, thisColor, ...
                xArc(j), yArc(j), xArc(j+1), yArc(j+1), 4);  % 2 = line width
        end
    end


    % Determine the segment index (0 to 11)
    segmentIndex = floor(mod(curAngle, 360) / 30)+1;


    ColorSegmentIndex = segmentIndex;
    SegmentColor = ColorCells_shuffled(ColorSegmentIndex, 1:3); % Corrected line
    Screen('DrawDots', window, [xCenter; yCenter], dotSizePix, SegmentColor, [], 3);

    for i = 1:dotNumber
        dotXpos = xPosVector(ChunkCornerSet(ChunkRand, i));
        dotYpos = yPosVector(ChunkCornerSet(ChunkRand, i));
        circleR = [dotXpos - dotSizePix/2, dotYpos - dotSizePix/2, dotXpos + dotSizePix/2, dotYpos + dotSizePix/2];

        if ismember(i, randCuedIndexes)
            dotColor = ChunkColorSet{ChunkRand}(i,:);
            Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);
        end    

        if i == CueIndex
            dotColor = SegmentColor;
            Screen('DrawDots', window, [dotXpos; dotYpos], dotSizePix, dotColor, [], 3);
        end
        % Screen('FrameOval', window, black, circleR, lineWidth); % Draws a
        % circle around the colors

    end


  [dotX1, dotY1] = polar2xy(curAngle,colorWheelRadius-5,xCenter,yCenter);
  [dotX2, dotY2] = polar2xy(curAngle,colorWheelRadius+15,xCenter,yCenter);
  % Draw frame and dot
  Screen('DrawLine', window, [0 0 0], dotX1, dotY1, dotX2, dotY2, lineWidth);
  

  %{
  % Optionally display the segment index for debugging
  DrawFormattedText(window, sprintf('Segment: %d', segmentIndex), 'center', yCenter + hexRadius + 20, black);
  DrawFormattedText(window, 'Click to select color', 'center', 100, black);
  %}  
  Screen('Flip', window);
  oldAngle = curAngle;
end
% Wait for release of mouse button
while any(buttons), [~,~,buttons] = GetMouse(window); end
responseOffset = GetSecs;
rt = responseOffset - ResponseOnset; 
HideCursor();


response = SegmentColor;
respondedColorIndex = find(cellfun(@(c) isequal(c, SegmentColor), ColorCells));

cuedColorIndex = find(cellfun(@(c) isequal(c, CuedColor), ColorCells)); % Check this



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
% This function takes Cartesian coordinates (h, v) and the coordinates of a center
% point (centerH, centerV) as input and converts them into polar coordinates:
% 'radius' (the distance from the center) and 'angle' (in degrees).
% It calculates the horizontal and vertical distances from the center, then uses
% the Pythagorean theorem to find the radius. The initial angle is calculated
% using the arccosine of the normalized horizontal distance. Finally, it adjusts
% the angle based on the quadrant of the point relative to the center to ensure
% the angle is correctly represented in the range of 0 to 360 degrees.

% ----------------------------------------------------------
function [x, y] = polar2xy(angle,radius,centerH,centerV)
  x = round(centerH + radius.*cosd(angle));
  y = round(centerV + radius.*sind(angle));
end
% This function takes polar coordinates ('angle' in degrees and 'radius') and the
% coordinates of a center point ('centerH', 'centerV') as input and converts them
% back into Cartesian coordinates ('x', 'y'). It uses trigonometric functions
% (cosine for the x-coordinate and sine for the y-coordinate) to determine the
% offset from the center based on the angle and radius. The result is rounded
% to the nearest integer.