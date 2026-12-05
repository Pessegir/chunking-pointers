function ST = figs_behaviour(subj)
% Descriptive figures and statistics for the behavioural data, both phases.
%
% For the continuous colour wheel there are three different things people
% mean by "accuracy", and they answer different questions, so all three are
% reported:
%   hit rate      proportion with |error| <= tolerance (30 deg here)
%   deviation     mean absolute error in degrees - the graded measure
%   mixture fit   guess rate and precision (SD) separately, from a von Mises
%                 plus uniform fit. A change in hit rate can come from either.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
s = fig_style(); H = fig_helpers();
S = load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))); B = S.B;
M = B.main; L = B.learn; Pr = B.practice;
fprintf('=== behavioural figures, subject %s ===\n', P.subj);

ST = struct();

%% ------------------------------------------------- Fig 1: learning phase
f = H.newfig(20, 7);
tl = tiledlayout(f, 1, 3, 'Padding','compact','TileSpacing','compact');

ax = nexttile(tl);
w = 6;                                   % running window
acc = movmean(L.correct, w, 'Endpoints','shrink');
plot(ax, L.trial, acc, '-', 'Color', s.col.blue, 'LineWidth', 1.8); hold(ax,'on');
scatter(ax, L.trial(L.correct==1), ones(sum(L.correct==1),1)*1.06, 14, s.col.green, 'filled');
scatter(ax, L.trial(L.correct==0), ones(sum(L.correct==0),1)*1.06, 14, s.col.red, 'filled');
xline(ax, 12.5, ':', 'encoding hidden', 'Color', s.col.grey, ...
    'LabelOrientation','horizontal','FontSize',8);
yline(ax, 1, '-', 'Color', [0 0 0 0.25]);
ylim(ax, [0 1.12]); xlim(ax, [0 max(L.trial)+1]);
xlabel(ax, 'learning trial'); ylabel(ax, sprintf('accuracy (running %d)', w));
title(ax, sprintf('Learning: %d trials to criterion', height(L)));

ax = nexttile(tl);
for c = 1:2
    k = L.chunkID == c;
    plot(ax, L.trial(k), movmean(L.correct(k), 4, 'Endpoints','shrink'), '-o', ...
        'Color', s.order(c,:), 'MarkerSize', 3, 'MarkerFaceColor', s.order(c,:), ...
        'LineWidth', 1.4); hold(ax,'on');
end
ylim(ax, [0 1.1]); xlabel(ax, 'learning trial'); ylabel(ax, 'accuracy');
legend(ax, {'chunk 1','chunk 2'}, 'Location','southeast','Box','off');
title(ax, 'By chunk');

ax = nexttile(tl);
for c = 1:2
    k = L.chunkID == c;
    plot(ax, L.trial(k), L.rt(k), 'o-', 'Color', s.order(c,:), 'MarkerSize', 3, ...
        'MarkerFaceColor', s.order(c,:), 'LineWidth', 1); hold(ax,'on');
