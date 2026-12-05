function F = group_figs(subjs)
%GROUP_FIGS  Figures for the multi-participant report, into figs/group/.
%
%   F = group_figs({'51','61','62'})
%
% Needs group_behaviour, group_eye (per subject) and group_stats outputs.
%
% Colour carries one meaning throughout: blue = the (first) cued or probed item
% is a CHUNK item, orange = an INDEPENDENT item. In the cue-pair figures line
% style carries the second cue: solid = chunk, dashed = independent.
% Participants are identified by marker shape and label as well as colour.
% Both palettes were checked for colour-vision-deficiency separation.

if nargin < 1, subjs = {'51','61','62'}; end
P = paths_r0013(subjs{1});
outDir = fullfile(P.figDirShared, 'group');
if ~exist(outDir, 'dir'), mkdir(outDir); end
st = style();

G  = getfield(load(fullfile(P.resDir, 'group_behaviour.mat')), 'G');
S  = getfield(load(fullfile(P.resDir, 'group_stats.mat')), 'S');    
Es = cellfun(@(s) getfield(load(fullfile(P.resDir, sprintf('group_eye_sbj%s.mat', s))), 'E'), ...
    subjs, 'UniformOutput', false);

F = struct();
F.versions = figVersions(G, st, fullfile(outDir, 'g01_versions.png'));
F.cells    = figCells(G, st, fullfile(outDir, 'g02_error_by_condition.png'));
F.errDist  = figErrDist(G, st, fullfile(outDir, 'g03_error_distributions.png'));
secs = {'oneCue','twoCue','pairs'};
for k = 1:numel(secs)
    A = group_eyeagg(Es, secs{k});
    F.(['heat_' secs{k}]) = figHeat(A, st, fullfile(outDir, sprintf('g%02d_heatmaps_%s.png', 3+k, secs{k})));
    F.(['tc_' secs{k}])   = figTimeCourse(A, st, fullfile(outDir, sprintf('g%02d_timecourse_%s.png', 6+k, secs{k})));
    save(fullfile(P.resDir, sprintf('group_agg_%s.mat', secs{k})), 'A', '-v7.3');
end
F.effects = figEffects(S, st, fullfile(outDir, 'g10_within_participant_effects.png'));
F.gazeTests = figGazeTests(Es, S, st, fullfile(outDir, 'g11_gaze_tests_data.png'));
F.load      = figLoad(S, st, fullfile(outDir, 'g12_load_by_item_type.png'));
F.elements  = figElements(Es, st, fullfile(outDir, 'g13_chunk_elements.png'));
F.famil     = figFamiliarity(G, st, fullfile(outDir, 'g14_familiarity_blocks.png'));
PW = getfield(load(fullfile(P.resDir, 'group_power.mat')), 'PW');
F.power     = figPower(PW, st, fullfile(outDir, 'g15_power.png'));
F.outDir = outDir;
end

% =======================================================================
function st = style()
hex = @(h) sscanf(h(2:end), '%2x%2x%2x', [1 3]) / 255;
st.chunk = hex('#2a78d6'); st.indep = hex('#eb6834');
st.ink = hex('#1f1f1d'); st.ink2 = hex('#52514e'); st.ink3 = hex('#8a8984');
st.grid = hex('#d9d8d3'); st.band = hex('#f1f0ec');
st.subjCol = containers.Map({'88','51','61','62'}, ...
    {hex('#8a8984'), hex('#4a3aa7'), hex('#008300'), hex('#e34948')});
st.subjMk = containers.Map({'88','51','61','62'}, {'d','s','o','^'});
ramp = {'#ffffff','#cde2fb','#b7d3f6','#9ec5f4','#86b6ef','#6da7ec','#5598e7', ...
        '#3987e5','#2a78d6','#256abf','#1c5cab','#184f95','#104281','#0d366b'};
R = cell2mat(cellfun(hex, ramp', 'UniformOutput', false));
st.heatMap = interp1(linspace(0,1,size(R,1)), R, linspace(0,1,256));
st.font = 'Helvetica';
end

function f = newfig(w, h)
f = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2 2 w h], 'Color', 'w', ...
    'PaperUnits', 'centimeters', 'PaperPosition', [0 0 w h], 'PaperSize', [w h]);
end

function finish(f, file)
% Light theme forced on every object (R2026a inherits a dark desktop theme),
% WITHOUT touching font sizes - fig_helpers.finish sets every axis to 10 pt,
% which these denser multi-panel figures cannot take.
for a = findall(f, 'Type', 'axes')'
    set(a, 'Color', 'w');
    if ~isequal(get(a, 'XColor'), 'none'), set(a, 'XColor', [0.32 0.32 0.30]); end
    if ~isequal(get(a, 'YColor'), 'none'), set(a, 'YColor', [0.32 0.32 0.30]); end
    set(get(a, 'Title'), 'Color', [0.12 0.12 0.11]);
    set(get(a, 'XLabel'), 'Color', [0.12 0.12 0.11]);
    set(get(a, 'YLabel'), 'Color', [0.12 0.12 0.11]);
end
for a = findall(f, 'Type', 'polaraxes')'
    set(a, 'Color', 'w', 'RColor', [0.32 0.32 0.30], 'ThetaColor', [0.32 0.32 0.30]);
    set(get(a, 'Title'), 'Color', [0.12 0.12 0.11]);
end
set(findall(f, 'Type', 'legend'), 'TextColor', [0.12 0.12 0.11], 'Color', 'w', 'EdgeColor', 'none');
set(f, 'Color', 'w', 'InvertHardcopy', 'off');
print(f, file, '-dpng', '-r200');
close(f);
fprintf('    %s\n', file);
end

function tidy(ax, st, fs)
if nargin < 3, fs = 7.5; end
set(ax, 'FontName', st.font, 'FontSize', fs, 'TickDir', 'out', 'Box', 'off', ...
    'XColor', st.ink2, 'YColor', st.ink2, 'LineWidth', 0.6, 'Color', 'w', 'Layer', 'top', ...
    'TickLength', [0.008 0.008]);
end

function c = condColour(st, cond)
if cond.first == 'C', c = st.chunk; else, c = st.indep; end
end

