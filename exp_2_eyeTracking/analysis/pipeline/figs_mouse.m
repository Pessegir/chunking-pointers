function figs_mouse(subj)
%FIGS_MOUSE  Response-trajectory figures from stage6_mousetrace.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
s = fig_style(); H = fig_helpers();
S = load(fullfile(P.resDir, sprintf('mousetrace_sbj%s.mat', P.subj))); MT = S.MT;
B = getfield(load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))), 'B'); %#ok<GFLD>
c = load(fullfile(P.dataDir, sprintf('sbj_%sColorMeta.mat', P.subj)));
DC = c.data_Colors; M = B.main; T = MT.perTrial;
fprintf('=== mouse trajectory figures, subject %s ===\n', P.subj);

f = H.newfig(24, 13);
tl = tiledlayout(f, 2, 3, 'Padding','compact','TileSpacing','compact');

% --- 1. example trajectories in hue space over time
ax = nexttile(tl); hold(ax,'on');
pick = find(~isnan(T.nSamples));
pick = pick(round(linspace(1, numel(pick), min(25, numel(pick)))));
for i = pick(:)'
    tr = DC{M.block(i), M.trial(i)}.mouseTrace;
    d = hypot(tr(:,2)-tr(1,2), tr(:,3)-tr(1,3));
    on = d > MT.opt.centreFracR * MT.wheelRadiusPx;
    if sum(on) < 3, continue; end
    rel = wrap180(tr(on,4) - M.targetHueTrueDeg(i));
    col = s.chunk; if M.probedIsChunk(i) ~= 1, col = s.nonchunk; end
    plot(ax, tr(on,1), rel, '-', 'Color', [col 0.35], 'LineWidth', 0.9);
end
yline(ax, 0, 'k-', 'LineWidth', 1.2);
yline(ax, [-30 30], ':', 'Color', s.col.grey);
xlabel(ax,'s from response onset'); ylabel(ax,'hue under cursor - target (deg)');
ylim(ax,[-180 180]); title(ax,'Example paths (blue = chunk)');

% --- 2. time to first movement vs total RT
ax = nexttile(tl);
scatter(ax, T.rt, T.tFirstMove, 16, s.col.blue, 'filled', 'MarkerFaceAlpha', 0.5);
hold(ax,'on'); plot(ax, [0 max(T.rt)], [0 max(T.rt)], ':', 'Color', s.col.grey);
xlabel(ax,'response time (s)'); ylabel(ax,'time to first movement (s)');
title(ax, sprintf('Before moving: %.2f s median', median(T.tFirstMove,'omitnan')));

% --- 3. directness
ax = nexttile(tl);
histogram(ax, T.directness, 0:0.05:1, 'FaceColor', s.col.green, 'EdgeColor','w');
xlabel(ax,'directness (direct / path length)'); ylabel(ax,'trials');
title(ax, sprintf('Directness: median %.2f (1 = straight)', ...
    median(T.directness,'omitnan')));

% --- 4. reversals vs error
ax = nexttile(tl);
g = min(T.nReversals, 3);
lv = unique(g(~isnan(g)));
m = arrayfun(@(k) mean(T.absErrDeg(g==k), 'omitnan'), lv);
lo = nan(size(lv)); hi = lo;
for k = 1:numel(lv), [lo(k), hi(k)] = H.bootCI(T.absErrDeg(g==lv(k))); end
H.barCI(ax, 1:numel(lv), m, lo, hi, s.col.purple);
set(ax,'XTick',1:numel(lv),'XTickLabel', ...
    arrayfun(@(k) sprintf('%d%s', k, repmat('+',1,k==3)), lv, 'UniformOutput', false));
xlabel(ax,'direction reversals'); ylabel(ax,'mean |hue error| (deg)');
title(ax,'Wandering vs accuracy');

% --- 5. the hypothesis-relevant contrast
ax = nexttile(tl);
ch = T.probedIsChunk == 1 & T.nMates > 0 & T.nNonChunkItems > 0;
pm = T.dwellMateMs(ch) ./ T.nMates(ch);
pn = T.dwellNonChunkMs(ch) ./ T.nNonChunkItems(ch);
[l1,h1] = H.bootCI(pm); [l2,h2] = H.bootCI(pn);
H.barCI(ax, 1:2, [mean(pm,'omitnan') mean(pn,'omitnan')], [l1 l2], [h1 h2], ...
    [s.chunk; s.nonchunk]);
set(ax,'XTick',1:2,'XTickLabel',{'chunk-mate','non-chunk'});
ylabel(ax, sprintf('dwell per item within %g deg (ms)', MT.opt.nearDeg));
title(ax, sprintf('Chunk-probed trials only (n=%d)', sum(ch)));

% --- 6. the distance covariate this contrast has to survive
ax = nexttile(tl); hold(ax,'on');
histogram(ax, T.mateDistDeg(ch), 0:15:180, 'FaceColor', s.chunk, ...
    'EdgeColor','w','FaceAlpha',0.6);
histogram(ax, T.nonChunkDistDeg(ch), 0:15:180, 'FaceColor', s.nonchunk, ...
    'EdgeColor','w','FaceAlpha',0.6);
xlabel(ax,'item hue distance from target (deg)'); ylabel(ax,'trials');
legend(ax, {'chunk-mates','non-chunk'}, 'Box','off','Location','northwest');
title(ax,'Distance check for panel 5');

title(tl, sprintf('Response trajectories - subject %s', P.subj), 'FontWeight','bold');
H.finish(f, fullfile(P.figDir, 'fig13_mousetrace.png'));
end

function y = wrap180(x)
y = mod(x + 180, 360) - 180;
end
