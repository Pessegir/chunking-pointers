function SE = figs_eye(subj)
% Eye-tracking figures: data quality, gaze heatmaps, AOI dwell, proportion
% over time, scanpaths, pupil and microsaccades.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
s = fig_style(); H = fig_helpers();
Tb = load(fullfile(P.resDir, sprintf('trials_sbj%s.mat', P.subj))); T = Tb.T;
Rb = load(fullfile(P.resDir, sprintf('measures_sbj%s.mat', P.subj))); R = Rb.R;
Mb = load(fullfile(P.resDir, sprintf('microsacc_sbj%s.mat', P.subj))); MS = Mb.MS;
Db = load(fullfile(P.resDir, sprintf('drift_sbj%s.mat', P.subj))); D = Db.D;
g = R.geom; tr = T.main; Q = T.qual; meta = R.meta;
fprintf('=== eye-tracking figures, subject %s ===\n', P.subj);
SE = struct();

%% ---------------------------------------------- Fig 5: data quality
f = H.newfig(23, 13);
tl = tiledlayout(f, 2, 3, 'Padding','compact','TileSpacing','compact');

ax = nexttile(tl);
plot(ax, Q.trial, Q.pctValid, '-', 'Color', s.col.blue, 'LineWidth', 1.2); hold(ax,'on');
yline(ax, 70, '--', 'reject', 'Color', s.col.red, 'FontSize',8);
xlabel(ax,'trial'); ylabel(ax,'valid gaze samples (%)'); ylim(ax,[0 101]);
title(ax, sprintf('Tracking loss: median %.1f%%', median(Q.pctValid)));

ax = nexttile(tl);
histogram(ax, Q.nBlink, -0.5:1:max(Q.nBlink)+0.5, 'FaceColor', s.col.green, 'EdgeColor','w');
xlabel(ax,'blinks per trial'); ylabel(ax,'trials');
title(ax, sprintf('Blinks: %.2f/trial, median %.0f ms', mean(Q.nBlink), ...
    median(Q.medBlinkDur,'omitnan')));

ax = nexttile(tl);
scatter(ax, D.dxDeg, D.dyDeg, 18, D.tSess, 'filled'); hold(ax,'on');
th = linspace(0,2*pi,100);
for r = [1 2]
    plot(ax, r*cos(th), r*sin(th), '-', 'Color', [0 0 0 0.25]);
end
plot(ax, 0, 0, 'k+', 'MarkerSize', 10, 'LineWidth', 1.2);
quiver(ax, 0, 0, D.meanVectorDeg(1), D.meanVectorDeg(2), 0, 'Color', s.col.red, ...
    'LineWidth', 2, 'MaxHeadSize', 2);
axis(ax,'equal'); set(ax,'YDir','reverse');
xlabel(ax,'horizontal offset (deg)'); ylabel(ax,'vertical offset (deg)');
c = colorbar(ax); c.Label.String = 'minutes into session';
title(ax, sprintf('Baseline offset: bias %.2f deg', D.meanVectorMag));

ax = nexttile(tl);
plot(ax, D.tSess, D.dxDeg, '.', 'Color', s.col.blue, 'MarkerSize', 8); hold(ax,'on');
plot(ax, D.tSess, D.dyDeg, '.', 'Color', s.col.orange, 'MarkerSize', 8);
xx = linspace(0, max(D.tSess), 10);
plot(ax, xx, polyval([D.driftPerMin(1) mean(D.dxDeg,'omitnan')-D.driftPerMin(1)*mean(D.tSess,'omitnan')], xx), ...
    '-', 'Color', s.col.blue, 'LineWidth', 1.5);
yline(ax, 0, '-', 'Color', [0 0 0 0.3]);
xlabel(ax,'minutes into session'); ylabel(ax,'offset (deg)');
legend(ax, {'horizontal','vertical'}, 'Box','off','Location','best');
title(ax, sprintf('Drift: x r = %+.2f (p = %.1e)', D.rTimeX, D.pTimeX));