function ls = condLine(cond)
ls = '-'; if ~isempty(cond.second) && cond.second == 'I', ls = '--'; end
end

% -----------------------------------------------------------------------
function out = figVersions(G, st, file)
f = newfig(17, 6.6);
tl = tiledlayout(f, 1, 2, 'TileSpacing', 'loose', 'Padding', 'compact');

ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st);
yline(ax, 90, '-', 'Color', st.grid, 'LineWidth', 0.8, 'HandleVisibility', 'off');
text(ax, 0.98, 0.9, 'chance = 90 deg', 'Units', 'normalized', 'HorizontalAlignment', 'right', 'FontSize', 6.5, 'Color', st.ink2, 'VerticalAlignment', 'top');
L = G.learnCurves; hs = gobjects(numel(L),1); names = cell(numel(L),1); xmax = 0;
for s = 1:numel(L)
    e = L(s).err; n = numel(e);
    rm = movmean(e, [5 0], 'Endpoints', 'shrink');
    col = st.subjCol(L(s).subj); mk = st.subjMk(L(s).subj);
    row = G.sess(strcmp(G.sess.subj, L(s).subj), :);
    hs(s) = plot(ax, 1:n, rm, '-', 'Color', col, 'LineWidth', 1.4, 'Marker', mk, ...
        'MarkerIndices', n, 'MarkerSize', 5, 'MarkerFaceColor', col, 'MarkerEdgeColor', 'w');
    if row.learnCriterion
        names{s} = sprintf('sbj %s, %s: criterion at trial %d', L(s).subj, row.version{1}, n);
    else
        names{s} = sprintf('sbj %s, %s: no criterion (stopped at %d)', L(s).subj, row.version{1}, n);
        set(hs(s), 'MarkerFaceColor', 'w', 'MarkerEdgeColor', col);
    end
    xmax = max(xmax, n);
end
xlim(ax, [0 xmax + 2]); ylim(ax, [0 100]);
xlabel(ax, 'Learning-phase trial'); ylabel(ax, '|error| (deg), running mean of 6 trials');
title(ax, 'Learning phase', 'FontWeight', 'normal', 'FontSize', 8.5);
lg = legend(ax, hs, names, 'Location', 'north', 'Box', 'off', 'FontSize', 6.5); lg.ItemTokenSize = [16 8];
ylim(ax, [0 150]); set(ax, 'YTick', 0:30:90);

ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st);
R = G.rt; hs = gobjects(numel(R),1); names = cell(numel(R),1);
for s = 1:numel(R)
    x = sort(R(s).rt); y = (1:numel(x))' / numel(x) * 100;
    col = st.subjCol(R(s).subj);
    row = G.sess(strcmp(G.sess.subj, R(s).subj), :);
    [~, i90] = min(abs(y - 90));
    hs(s) = plot(ax, x, y, '-', 'Color', col, 'LineWidth', 1.3, 'Marker', st.subjMk(R(s).subj), ...
        'MarkerIndices', i90, 'MarkerSize', 5, 'MarkerFaceColor', col, 'MarkerEdgeColor', 'w');
    names{s} = sprintf('sbj %s, %s: 90%% by %.1f s, %d timeouts', R(s).subj, row.version{1}, x(i90), R(s).timeouts);
end
xline(ax, 6, '-', 'Color', st.ink2, 'LineWidth', 0.7, 'HandleVisibility', 'off');
text(ax, 6.15, 70, {'6 s deadline', '(v6x only)'}, 'FontSize', 6.5, 'Color', st.ink2);
xlim(ax, [0 13]); ylim(ax, [0 100]);
xlabel(ax, 'Response time, main phase (s)'); ylabel(ax, 'Cumulative % of answered trials');
title(ax, 'Response times (marker: 90th percentile)', 'FontWeight', 'normal', 'FontSize', 8.5);
lg = legend(ax, hs, names, 'Location', 'southeast', 'Box', 'off', 'FontSize', 6.5); lg.ItemTokenSize = [16 8];
finish(f, file); out = file;
end

% -----------------------------------------------------------------------
function out = figCells(G, st, file)
D = G.desc; gr = G.groups;
order = {'A1','A2','B1','C1','A3','A5','A6','A4','B2','C2'};
tick  = {'A1\newline6 items\newlinecue\rightarrowC', 'A2\newline6 items\newlinecue\rightarrowI', ...
         'B1\newline3 items\newlinechunk', 'C1\newline3 items\newlineindep.', ...
         'A3\newlineC\rightarrowC', 'A5\newlineC\rightarrowI', 'A6\newlineI\rightarrowC', 'A4\newlineI\rightarrowI', ...
         'B2\newlineC\rightarrowC', 'C2\newlineI\rightarrowI'};
names = arrayfun(@(g) strtok(g.name), gr, 'UniformOutput', false);
idx = cellfun(@(o) find(strcmp(names, o)), order);
xpos = [1 2 3 4, 5.8 6.8 7.8 8.8, 10.6 11.6];

f = newfig(17, 7.4);
ax = axes(f, 'Position', [0.075 0.33 0.9 0.57]); hold(ax, 'on'); tidy(ax, st);
subjs = D.subjs; off = linspace(-0.2, 0.2, numel(subjs));
hS = gobjects(numel(subjs),1);
for k = 1:numel(idx)
    g = idx(k);
    col = st.chunk; if gr(g).probe == 'I', col = st.indep; end
    for s = 1:numel(subjs)
        hS(s) = plot(ax, xpos(k) + off(s), D.mean(g,s), st.subjMk(subjs{s}), 'MarkerSize', 4.5, ...
            'MarkerEdgeColor', st.ink2, 'MarkerFaceColor', 'w', 'LineWidth', 0.8);
    end
    plot(ax, xpos(k) + [-0.32 0.32], D.groupMean(g)*[1 1], '-', 'Color', col, 'LineWidth', 2.4);