end
xlabel(ax, 'learning trial'); ylabel(ax, 'RT (s)');
title(ax, sprintf('RT: median %.2f s', median(L.rt)));
title(tl, sprintf('Learning phase - subject %s', P.subj), 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig01_learning.png'));

ST.learn.n = height(L);
ST.learn.acc = mean(L.correct);
ST.learn.rt = median(L.rt);
ST.learn.accByChunk = [mean(L.correct(L.chunkID==1)) mean(L.correct(L.chunkID==2))];
ST.learn.last12 = mean(L.correct(end-11:end));

%% ------------------------------------- Fig 2: main phase by design cell
cells = categories(M.cell);
nc = numel(cells);
hit = nan(nc,1); hlo = nan(nc,1); hhi = nan(nc,1);
dev = nan(nc,1); dlo = nan(nc,1); dhi = nan(nc,1);
rtm = nan(nc,1); rlo = nan(nc,1); rhi = nan(nc,1); nn = nan(nc,1);
for i = 1:nc
    k = M.cell == cells{i};
    nn(i) = sum(k);
    hit(i) = mean(M.correct(k));
    [hlo(i), hhi(i)] = H.wilsonCI(sum(M.correct(k)), nn(i));
    dev(i) = mean(abs(M.hueErrorDeg(k)), 'omitnan');
    [dlo(i), dhi(i)] = H.bootCI(abs(M.hueErrorDeg(k)));
    rtm(i) = median(M.rt(k));
    [rlo(i), rhi(i)] = H.bootCI(M.rt(k), 2000, @median);
end

f = H.newfig(22, 8);
tl = tiledlayout(f, 1, 3, 'Padding','compact','TileSpacing','compact');
colByCell = cellColour(cells, s);

ax = nexttile(tl);
H.barCI(ax, 1:nc, hit, hlo, hhi, colByCell);
yline(ax, 1/12, '--', 'chance (1/12)', 'Color', s.col.grey, 'FontSize',8);
set(ax,'XTick',1:nc,'XTickLabel',cells); ylim(ax,[0 1]);
ylabel(ax, sprintf('P(|error| <= %d deg)', B.cfg.p.continuousToleranceDeg));
title(ax, 'Hit rate');

ax = nexttile(tl);
H.barCI(ax, 1:nc, dev, dlo, dhi, colByCell);
yline(ax, 90, '--', 'chance (90 deg)', 'Color', s.col.grey, 'FontSize',8);
set(ax,'XTick',1:nc,'XTickLabel',cells); ylabel(ax,'mean |hue error| (deg)');
title(ax, 'Deviation');

ax = nexttile(tl);
H.barCI(ax, 1:nc, rtm, rlo, rhi, colByCell);
set(ax,'XTick',1:nc,'XTickLabel',cells); ylabel(ax,'median RT (s)');
title(ax, 'Response time');
title(tl, sprintf('Main phase by design cell - subject %s (n = %d trials)', ...
    P.subj, height(M)), 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig02_cells.png'));

ST.cells = table(categorical(cells), nn, hit, dev, rtm, ...
    'VariableNames', {'cell','n','hitRate','meanAbsErr','medianRT'});

%% ------------------------- Fig 3: the planned contrasts, collapsed
f = H.newfig(22, 13);
tl = tiledlayout(f, 2, 3, 'Padding','compact','TileSpacing','compact');
grp = {
  'set size',        M.encodingType,      [1 2 3],  {'6 mix','3 chk','3 non'}
  'probed item',     M.probedIsChunk,     [1 0],    {'chunk','non-chunk'}
  'cue count',       M.cueCount,          [1 2],    {'one cue','two cues'}
  'transition',      M.transitionType,    [0 1 2],  {'one-cue','within-set','across-set'}
};
for r = 1:size(grp,1)
    [lab, v, lev, names] = grp{r,:};
    ax = nexttile(tl);
    h = nan(numel(lev),1); lo = h; hi = h;
    for i = 1:numel(lev)
        k = v == lev(i);
        h(i) = mean(M.correct(k));
        [lo(i), hi(i)] = H.wilsonCI(sum(M.correct(k)), sum(k));
    end
    H.barCI(ax, 1:numel(lev), h, lo, hi, s.order(1:numel(lev),:));
    set(ax,'XTick',1:numel(lev),'XTickLabel',names); ylim(ax,[0 1]);
    ylabel(ax,'hit rate'); title(ax, lab);
    ST.contrast.(matlab.lang.makeValidName(lab)) = table(names(:), h, lo, hi, ...
        'VariableNames',{'level','hitRate','lo','hi'});
end

% error distribution
ax = nexttile(tl);
histogram(ax, M.hueErrorDeg, -180:15:180, 'FaceColor', s.col.blue, ...
    'EdgeColor','w','FaceAlpha',0.9, 'Normalization','pdf'); hold(ax,'on');
mx = H.mixtureFit(M.hueErrorDeg);
xx = -180:1:180;
pdfv = (1-mx.guessRate)*exp(mx.kappa*cos(deg2rad(xx)))./(2*pi*besseli(0,mx.kappa)) ...
       + mx.guessRate/(2*pi);
plot(ax, xx, deg2rad(1)*pdfv, '-', 'Color', s.col.red, 'LineWidth', 1.8);
xline(ax, [-30 30], ':', 'Color', s.col.grey);
xlabel(ax,'hue error (deg)'); ylabel(ax,'density'); xlim(ax,[-180 180]);
title(ax, sprintf('errors: SD %.0f deg, guess %.0f%%', mx.sdDeg, 100*mx.guessRate));

% block-wise stability
ax = nexttile(tl);
bl = unique(M.block);
nb = arrayfun(@(b) sum(M.block==b), bl);
bl = bl(nb >= 10);          % the session stopped mid-block 4; n=1 is not a block
bh = nan(numel(bl),1); blo = bh; bhi = bh;
for i = 1:numel(bl)
    k = M.block == bl(i);
    bh(i) = mean(M.correct(k));
    [blo(i), bhi(i)] = H.wilsonCI(sum(M.correct(k)), sum(k));
end
errorbar(ax, bl, bh, bh-blo, bhi-bh, 'o-', 'Color', s.col.blue, ...
    'MarkerFaceColor', s.col.blue, 'LineWidth', 1.5, 'CapSize', 6);
xlabel(ax,'block'); ylabel(ax,'hit rate'); ylim(ax,[0 1]);
xlim(ax,[0.5 max(bl)+0.5]); set(ax,'XTick',bl);
title(ax,'Stability across complete blocks');
title(tl, 'Main phase - planned contrasts', 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig03_contrasts.png'));

ST.mixture.all = mx;
ST.mixture.chunk    = H.mixtureFit(M.hueErrorDeg(M.probedIsChunk==1));
ST.mixture.nonchunk = H.mixtureFit(M.hueErrorDeg(M.probedIsChunk==0));

%% --------------------------------------- Fig 4: practice + error detail
f = H.newfig(22, 7);
tl = tiledlayout(f, 1, 3, 'Padding','compact','TileSpacing','compact');

ax = nexttile(tl);
plot(ax, Pr.trial, movmean(Pr.correct, 10, 'Endpoints','shrink'), '-', ...
    'Color', s.col.purple, 'LineWidth', 1.8); hold(ax,'on');
yline(ax, B.cfg.p.practiceAccuracyCriterion, '--', 'criterion', 'Color', s.col.red, 'FontSize',8);
xlabel(ax,'practice trial'); ylabel(ax,'running hit rate (10)'); ylim(ax,[0 1]);
title(ax, sprintf('Practice: %d trials, %.0f%% overall', height(Pr), 100*mean(Pr.correct)));

ax = nexttile(tl);
for i = 1:2
    if i == 1, k = M.probedIsChunk == 1; c = s.chunk; nm='chunk';
    else,      k = M.probedIsChunk == 0; c = s.nonchunk; nm='non-chunk'; end
    [fk, xk] = ksdensity(M.hueErrorDeg(k), -180:2:180);
    plot(ax, xk, fk, '-', 'Color', c, 'LineWidth', 1.8); hold(ax,'on');
end
xline(ax, [-30 30], ':', 'Color', s.col.grey);
xlabel(ax,'hue error (deg)'); ylabel(ax,'density'); xlim(ax,[-180 180]);
legend(ax, {'chunk','non-chunk'}, 'Box','off','Location','northeast');
title(ax,'Error by probed item type');

ax = nexttile(tl);
scatter(ax, M.rt, abs(M.hueErrorDeg), 16, s.col.blue, 'filled', 'MarkerFaceAlpha', 0.45);
hold(ax,'on');
ok = ~isnan(M.rt) & ~isnan(M.hueErrorDeg);
b = polyfit(M.rt(ok), abs(M.hueErrorDeg(ok)), 1);
xx = linspace(min(M.rt), max(M.rt), 10);
plot(ax, xx, polyval(b, xx), '-', 'Color', s.col.red, 'LineWidth', 1.5);
[rr, pp] = corr(M.rt(ok), abs(M.hueErrorDeg(ok)), 'type','Spearman');
xlabel(ax,'RT (s)'); ylabel(ax,'|hue error| (deg)');
title(ax, sprintf('RT vs error: rho = %+.2f, p = %.3f', rr, pp));
title(tl, 'Practice and response detail', 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig04_practice_error.png'));

ST.practice = struct('n', height(Pr), 'hitRate', mean(Pr.correct), ...
    'criterion', B.cfg.p.practiceAccuracyCriterion);
ST.rtErrCorr = struct('rho', rr, 'p', pp);
ST.main = struct('n', height(M), 'hitRate', mean(M.correct), ...
    'meanAbsErr', mean(abs(M.hueErrorDeg),'omitnan'), 'medianRT', median(M.rt));

save(fullfile(P.resDir, sprintf('stats_behaviour_sbj%s.mat', P.subj)), 'ST');
end

function C = cellColour(cells, s)
C = zeros(numel(cells), 3);
for i = 1:numel(cells)
    switch cells{i}(1)
        case 'A', C(i,:) = s.col.blue;
        case 'B', C(i,:) = s.col.green;
        case 'C', C(i,:) = s.col.orange;
    end
end
end