ax = nexttile(tl);
bar(ax, Q.trial, Q.nMsgLost, 'FaceColor', s.col.red, 'EdgeColor','none');
xlabel(ax,'trial'); ylabel(ax,'messages lost');
title(ax, sprintf('EDF message loss: %d total', sum(Q.nMsgLost)));

ax = nexttile(tl);
histogram(ax, MS.events.ampDeg, 0:0.05:1, 'FaceColor', s.col.purple, 'EdgeColor','w');
xlabel(ax,'microsaccade amplitude (deg)'); ylabel(ax,'count');
title(ax, sprintf('%d microsaccades, median %.2f deg', height(MS.events), ...
    median(MS.events.ampDeg)));
title(tl, sprintf('Data quality - subject %s', P.subj), 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig05_quality.png'));

SE.quality = struct('medValid', median(Q.pctValid), 'nBlink', mean(Q.nBlink), ...
    'driftBiasDeg', D.meanVectorMag, 'msgLost', sum(Q.nMsgLost));

%% ------------------------------------------- Fig 6: gaze heatmaps
winNames = {'encoding','retention','cue1','cueInterval','cue2','response'};
f = H.newfig(24, 9);
tl = tiledlayout(f, 2, 3, 'Padding','compact','TileSpacing','compact');
for k = 1:numel(winNames)
    ax = nexttile(tl);
    [X, Y] = gatherGaze(tr, R, winNames{k});
    drawHeat(ax, X, Y, g);
    title(ax, sprintf('%s  (%d k samples)', winNames{k}, round(numel(X)/1000)), ...
        'FontSize', 10);
end
title(tl, sprintf('Gaze density by trial window - subject %s (drift corrected, sqrt scale)', ...
    P.subj), 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig06_heatmaps.png'));

%% ------------------------- Fig 7: heatmap split by probed item type
f = H.newfig(24, 13);
tl = tiledlayout(f, 2, 3, 'Padding','compact','TileSpacing','compact');
splits = { 'chunk probed',    meta.probedIsChunk == 1
           'non-chunk probed', meta.probedIsChunk == 0
           'six items',        meta.encodingType == 1 };
for r = 1:2
    wn = {'retention','cueInterval'}; wn = wn{r};
    for c = 1:3
        ax = nexttile(tl);
        [X, Y] = gatherGaze(tr(splits{c,2}), R, wn);
        drawHeat(ax, X, Y, g);
        title(ax, sprintf('%s / %s', wn, splits{c,1}), 'FontSize', 9);
    end
end
title(tl, 'Gaze density, memory windows only (display is blank)', 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig07_heatmaps_split.png'));

%% ------------------------------------------- Fig 8: AOI dwell time
f = H.newfig(24, 9);
tl = tiledlayout(f, 1, 2, 'Padding','compact','TileSpacing','compact');
cats = R.cats; win = R.win;
keep = [1 2 3 4 5 6];                       % drop 'elsewhere' from the bars
ax = nexttile(tl);
Dw = squeeze(mean(R.dwell(:,:,keep), 1, 'omitnan'));
b = bar(ax, Dw, 'stacked', 'EdgeColor','w');
for i = 1:numel(keep), b(i).FaceColor = s.order(i,:); end
set(ax,'XTick',1:numel(win),'XTickLabel',{win.name});
ylabel(ax,'proportion of window'); ylim(ax,[0 1]);
legend(ax, cats(keep), 'Location','eastoutside','Box','off');
title(ax,'Dwell by AOI category');

ax = nexttile(tl);
w = find(strcmp({win.name},'cueInterval'));
grpNames = {'chunk probed','non-chunk probed'};
sel = {meta.probedIsChunk==1, meta.probedIsChunk==0};
V = nan(2, numel(keep));
for i = 1:2, V(i,:) = mean(R.dwell(sel{i},w,keep), 1, 'omitnan'); end
b = bar(ax, V, 'grouped', 'EdgeColor','w');
for i = 1:numel(keep), b(i).FaceColor = s.order(i,:); end
set(ax,'XTick',1:2,'XTickLabel',grpNames);
ylabel(ax,'proportion of cue interval');
title(ax,'Cue interval, by probed item type');
title(tl, 'AOI dwell time', 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig08_dwell.png'));

SE.dwell = array2table(squeeze(mean(R.dwell,1,'omitnan')), ...
    'VariableNames', cats, 'RowNames', {win.name});

%% ------------------------------- Fig 9: proportion over time
f = H.newfig(24, 8);
tl = tiledlayout(f, 1, 3, 'Padding','compact','TileSpacing','compact');
potWins = {'encoding','retention','cueInterval'};
showCats = [1 3 5 6];                        % probed, chunkMate, empty, centre
for k = 1:numel(potWins)
    ax = nexttile(tl); hold(ax,'on');
    w = find(strcmp({win.name}, potWins{k}));
    Pm = R.POT{w};
    t = ((1:size(Pm,2)) - 0.5) * R.opt.binMs;
    hh = gobjects(1, numel(showCats));
    for ci = 1:numel(showCats)
        m = mean(Pm(:,:,showCats(ci)), 1, 'omitnan');
        e = std(Pm(:,:,showCats(ci)), 0, 1, 'omitnan') ./ sqrt(sum(~isnan(Pm(:,:,1)),1));
        hh(ci) = H.shade(ax, t, m, e, s.order(ci,:));
    end
    xlabel(ax,'ms from window onset'); ylabel(ax,'proportion of trials');
    xlim(ax,[0 max(t)]); ylim(ax,[0 1]);
    title(ax, potWins{k});
    if k == 1
        legend(ax, hh, cats(showCats), 'Box','off','Location','northeast');
    end
end
title(tl, 'Proportion of trials with gaze in each AOI, over time', 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig09_proportion_over_time.png'));

%% --------------------------------------------- Fig 10: scanpaths
f = H.newfig(24, 10);
tl = tiledlayout(f, 2, 4, 'Padding','compact','TileSpacing','compact');
pick = round(linspace(1, numel(tr), 8));
for k = 1:8
    ax = nexttile(tl);
    drawScanpath(ax, tr(pick(k)), R, g, s);
end
title(tl, 'Example scanpaths, encoding to response (dot size = fixation duration)', ...
    'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig10_scanpaths.png'));

%% --------------------------------------------- Fig 11: pupil
f = H.newfig(24, 13);
tl = tiledlayout(f, 2, 3, 'Padding','compact','TileSpacing','compact');
t = R.pupilT;
evLines = @(ax) arrayfun(@(v) xline(ax, v, ':', 'Color', [0 0 0 0.35]), [0 2000 2800 2950 3750]);

conds = {
  'set size',     {meta.encodingType==1, meta.encodingType==2, meta.encodingType==3}, ...
                  {'6 mixed','3 chunk','3 non-chunk'}
  'probed item',  {meta.probedIsChunk==1, meta.probedIsChunk==0}, {'chunk','non-chunk'}
  'cue count',    {meta.cueCount==1, meta.cueCount==2}, {'one cue','two cues'}
  'accuracy',     {meta.correct==1, meta.correct==0}, {'correct','incorrect'}
  'transition',   {meta.transitionType==0, meta.transitionType==1, meta.transitionType==2}, ...
                  {'one-cue','within-set','across-set'}
};
for r = 1:size(conds,1)
    ax = nexttile(tl); hold(ax,'on');
    [lab, sel, names] = conds{r,:};
    hh = gobjects(1, numel(sel));
    for i = 1:numel(sel)
        Y = R.pupil(sel{i}, :);
        m = mean(Y, 1, 'omitnan');
        e = std(Y, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(Y),1));
        hh(i) = H.shade(ax, t, m, e, s.order(i,:));
    end
    evLines(ax); yline(ax, 0, '-', 'Color', [0 0 0 0.3]);
    xlabel(ax,'ms from encoding onset'); ylabel(ax,'pupil change (a.u., area)');
    xlim(ax,[min(t) max(t)]);
    legend(ax, hh, names, 'Box','off','Location','northwest','FontSize',8);
    title(ax, lab);
end

% Luminance covariate. The isoluminant palette should make this nearly a
% constant - if it is, the pupil differences above cannot be a light reflex.
ax = nexttile(tl);
w = t >= 500 & t <= 2000;
pupEnc = mean(R.pupil(:,w), 2, 'omitnan');
lum = meta.lumEncoding;
scatter(ax, lum, pupEnc, 20, s.col.blue, 'filled','MarkerFaceAlpha',0.5);
hold(ax,'on');
ok = ~isnan(lum) & ~isnan(pupEnc);
rng_ = max(lum) - min(lum);
if sum(ok) > 5
    bb = polyfit(lum(ok), pupEnc(ok), 1);
    xx = linspace(min(lum), max(lum), 10);
    plot(ax, xx, polyval(bb, xx), '-', 'Color', s.col.red, 'LineWidth',1.5);
    [rr, pp] = corr(lum(ok), pupEnc(ok));
    title(ax, sprintf('luminance range %.4f (%.2f%%)\nr = %+.2f, p = %.3f', ...
        rng_, 100*rng_/mean(lum,'omitnan'), rr, pp), 'FontSize', 9);
    SE.lumPupil = struct('r', rr, 'p', pp, 'range', rng_, ...
        'pctRange', 100*rng_/mean(lum,'omitnan'));
end
xlabel(ax,'encoding display luminance (linear)'); ylabel(ax,'mean pupil 500-2000 ms');
title(tl, 'Pupil, baseline-corrected to the pre-encoding fixation', 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig11_pupil.png'));

%% ---------------------------------------- Fig 12: microsaccades
f = H.newfig(24, 8);
tl = tiledlayout(f, 1, 3, 'Padding','compact','TileSpacing','compact');

ax = nexttile(tl);
plot(ax, MS.rateT, MS.rateCue1, '-', 'Color', s.col.blue, 'LineWidth', 1.8); hold(ax,'on');
xline(ax, 0, '--', 'cue 1', 'Color', s.col.red, 'FontSize', 8);
xlabel(ax,'ms from first cue onset'); ylabel(ax,'microsaccade rate (Hz)');
title(ax,'Rate: inhibition and rebound');

ax = polaraxes(tl);
ax.Layout.Tile = 2;
E = MS.events;
inCI = strcmp(E.window,'cueInterval') & ~isnan(E.towardProbedDeg);
polarhistogram(ax, deg2rad(E.towardProbedDeg(inCI)), 16, ...
    'FaceColor', s.col.purple, 'EdgeColor','w');
title(ax, sprintf('Direction re: probed vertex\n(cue interval, n = %d)', sum(inCI)));

ax = nexttile(tl, 3);
scatter(ax, MS.events.ampDeg, MS.events.pvel, 12, s.col.grey, 'filled', ...
    'MarkerFaceAlpha', 0.4);
set(ax,'XScale','log','YScale','log');
xlabel(ax,'amplitude (deg)'); ylabel(ax,'peak velocity (deg/s)');
title(ax,'Main sequence');
title(tl, sprintf('Microsaccades - subject %s', P.subj), 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig12_microsaccades.png'));

SE.microsacc = MS.cueIntervalBias;
save(fullfile(P.resDir, sprintf('stats_eye_sbj%s.mat', P.subj)), 'SE');
end

% =======================================================================
function [X, Y] = gatherGaze(tr, R, winName)
w = find(strcmp({R.win.name}, winName));
X = []; Y = [];
for i = 1:numel(tr)
    a = tr(i);
    t0 = a.ev.(R.win(w).anchor);
    if isnan(t0), continue; end
    k = a.t >= t0 & a.t < t0 + R.win(w).dur & a.valid;
    if ~any(k), continue; end
    j = find([R.meta.trial] == a.trial, 1);
    dx = 0; dy = 0;
    if ~isempty(j) && size(R.drift.applied,1) >= j
        dx = R.drift.applied(j,1); dy = R.drift.applied(j,2);
    end
    X = [X; a.x(k) - dx]; Y = [Y; a.y(k) - dy]; %#ok<AGROW>
end
end

function drawHeat(ax, X, Y, g)
% Zoomed to the stimulus area - the rest of the screen is empty and only
% shrinks the part that matters. Density is shown on a square-root scale
% because the central fixation peak is one to two orders of magnitude above
% everything else and a linear scale hides all the structure around it.
pad = g.radius + 3*g.aoiRadiusPx;
xr = g.center(1) + [-pad pad];
yr = g.center(2) + [-pad pad];
step = 6;
xe = xr(1):step:xr(2); ye = yr(1):step:yr(2);
if isempty(X)
    N = zeros(numel(ye)-1, numel(xe)-1);
else
    N = histcounts2(Y, X, ye, xe);
end
N = conv2(N, fspecialGauss(11, 2.5), 'same');
N = sqrt(N);
imagesc(ax, xe(1:end-1), ye(1:end-1), N); hold(ax,'on');
colormap(ax, heatmapColors());
if max(N(:)) > 0, clim(ax, [0 max(N(:))]); end
H = fig_helpers();
H.drawHex(ax, g, struct('aoi', true, 'labels', false));
axis(ax,'image'); set(ax,'YDir','reverse');
xlim(ax, xr); ylim(ax, yr);
axis(ax,'off');
end

function drawScanpath(ax, a, R, g, s)
H = fig_helpers();
j = find([R.meta.trial] == a.trial, 1);
dx = 0; dy = 0;
if ~isempty(j), dx = R.drift.applied(j,1); dy = R.drift.applied(j,2); end
H.drawHex(ax, g, struct('aoi', true, 'labels', false));
t0 = a.ev.encoding; t1 = a.ev.response;
k = a.fix.tstart >= t0 & a.fix.tstart <= t1;
fx = a.fix.x(k) - dx; fy = a.fix.y(k) - dy; fd = a.fix.dur(k);
plot(ax, fx, fy, '-', 'Color', [0 0 0 0.35], 'LineWidth', 0.8);
scatter(ax, fx, fy, max(6, fd/8), linspace(0,1,numel(fx)), 'filled');
colormap(ax, parula);
% mark the probed vertex
if ~isnan(a.probedVertex)
    plot(ax, g.vertex(a.probedVertex,1), g.vertex(a.probedVertex,2), 'o', ...
        'MarkerSize', 13, 'Color', s.col.red, 'LineWidth', 1.8);
end
axis(ax,'image'); set(ax,'YDir','reverse');
xlim(ax,[g.center(1)-330 g.center(1)+330]); ylim(ax,[g.center(2)-300 g.center(2)+300]);
axis(ax,'off');
title(ax, sprintf('t%d  %s  %s', a.trial, a.cell, tern(a.correct==1,'hit','miss')), 'FontSize', 9);
end

function K = fspecialGauss(n, sd)
[xx, yy] = meshgrid(-(n-1)/2:(n-1)/2);
K = exp(-(xx.^2 + yy.^2)/(2*sd^2));
K = K / sum(K(:));
end

function m = heatmapColors()
% White -> yellow -> orange -> red -> dark red. Monotone in lightness so it
% reads correctly in greyscale and does not invent structure the way jet does.
anchor = [1.00 1.00 1.00
          0.99 0.92 0.60
          0.99 0.74 0.29
          0.94 0.45 0.13
          0.75 0.15 0.08
          0.35 0.02 0.05];
x = linspace(0, 1, size(anchor,1));
xi = linspace(0, 1, 256);
m = [interp1(x, anchor(:,1), xi)', interp1(x, anchor(:,2), xi)', ...
     interp1(x, anchor(:,3), xi)'];
end

function v = tern(c,a,b), if c, v=a; else, v=b; end, end