end
hC = plot(ax, NaN, NaN, '-', 'Color', st.chunk, 'LineWidth', 2.4);
hI = plot(ax, NaN, NaN, '-', 'Color', st.indep, 'LineWidth', 2.4);
set(ax, 'XTick', xpos, 'XTickLabel', tick, 'TickLabelInterpreter', 'tex', 'XLim', [0.3 12.3]);
ylim(ax, [0 75]); ylabel(ax, 'Mean |error| (deg); chance = 90');
grpX = {xpos(1:4), xpos(5:8), xpos(9:10)};
grpN = {'One cue', 'Two cues, 6-item display', 'Two cues, 3-item display'};
for k = 1:3
    text(ax, mean(grpX{k}), 77, grpN{k}, 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'bottom', 'FontSize', 7.5, 'Color', st.ink);
end
lg = legend(ax, [hS; hC; hI], [cellfun(@(s) ['sbj ' s], subjs(:), 'UniformOutput', false); ...
    {'mean of participants, chunk item probed'; 'mean of participants, independent item probed'}], ...
    'Location', 'north', 'Box', 'off', 'FontSize', 6.5, 'NumColumns', 5);
lg.Position(2) = 0.015; lg.ItemTokenSize = [14 8];
finish(f, file); out = file;
end

% -----------------------------------------------------------------------
function out = figErrDist(G, st, file)
Ed = G.errDist;
edges = -187.5:15:187.5;          % bins centred on multiples of 15, target at 0
f = newfig(17, 5.8);
tl = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
pairs = {[1 2], [3 4]}; ttl = {'6-item displays, by probed item', '3-item displays, by display type'};
for p = 1:2
    ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st);
    hs = gobjects(1,2); nm = cell(1,2);
    for j = 1:2
        k = pairs{p}(j);
        e = vertcat(Ed.err{k,:});
        pct = 100 * histcounts(e, edges) / numel(e);
        col = st.chunk; if j == 2, col = st.indep; end
        hs(j) = stairs(ax, [edges(1:end-1) edges(end)], [pct pct(end)], '-', 'Color', col, 'LineWidth', 1.4);
        nm{j} = sprintf('%s (%d trials)', Ed.names{k}, numel(e));
    end
    xlim(ax, [-187.5 187.5]); set(ax, 'XTick', -180:60:180);
    xlabel(ax, 'Response hue minus target hue (deg)'); ylabel(ax, '% of trials per 15 deg bin');
    title(ax, ttl{p}, 'FontWeight', 'normal', 'FontSize', 8.5);
    lg = legend(ax, hs, nm, 'Location', 'northwest', 'Box', 'off', 'FontSize', 6.5); lg.ItemTokenSize = [14 8];
    ylim(ax, [0 max(ylim(ax))*1.25]);
end
finish(f, file); out = file;
end

% -----------------------------------------------------------------------
function out = figHeat(A, st, file)
% Square-root density, each epoch column scaled to its own densest bin.
%
% An earlier version used one log scale for every map. Log compresses exactly
% the structure worth seeing: during the response screen gaze density has a
% central peak (the colour preview at the centre) and a second bump at the
% colour wheel's radius (half the hexagon radius), about 2.6 vs 1.9 % per deg^2
% against a dip - a difference a 2.5-decade log scale renders as one flat
% colour. Square root keeps the peak from swamping everything (as the
% single-subject figures do) while leaving that bump visible. Columns share a
% scale across conditions, so conditions within an epoch stay comparable;
% epochs differ by an order of magnitude and get their own.
Hm = A.heat; nC = numel(A.conds); nHE = numel(Hm.epochs);
ttl = containers.Map({'encoding','retention','cueInterval','response'}, ...
    {'Encoding (display on)', 'Retention (blank)', 'Cue interval (blank)', 'Response screen'});
f = newfig(16, 3.55*nC + 2.3);
tl = tiledlayout(f, nC, nHE, 'TileSpacing', 'tight', 'Padding', 'compact');
e = Hm.edges; ctr = e(1:end-1) + diff(e)/2; bin = e(2) - e(1);
sig = 0.4 / bin; kx = -ceil(3*sig):ceil(3*sig); g1 = exp(-kx.^2/(2*sig^2)); K = g1' * g1; K = K / sum(K(:));
Ms = cell(nC, nHE); cmax = zeros(1, nHE);
for c = 1:nC
    for h = 1:nHE
        Ms{c,h} = conv2(squeeze(Hm.map(c,h,:,:)), K, 'same');
        cmax(h) = max(cmax(h), max(Ms{c,h}(:)));
    end
end
R = Hm.radiusDeg; th = linspace(0, 2*pi, 90);
vx = R*cosd(90 - 60*(0:5)); vy = R*sind(90 - 60*(0:5));
line = [0.40 0.40 0.40];
for c = 1:nC
    for h = 1:nHE
        ax = nexttile(tl); hold(ax, 'on');
        imagesc(ax, ctr, ctr, sqrt(Ms{c,h} / cmax(h)));
        set(ax, 'YDir', 'normal', 'CLim', [0 1]); colormap(ax, heatColours());
        plot(ax, vx([1:6 1]), vy([1:6 1]), '-', 'Color', line, 'LineWidth', 0.4);
        for v = 2:6
            plot(ax, vx(v) + 1.5*cos(th), vy(v) + 1.5*sin(th), '-', 'Color', line, 'LineWidth', 0.4);
        end
        plot(ax, vx(1) + 1.5*cos(th), vy(1) + 1.5*sin(th), '-', 'Color', [0.05 0.05 0.05], 'LineWidth', 1.2);
        if strcmp(Hm.epochs{h}, 'response')
            plot(ax, (R/2)*cos(th), (R/2)*sin(th), '--', 'Color', [0.15 0.15 0.15], 'LineWidth', 0.6);
        end
        axis(ax, 'equal'); xlim(ax, [-8 8]); ylim(ax, [-8 8]);
        set(ax, 'XTick', [], 'YTick', [], 'XColor', 'none', 'YColor', 'none');
        if c == 1
            title(ax, {ttl(Hm.epochs{h}), sprintf('densest bin %.1f %%/deg^2', cmax(h))}, ...
                'FontWeight', 'normal', 'FontSize', 7.5, 'FontName', st.font);
        end
        if h == 1
            nTr = sum(Hm.nTrials(:,c,h));
            text(ax, -9.0, 0, {A.conds(c).short, sprintf('%d trials', nTr)}, 'Rotation', 90, ...
                'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 7.5, ...
                'Color', condColour(st, A.conds(c)), 'Interpreter', 'tex', 'FontName', st.font);
        end
    end
