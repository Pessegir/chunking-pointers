function [ChunkColorSet, paletteHues] = generateIsoluminantPalette(Lstar, Cstar, outFile, verbose)
%GENERATEISOLUMINANTPALETTE  Build a 12-colour isoluminant CIE L*a*b* palette.
%
%   ChunkColorSet = generateIsoluminantPalette(Lstar, Cstar, outFile, verbose)
%
%   Twelve hues spaced 30 degrees apart on a circle of constant lightness
%   L* and constant chroma C* in CIE L*a*b*, converted to sRGB. Because L* is
%   fixed, all twelve have the same CIE lightness, which removes the display
%   luminance confound from the pupillometry.
%
%   Defaults: Lstar = 60, Cstar = 38. Those were chosen because every hue at
%   that combination lands inside the sRGB gamut - push C* much higher and the
%   blues and greens clip, which silently breaks isoluminance.
%
%   Output shape matches stimuli/ChunkColorSet_new.mat: a 1x4 cell of 3x3
%   matrices, i.e. the 12-colour pool in the layout the experiment expects.
%
%   Conversions are done in-line (no Image Processing Toolbox needed) so this
%   runs anywhere the experiment runs.

if nargin < 1 || isempty(Lstar),   Lstar = 60;  end
if nargin < 2 || isempty(Cstar),   Cstar = 38;  end
if nargin < 3,                     outFile = ''; end
if nargin < 4 || isempty(verbose), verbose = true; end

nColors = 12;
hues = (0:nColors-1) * (360/nColors);   % 30 deg apart

lab = zeros(nColors, 3);
for k = 1:nColors
    lab(k,:) = [Lstar, Cstar*cosd(hues(k)), Cstar*sind(hues(k))];
end

[rgb, clipped] = lab2srgb(lab);

%% Report
if verbose
    fprintf('\n=== Isoluminant palette: L* = %g, C* = %g ===\n', Lstar, Cstar);
    fprintf('%3s %6s %8s %8s   %-22s %8s %6s\n', ...
            'i', 'hue', 'a*', 'b*', 'sRGB (0-1)', 'relLum', 'clip');
    relLum = 0.2126*rgb(:,1) + 0.7152*rgb(:,2) + 0.0722*rgb(:,3);
    for k = 1:nColors
        fprintf('%3d %6.0f %8.1f %8.1f   [%.3f %.3f %.3f] %8.3f %6d\n', ...
                k, hues(k), lab(k,2), lab(k,3), rgb(k,:), relLum(k), clipped(k));
    end

    fprintf('\nsRGB relative luminance: min %.3f  max %.3f  range %.3f  sd %.4f\n', ...
            min(relLum), max(relLum), max(relLum)-min(relLum), std(relLum));
    fprintf('(the CURRENT pool spans 0.072-0.919, range 0.847, sd 0.263)\n');

    % Discriminability between every pair, CIE76 in Lab (L* is constant, so this
    % is just the a*b* distance). CIE76 dE of 2.3 is the classic JND.
    d = inf(nColors);
    for i = 1:nColors
        for j = 1:nColors
            if i ~= j
                d(i,j) = norm(lab(i,:) - lab(j,:));
            end
        end
    end
    fprintf('\nPairwise CIE76 dE:  min %.1f (adjacent hues)  max %.1f (opposite hues)\n', ...
            min(d(:)), max(d(d<inf)));
    fprintf('JND is ~2.3, so the closest pair is %.0fx the JND.\n', min(d(:))/2.3);

    if any(clipped)
        fprintf('\n*** WARNING: %d colour(s) clipped at the sRGB gamut boundary.\n', sum(clipped));
        fprintf('    Those are NOT isoluminant any more. Lower C* and regenerate.\n');
    else
        fprintf('\nAll %d colours are inside the sRGB gamut - isoluminance holds.\n', nColors);
    end
end

%% Pack into the 1x4 cell of 3x3 layout the experiment expects
%  ColorCells is rebuilt from this as ChunkColorSet{mod(i,4)+1}(floor(i/4)+1,:),
%  so filling the cells column-wise keeps hues spread across the pool.
ChunkColorSet = cell(1, 4);
paletteHues = zeros(nColors, 1);
for c = 1:4
    idx = (c-1)*3 + (1:3);
    ChunkColorSet{c} = rgb(idx, :);
    paletteHues(idx) = hues(idx);
end

% paletteHues is indexed the same way ColorMatrix is built in
% experimentalSettings.m, so poolIdx -> hue angle is a direct lookup. The
% continuous response wheel needs this to score angular error.
paletteLstar = Lstar;
paletteCstar = Cstar;

if ~isempty(outFile)
    % Write MATLAB v7 format explicitly. Octave's default save format is not
    % readable by MATLAB, and the experiment must load this either way.
    if exist('OCTAVE_VERSION', 'builtin')
        save('-v7', outFile, 'ChunkColorSet', 'paletteHues', 'paletteLstar', 'paletteCstar');
    else
        save(outFile, 'ChunkColorSet', 'paletteHues', 'paletteLstar', 'paletteCstar', '-v7');
    end
    if verbose
        fprintf('\nSaved to %s\n', outFile);
    end
end
end

% -------------------------------------------------------------------------
function [rgb, clipped] = lab2srgb(lab)
% CIE L*a*b* (D65) -> linear RGB -> sRGB, with gamut clipping flagged.

% --- Lab to XYZ ---
white = [0.95047, 1.00000, 1.08883];   % D65
fy = (lab(:,1) + 16) / 116;
fx = fy + lab(:,2) / 500;
fz = fy - lab(:,3) / 200;

finv = @(t) (t.^3 > 0.008856) .* (t.^3) + (t.^3 <= 0.008856) .* ((t - 16/116) / 7.787);
xyz = [finv(fx)*white(1), finv(fy)*white(2), finv(fz)*white(3)];

% --- XYZ to linear sRGB ---
M = [ 3.2404542 -1.5371385 -0.4985314; ...
     -0.9692660  1.8760108  0.0415560; ...
      0.0556434 -0.2040259  1.0572252];
lin = xyz * M';

clipped = any(lin < -1e-6 | lin > 1+1e-6, 2);
lin = min(max(lin, 0), 1);

% --- linear to sRGB gamma ---
rgb = (lin <= 0.0031308) .* (12.92 * lin) + ...
      (lin >  0.0031308) .* (1.055 * lin.^(1/2.4) - 0.055);
rgb = min(max(rgb, 0), 1);
end