end
cb = colorbar(ax); cb.Layout.Tile = 'south';
tk = [0 0.05 0.25 0.5 1];
cb.Ticks = sqrt(tk); cb.TickLabels = arrayfun(@(v) sprintf('%g%%', 100*v), tk, 'UniformOutput', false);
cb.Label.String = 'density as % of the densest bin in that column (square-root scale; smoothed, sigma 0.4 deg)';
cb.FontSize = 7; cb.Color = st.ink2;
finish(f, file); out = file;
end

function m = heatColours()
% White -> yellow -> orange -> red -> dark red, monotone in lightness (the map
% the single-subject reports use), so it also reads in greyscale.
anchor = [1.00 1.00 1.00; 0.99 0.92 0.60; 0.99 0.74 0.29; 0.94 0.45 0.13; 0.75 0.15 0.08; 0.35 0.02 0.05];
x = linspace(0, 1, size(anchor,1)); xi = linspace(0, 1, 256);
m = [interp1(x, anchor(:,1), xi)', interp1(x, anchor(:,2), xi)', interp1(x, anchor(:,3), xi)'];
end

% -----------------------------------------------------------------------
function out = figTimeCourse(A, st, file)
panels = A.panels; nP = numel(panels);
rows = {'cued',      'Cued item',                         '% of samples'; ...
        'chunkU',    'Uncued chunk items',                '% per item'; ...
        'indepU',    'Uncued independent items',          '% per item'; ...
        'empty',     'Placeholder vertices (3-item only)', '% per item'; ...
        'centre',    'Centre (within 1.5 deg)',           '% of samples'; ...
        'bias',      'Gaze position toward cued location','deg'; ...
        'microRate', 'Microsaccades (< 1 deg)',           'per s'; ...
        'saccRate',  'Saccades (>= 1 deg)',               'per s'; ...
        'pupil',     'Pupil size',                        '% change'};
if nP == 1, rows(strcmp(rows(:,1), 'empty'), :) = []; end
nR = size(rows,1);
wFig = 17;
f = newfig(wFig, 2.15*nR + 2.4);
tl = tiledlayout(f, nR, nP, 'TileSpacing', 'compact', 'Padding', 'compact');
t = A.tBin; ep = A.ep;
epEdges = [ep.start, ep.start(end) + ep.dur(end)];
epName = {'','Encoding','Ret.','','Cue interval','','Response'};
axs = gobjects(nR, nP); hasData = false(nR, nP); legH = cell(1, nP); legN = cell(1, nP);
for r = 1:nR
    for p = 1:nP
        ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st, 7); axs(r,p) = ax;
        hs = gobjects(0); nm = {};
        for c = find([A.conds.panel] == p)
            X = squeeze(A.tc.(rows{r,1})(:, c, :));
            if isvector(X), X = X(:)'; end
            if all(isnan(X(:))), continue; end
            w = 3; if endsWith(rows{r,1}, 'Rate'), w = 6; end
            X = smoothWithinEpochs(X, A.binEpoch, w);
            m = mean(X, 1, 'omitnan');
            se = std(X, 0, 1, 'omitnan') / sqrt(size(X,1));
            col = condColour(st, A.conds(c));
            ok = ~isnan(m) & ~isnan(se);
            fill(ax, [t(ok) fliplr(t(ok))], [m(ok)-se(ok) fliplr(m(ok)+se(ok))], col, ...
                'EdgeColor', 'none', 'FaceAlpha', 0.16, 'HandleVisibility', 'off');
            hs(end+1) = plot(ax, t, m, 'LineStyle', condLine(A.conds(c)), 'Color', col, 'LineWidth', 1.2); %#ok<AGROW>
            nm{end+1} = A.conds(c).short; %#ok<AGROW>
        end
        hasData(r,p) = ~isempty(hs);
        if r == 1, legH{p} = hs; legN{p} = nm; end
        xlim(ax, [epEdges(1) epEdges(end)]);
        set(ax, 'XTick', -500:500:6000, 'XTickLabel', []);
        if r == nR
            set(ax, 'XTickLabel', arrayfun(@(v) sprintf('%g', v/1000), -500:500:6000, 'UniformOutput', false));
            xlabel(ax, 'Time from encoding onset (s)');
        end
        if ~hasData(r,p)
            set(ax, 'YTick', []);
            text(ax, 0.5, 0.5, 'no placeholders in this display', 'Units', 'normalized', ...
                'HorizontalAlignment', 'center', 'FontSize', 6.5, 'Color', st.ink3);
        end
    end
    yl = [inf -inf];
    for p = find(hasData(r,:))
        q = ylim(axs(r,p)); yl = [min(yl(1), q(1)) max(yl(2), q(2))];
    end
    if isfinite(yl(1)), yl(2) = yl(2) + 0.28*(yl(2) - yl(1)); end   % headroom for the row label
    for p = 1:nP
        ax = axs(r,p);
        if hasData(r,p), ylim(ax, yl); end
        for k = [2 4 6]
            xregion(ax, epEdges(k), epEdges(k+1), 'FaceColor', st.band, 'FaceAlpha', 1, ...
                'EdgeColor', 'none', 'HandleVisibility', 'off');
        end
        if hasData(r,p)
            xline(ax, [ep.start(4) ep.start(6)], '-', 'Color', st.ink3, 'LineWidth', 0.5, 'HandleVisibility', 'off');
            if strcmp(rows{r,1}, 'bias'), yline(ax, 0, '-', 'Color', st.grid, 'LineWidth', 0.5, 'HandleVisibility', 'off'); end
        end
        if p == 1 || nP == 1
            text(ax, 0.005, 0.98, sprintf('\\bf%s\\rm  (%s)', rows{r,2}, rows{r,3}), 'Units', 'normalized', ...
                'VerticalAlignment', 'top', 'FontSize', 7, 'Color', st.ink, 'Interpreter', 'tex');
        elseif hasData(r,p)
            text(ax, 0.005, 0.98, rows{r,2}, 'Units', 'normalized', 'VerticalAlignment', 'top', ...
                'FontSize', 7, 'Color', st.ink2);
        end
    end
end
% epoch names and the reference switch, annotated once above the first row
for p = 1:nP
    ax = axs(1,p); yl = ylim(ax);
    for k = find(~cellfun('isempty', epName))
        text(ax, mean(epEdges(k:k+1)), yl(2) + 0.02*(yl(2)-yl(1)), epName{k}, ...
            'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 6.5, 'Color', st.ink2);
    end
    lg = legend(ax, legH{p}, legN{p}, 'Location', 'northoutside', 'Box', 'off', 'FontSize', 7, ...
        'Interpreter', 'tex', 'NumColumns', numel(legH{p}), 'Orientation', 'horizontal');
    lg.ItemTokenSize = [18 8];
    lg.Title.String = panels{p}; lg.Title.FontWeight = 'bold'; lg.Title.FontSize = 7.5;
end
finish(f, file); out = file;
end

function Y = smoothWithinEpochs(X, binEpoch, w)
% Centred moving mean that never averages across an epoch boundary.
Y = X;
for e = unique(binEpoch)
    k = binEpoch == e;
    Y(:, k) = movmean(X(:, k), w, 2, 'omitnan', 'Endpoints', 'shrink');
end
end

% -----------------------------------------------------------------------
function out = figEffects(S, st, file)
T = S.tests; nT = numel(T); nS = numel(S.subjs);
f = newfig(17, 1.45*nT + 2.0);
tl = tiledlayout(f, nT, 1, 'TileSpacing', 'loose', 'Padding', 'compact');
famLab = containers.Map({'primary','secondary','load','exploratory'}, {'planned','planned contrast','3 vs 6 items','exploratory'});
for t = 1:nT
    ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st, 6.5);
    lo = S.lo(t,:); hi = S.hi(t,:); ef = S.effect(t,:);
    span = max(abs([lo hi])) * 1.1; if ~(span > 0), span = 1; end
    xline(ax, 0, '-', 'Color', st.ink3, 'LineWidth', 0.6);
    for s = 1:nS
        y = nS - s + 1; col = st.subjCol(S.subjs{s});
        plot(ax, [lo(s) hi(s)], [y y], '-', 'Color', col, 'LineWidth', 1.3);
        fc = 'w'; if S.p(t,s) < 0.05, fc = col; end
        plot(ax, ef(s), y, st.subjMk(S.subjs{s}), 'MarkerFaceColor', fc, 'MarkerEdgeColor', col, ...
            'MarkerSize', 4.5, 'LineWidth', 1);
    end
    xlim(ax, [-span span]); ylim(ax, [0.4 nS + 0.6]);
    set(ax, 'YTick', [], 'YColor', 'none');
    if t == 1
        hL = gobjects(nS,1);
        for s = 1:nS
            col = st.subjCol(S.subjs{s});
            hL(s) = plot(ax, NaN, NaN, '-', 'Color', col, 'LineWidth', 1.3, 'Marker', st.subjMk(S.subjs{s}), ...
                'MarkerFaceColor', col, 'MarkerEdgeColor', col, 'MarkerSize', 4.5);
        end
        lgE = legend(ax, hL, cellfun(@(q) ['sbj ' q], S.subjs, 'UniformOutput', false), 'Orientation', 'horizontal', ...
            'Location', 'northoutside', 'Box', 'off', 'FontSize', 7);
        lgE.ItemTokenSize = [16 8];
    end
    pred = 'predicted > 0'; if T(t).predictedSign < 0, pred = 'predicted < 0'; elseif T(t).predictedSign == 0, pred = 'no direction predicted'; end
    title(ax, sprintf('\\bf%s\\rm  %s   (%s; %s; %s)', T(t).id, T(t).name, T(t).unit, famLab(T(t).family), pred), ...
        'FontWeight', 'normal', 'FontSize', 6.5, 'Interpreter', 'tex', 'HorizontalAlignment', 'left', ...
        'Units', 'normalized', 'Position', [0 1.0 0]);
end
xlabel(ax, 'Effect, 95% bootstrap CI.  Filled marker: permutation p < .05 (uncorrected)');
finish(f, file); out = file;
end

% =======================================================================
% Figures added for the discussion round: the data behind each test.
% =======================================================================
function out = figGazeTests(Es, S, st, file)
subjs = cellfun(@(e) e.subj, Es, 'UniformOutput', false); nS = numel(Es);
Aall = group_eyeagg(Es, 'cue1all');     % G1: all displays, by first-cue type
Asix = group_eyeagg(Es, 'cue1six');     % G2, P1: 6-item displays
t = Aall.tBin; ep = Aall.ep;
w0 = ep.start(strcmp(ep.name, 'retention')); w1 = ep.start(strcmp(ep.name, 'cue2'));
cueOn = ep.start(strcmp(ep.name, 'cue1')); ciOn = ep.start(strcmp(ep.name, 'cueInterval'));
keep = t >= w0 & t < w1;
f = newfig(17, 25);
tl = tiledlayout(f, 5, nS + 1, 'TileSpacing', 'loose', 'Padding', 'compact');
colTitle = [strcat('sbj\_', subjs), {'mean of participants'}];
rowLab = {'G1  gaze position toward the first-cued location (deg), all displays', ...
          'G2  cue interval: looking per uncued item (%)', ...
          'G2  over time: chunk-cue minus independent-cue looking, same item type (% per item)', ...
          'M1  direction of microsaccades starting within 2 deg of centre, cue interval; 0 = toward the cued location, ring = chance', ...
          'P1  pupil (% change), 6-item displays'};
smooth = @(X) smoothWithinEpochs(X, Aall.binEpoch, 5);

% ---- row 1: G1 time course
for c = 1:nS + 1
    ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st, 6.5);
    for k = 1:2
        col = condColour(st, Aall.conds(k));
        if c <= nS
            m = smooth(squeeze(Aall.tc.bias(c,k,:))'); se = smooth(squeeze(Aall.tcSE.bias(c,k,:))');
        else
            X = smooth(squeeze(Aall.tc.bias(:,k,:))); m = mean(X,1,'omitnan'); se = std(X,0,1,'omitnan')/sqrt(nS);
        end
        band(ax, t(keep), m(keep), se(keep), col); plot(ax, t(keep), m(keep), '-', 'Color', col, 'LineWidth', 1.1);
    end
    decorate(ax, st, [w0 w1], [cueOn ciOn], true);
    title(ax, colTitle{c}, 'FontWeight', 'normal', 'FontSize', 7.5, 'Interpreter', 'tex');
    if c == 1, rowLabel(ax, rowLab{1}, st); end
end

% ---- row 2: G2 interaction plot, cue-interval epoch values
kCI = find(strcmp(ep.name, 'cueInterval'));
vals = nan(nS, 2, 2); ses = vals;          % subj x item type (chunk, indep) x cue (into chunk, into indep)
for s = 1:nS
    TE = Asix.trial{s}; m6 = TE.meta.include & TE.meta.nItems == 6;
    cC = m6 & TE.meta.cue1IsChunk == 1; cI = m6 & TE.meta.cue1IsChunk == 0;
    X = {TE.chunkU(cC,kCI), TE.chunkU(cI,kCI); TE.indepU(cC,kCI), TE.indepU(cI,kCI)};
    for a = 1:2, for b = 1:2
        v = X{a,b}; v = v(~isnan(v)); vals(s,a,b) = mean(v); ses(s,a,b) = std(v)/sqrt(numel(v));
    end, end
end
for c = 1:nS + 1
    ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st, 6.5);
    for a = 1:2
        col = st.chunk; if a == 2, col = st.indep; end
        if c <= nS, m = squeeze(vals(c,a,:))'; e = squeeze(ses(c,a,:))';
        else, m = squeeze(mean(vals(:,a,:),1))'; e = squeeze(std(vals(:,a,:),0,1))'/sqrt(nS); end
        errorbar(ax, [1 2] + (a-1.5)*0.08, m, e, '-o', 'Color', col, 'MarkerFaceColor', col, 'MarkerSize', 3.5, 'LineWidth', 1.1, 'CapSize', 3);
    end
    set(ax, 'XTick', [1 2], 'XTickLabel', {'cue to C', 'cue to I'}, 'XLim', [0.6 2.4]);
    yl = ylim(ax); ylim(ax, [0 max(yl(2), 0.5)]);
    if c <= nS
        text(ax, 0.98, 0.97, sprintf('G2 %+.2f, p %s', S.effect(strcmp({S.tests.id},'G2'), c), pfmtFig(S.p(strcmp({S.tests.id},'G2'), c))), ...
            'Units', 'normalized', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', 'FontSize', 6, 'Color', st.ink2);
    end
    if c == 1
        rowLabel(ax, rowLab{2}, st);
        text(ax, 0.02, 0.80, '\color[rgb]{0.165,0.471,0.839}chunk items  \color[rgb]{0.922,0.408,0.204}independent items', ...
            'Units', 'normalized', 'FontSize', 6, 'Interpreter', 'tex');
    end
end

% ---- row 3: G2 role effects over the cue interval
keep3 = t >= cueOn & t < w1;
roleC = squeeze(Asix.tc.chunkU(:,1,:) - Asix.tc.chunkU(:,2,:));   % chunk items: cue into chunk minus into indep
roleI = squeeze(Asix.tc.indepU(:,2,:) - Asix.tc.indepU(:,1,:));   % indep items: cue into indep minus into chunk
if nS == 1, roleC = roleC(:)'; roleI = roleI(:)'; end
roleC = smoothWithinEpochs(roleC, Asix.binEpoch, 8); roleI = smoothWithinEpochs(roleI, Asix.binEpoch, 8);
for c = 1:nS + 1
    ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st, 6.5);
    if c <= nS
        plot(ax, t(keep3), roleC(c,keep3), '-', 'Color', st.chunk, 'LineWidth', 1.1);
        plot(ax, t(keep3), roleI(c,keep3), '-', 'Color', st.indep, 'LineWidth', 1.1);
    else
        for R = {roleC, st.chunk; roleI, st.indep}'
            m = mean(R{1},1,'omitnan'); e = std(R{1},0,1,'omitnan')/sqrt(nS);
            band(ax, t(keep3), m(keep3), e(keep3), R{2}); plot(ax, t(keep3), m(keep3), '-', 'Color', R{2}, 'LineWidth', 1.1);
        end
    end
    decorate(ax, st, [cueOn w1], ciOn, true);
    if c == 1
        rowLabel(ax, rowLab{3}, st);
        text(ax, 0.02, 0.80, '\color[rgb]{0.165,0.471,0.839}chunk items  \color[rgb]{0.922,0.408,0.204}independent items', ...
            'Units', 'normalized', 'FontSize', 6, 'Interpreter', 'tex');
    end
end

% ---- row 4: M1 direction roses
edges = deg2rad(-195:30:165);
allRel = [];
for c = 1:nS + 1
    pax = polaraxes(tl); pax.Layout.Tile = 3*(nS+1) + c;
    if c <= nS
        E = Es{c}; ev = E.events; m = E.meta;
        q = ev.isMicro & ev.epoch == kCI & ev.onsetEcc <= 2 & m.include(ev.trialIdx);
        va = atan2d(E.geom.vertexDeg(:,2), E.geom.vertexDeg(:,1));
        rel = mod(ev.dir(q) - va(m.cue1Vertex(ev.trialIdx(q))) + 180, 360) - 180;
        allRel = [allRel; rel]; %#ok<AGROW>
        lab = sprintf('n = %d', numel(rel));
    else
        rel = allRel; lab = sprintf('pooled, n = %d', numel(rel));
    end
    cnt = histcounts(deg2rad(mod(rel + 195, 360) - 195), edges);
    pct = 100 * cnt / max(sum(cnt), 1);
    polarhistogram(pax, 'BinEdges', edges, 'BinCounts', pct, 'FaceColor', st.ink3, 'EdgeColor', 'w', 'FaceAlpha', 0.85);
    hold(pax, 'on');
    th = linspace(0, 2*pi, 90); polarplot(pax, th, 100/12 * ones(size(th)), '-', 'Color', st.indep, 'LineWidth', 0.8);
    polarplot(pax, [0 0], [0 max([pct 100/12])*1.1], '-', 'Color', st.chunk, 'LineWidth', 1.4);
    set(pax, 'ThetaZeroLocation', 'top', 'ThetaDir', 'clockwise', 'FontSize', 6, 'ThetaTick', 0:90:270, ...
        'ThetaTickLabel', {'cued','90','180','270'}, 'RAxisLocation', 45, 'Color', 'w');
    title(pax, lab, 'FontWeight', 'normal', 'FontSize', 6.5);
    if c == 1
        annotation(f, 'textbox', [0.01 0.405 0.9 0.02], 'String', rowLab{4}, 'EdgeColor', 'none', ...
            'FontSize', 7, 'FontWeight', 'bold', 'Color', st.ink, 'FontName', st.font, 'VerticalAlignment', 'bottom');
    end
end

% ---- row 5: P1 pupil
for c = 1:nS + 1
    ax = nexttile(tl, 4*(nS+1) + c); hold(ax, 'on'); tidy(ax, st, 6.5);
    for k = 1:2
        col = condColour(st, Asix.conds(k));
        if c <= nS
            m = smooth(squeeze(Asix.tc.pupil(c,k,:))'); se = smooth(squeeze(Asix.tcSE.pupil(c,k,:))');
        else
            X = smooth(squeeze(Asix.tc.pupil(:,k,:))); m = mean(X,1,'omitnan'); se = std(X,0,1,'omitnan')/sqrt(nS);
        end
        band(ax, t(keep), m(keep), se(keep), col); plot(ax, t(keep), m(keep), '-', 'Color', col, 'LineWidth', 1.1);
    end
    decorate(ax, st, [w0 w1], [cueOn ciOn], false);
    xlabel(ax, 'ms from encoding onset', 'FontSize', 6.5);
    if c == 1
        rowLabel(ax, rowLab{5}, st);
        text(ax, 0.02, 0.80, '\color[rgb]{0.165,0.471,0.839}chunk cue  \color[rgb]{0.922,0.408,0.204}independent cue', ...
            'Units', 'normalized', 'FontSize', 6, 'Interpreter', 'tex');
    end
end
finish(f, file); out = file;
end

function band(ax, t, m, e, col)
ok = ~isnan(m) & ~isnan(e);
if any(ok)
    fill(ax, [t(ok) fliplr(t(ok))], [m(ok)-e(ok) fliplr(m(ok)+e(ok))], col, 'EdgeColor', 'none', ...
        'FaceAlpha', 0.16, 'HandleVisibility', 'off');
end
end

function decorate(ax, st, xl, lines, zeroLine)
xlim(ax, xl);
xline(ax, lines, '-', 'Color', st.ink3, 'LineWidth', 0.5, 'HandleVisibility', 'off');
if zeroLine, yline(ax, 0, '-', 'Color', st.grid, 'LineWidth', 0.5, 'HandleVisibility', 'off'); end
end

function rowLabel(ax, txt, st)
text(ax, 0, 1.22, txt, 'Units', 'normalized', 'FontSize', 7, 'FontWeight', 'bold', 'Color', st.ink, 'Clipping', 'off');
end

function s = pfmtFig(p)
if p < 0.001, s = '< .001'; else, s = regexprep(sprintf('%.3f', p), '^0', ''); end
end

% -----------------------------------------------------------------------
function out = figLoad(S, st, file)
ids = {'L1','L2','L3'};
rowLab = {'Encoding (display on): per item, all items of each type', ...
          'Retention (blank): per item, all items of each type', ...
          'Cue interval: per uncued set-mate of the cued item'};
subjs = S.subjs; nS = numel(subjs);
f = newfig(17, 15);
tl = tiledlayout(f, 3, nS + 1, 'TileSpacing', 'loose', 'Padding', 'compact');
for r = 1:3
    t = find(strcmp({S.tests.id}, ids{r}));
    V = cell2mat(S.cells(t,:)');                  % subj x [chunk3 chunk6 indep3 indep6]
    for c = 1:nS + 1
        ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st, 6.5);
        if c <= nS, v = V(c,:); e = zeros(1,4); else, v = mean(V,1); e = std(V,0,1)/sqrt(nS); end
        errorbar(ax, [1 2], v([2 1]), e([2 1]), '-o', 'Color', st.chunk, 'MarkerFaceColor', st.chunk, 'MarkerSize', 3.5, 'LineWidth', 1.2, 'CapSize', 3);
        errorbar(ax, [1 2], v([4 3]), e([4 3]), '-o', 'Color', st.indep, 'MarkerFaceColor', st.indep, 'MarkerSize', 3.5, 'LineWidth', 1.2, 'CapSize', 3);
        set(ax, 'XTick', [1 2], 'XTickLabel', {'6 items', '3 items'}, 'XLim', [0.7 2.3]);
        yl = ylim(ax); ylim(ax, [0 yl(2)*1.15]);
        if c <= nS
            text(ax, 0.03, 0.97, sprintf('interaction %+.2f\n[%+.2f, %+.2f], p %s', S.effect(t,c), S.lo(t,c), S.hi(t,c), pfmtFig(S.p(t,c))), ...
                'Units', 'normalized', 'VerticalAlignment', 'top', 'FontSize', 5.8, 'Color', st.ink2);
            if r == 1, title(ax, ['sbj ' subjs{c}], 'FontWeight', 'normal', 'FontSize', 7.5); end
        else
            if r == 1, title(ax, 'mean of participants', 'FontWeight', 'normal', 'FontSize', 7.5); end
        end
        if c == 1
            text(ax, 0, 1.17, rowLab{r}, 'Units', 'normalized', 'FontSize', 7, 'FontWeight', 'bold', 'Color', st.ink);
            ylabel(ax, '% of samples per item', 'FontSize', 6.5);
            if r == 1
                text(ax, 0.03, 0.62, '\color[rgb]{0.165,0.471,0.839}chunk items\newline\color[rgb]{0.922,0.408,0.204}independent items', ...
                    'Units', 'normalized', 'FontSize', 6, 'Interpreter', 'tex');
            end
        end
    end
end
finish(f, file); out = file;
end

% -----------------------------------------------------------------------
function out = figElements(Es, st, file)
% Looking at each element of each triplet: chunk items vs independent items on
% the SAME vertices, in 3- vs 6-item displays.
nS = numel(Es);
posName = containers.Map({90, 30, -30, -90, -150, 150}, {'top','upper R','lower R','bottom','lower L','upper L'});
epochs = {'encoding', 'retention'};
f = newfig(17, 4.4*nS + 1.6);
tl = tiledlayout(f, nS, 4, 'TileSpacing', 'loose', 'Padding', 'compact');
for s = 1:nS
    E = Es{s}; A = group_eyeagg({E}, 'pairs'); TE = A.trial{1}; m = TE.meta;
    va = round(atan2d(E.geom.vertexDeg(:,2), E.geom.vertexDeg(:,1)));
    for eI = 1:2
        k = find(strcmp(A.ep.name, epochs{eI}));
        for setI = 1:2
            ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st, 6.5);
            vs = E.geom.sets(setI, :);
            [~, o] = sort(va(vs), 'descend'); vs = vs(o);
            lines = {2, 1, st.chunk, '-',  'chunk, 3 items'; ...
                     1, 1, st.chunk, '--', 'chunk, 6 items'; ...
                     3, 0, st.indep, '-',  'independent, 3 items'; ...
                     1, 0, st.indep, '--', 'independent, 6 items'};
            hs = gobjects(4,1);
            for L = 1:4
                vals = nan(1,3); ses = vals;
                for j = 1:3
                    v = vs(j);
                    sel = m.include & m.encodingType == lines{L,1} & m.vertType(:,v) == lines{L,2};
                    x = TE.vert(sel, k, v); x = x(~isnan(x));
                    vals(j) = mean(x); ses(j) = std(x)/sqrt(numel(x));
                end
                hs(L) = errorbar(ax, (1:3) + (L-2.5)*0.06, vals, ses, 'o', 'LineStyle', lines{L,4}, 'Color', lines{L,3}, ...
                    'MarkerFaceColor', lines{L,3}, 'MarkerSize', 3, 'LineWidth', 1, 'CapSize', 2);
            end
            set(ax, 'XTick', 1:3, 'XTickLabel', arrayfun(@(v) posName(va(v)), vs, 'UniformOutput', false), 'XLim', [0.6 3.4]);
            yl = ylim(ax); ylim(ax, [0 yl(2)]);
            title(ax, sprintf('sbj %s \\cdot %s \\cdot chunk %d vertices', E.subj, epochs{eI}, setI), 'FontWeight', 'normal', 'FontSize', 6.5, 'Interpreter', 'tex');
            if s == 1 && eI == 1 && setI == 1
                lg = legend(ax, hs, lines(:,5), 'Location', 'northoutside', 'NumColumns', 2, 'Box', 'off', 'FontSize', 6);
                lg.ItemTokenSize = [14 6];
            end
            if setI == 1 && eI == 1, ylabel(ax, '% of samples on the item', 'FontSize', 6.5); end
        end
    end
end
finish(f, file); out = file;
end

% -----------------------------------------------------------------------
function out = figFamiliarity(G, st, file)
F = G.famil; nS = numel(F.subjs);
f = newfig(17, 6.2);
ax = axes(f, 'Position', [0.08 0.16 0.5 0.76]); hold(ax, 'on'); tidy(ax, st, 7);
yline(ax, 0, '-', 'Color', st.grid);
hs = gobjects(nS+1, 1); names = cell(nS+1, 1);
for s = 1:nS
    col = st.subjCol(F.subjs{s});
    hs(s) = plot(ax, 1:6, F.advBlock(s,:), '-', 'Color', col, 'LineWidth', 1.1, 'Marker', st.subjMk(F.subjs{s}), ...
        'MarkerFaceColor', col, 'MarkerEdgeColor', 'w', 'MarkerSize', 4.5);
    names{s} = sprintf('sbj %s: slope %+.1f deg/block [%+.1f, %+.1f]', F.subjs{s}, F.advSlope(s), F.advSlopeLo(s), F.advSlopeHi(s));
end
hs(end) = plot(ax, 1:6, mean(F.advBlock, 1), '-', 'Color', st.ink, 'LineWidth', 2.2);
names{end} = 'mean of participants';
xlim(ax, [0.7 6.3]); set(ax, 'XTick', 1:6);
xlabel(ax, 'Block'); ylabel(ax, {'chunk advantage (deg)', 'independent minus chunk |error|, 6-item displays'});
lg = legend(ax, hs, names, 'Location', 'eastoutside', 'Box', 'off', 'FontSize', 6.2);
lg.Position(1) = 0.6; lg.ItemTokenSize = [14 8];
finish(f, file); out = file;
end

% -----------------------------------------------------------------------
function out = figPower(PW, st, file)
ids = {'G1','G2','L1','L2','L3','B4','X1','X2'};
f = newfig(17, 8.8);
tl = tiledlayout(f, 2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
for i = 1:numel(ids)
    t = find(strcmp({PW.tests.id}, ids{i}));
    ax = nexttile(tl); hold(ax, 'on'); tidy(ax, st, 6.5);
    yline(ax, 0.8, '-', 'Color', st.grid, 'LineWidth', 0.8);
    plot(ax, PW.Ns, PW.powObs(t,:), '-', 'Color', st.ink, 'LineWidth', 1.3);
    plot(ax, PW.Ns, PW.powHalf(t,:), '--', 'Color', st.ink2, 'LineWidth', 1.1);
    for q = {PW.N80obs(t), PW.N80half(t)}
        if ~isnan(q{1}) && q{1} <= max(PW.Ns), plot(ax, q{1}, 0.8, 'o', 'MarkerSize', 3.5, 'MarkerFaceColor', st.chunk, 'MarkerEdgeColor', 'w'); end
    end
    xlim(ax, [0 max(PW.Ns)]); ylim(ax, [0 1]);
    title(ax, sprintf('%s: N = %s (observed), %s (half)', ids{i}, nstr(PW.N80obs(t)), nstr(PW.N80half(t))), 'FontWeight', 'normal', 'FontSize', 6.8);
    if mod(i-1, 4) == 0, ylabel(ax, 'power'); end
    if i > 4, xlabel(ax, 'participants'); end
end
finish(f, file); out = file;
end

function s = nstr(n)
if isnan(n), s = 'n/a'; elseif n > 100, s = '>100'; else, s = sprintf('%d', n); end
end
