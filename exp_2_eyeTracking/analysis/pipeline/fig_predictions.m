function fig_predictions()
% Schematic of the design: the trial sequence, and
% the two competing gaze predictions after a cue into a learned chunk.
%
% Nothing here is data. It is a drawing of what each account predicts, so the
% logic of the primary test can be read at a glance.

P = paths_r0013('88');
s = fig_style(); H = fig_helpers();

f = H.newfig(24, 15);
tl = tiledlayout(f, 3, 2, 'Padding','compact','TileSpacing','compact');

%% ---------------------------------------------- trial sequence (full width)
ax = nexttile(tl, [1 2]); hold(ax,'on');
seg = { 'fixation', 0.5, s.col.grey
        'encoding', 2.0, s.col.blue
        'retention', 1.4, s.col.green
        'cue 1', 0.15, s.col.red
        'cue interval', 1.4, s.col.green
        'cue 2', 0.15, s.col.red
        'response', 1.5, s.col.grey };
x = 0;
for i = 1:size(seg,1)
    [nm, d, c] = seg{i,:};
    fill(ax, x+[0 d d 0], [0 0 1 1], c, 'EdgeColor','w', 'LineWidth',1, ...
        'FaceAlpha', 0.85);
    if d > 0.4
        text(ax, x+d/2, 0.5, sprintf('%s\n%g s', nm, d), 'HorizontalAlignment','center', ...
            'VerticalAlignment','middle', 'FontSize', 9, 'Color','w', 'FontWeight','bold');
    else
        text(ax, x+d/2, 1.28, nm, 'HorizontalAlignment','center', 'FontSize', 8, ...
            'Color', c, 'FontWeight','bold');
    end
    x = x + d;
end
% mark the two memory windows
plot(ax, [2.5 3.9], [-0.28 -0.28], '-', 'Color', s.col.green, 'LineWidth', 3);
plot(ax, [4.05 5.45], [-0.28 -0.28], '-', 'Color', s.col.green, 'LineWidth', 3);
text(ax, 3.2, -0.55, 'display blank', 'HorizontalAlignment','center', 'FontSize',8, 'Color', s.col.green);
text(ax, 4.75, -0.55, 'display blank', 'HorizontalAlignment','center', 'FontSize',8, 'Color', s.col.green);
xlim(ax, [-0.1 x+0.1]); ylim(ax, [-0.9 1.7]);
axis(ax,'off');

%% ------------------------------------------------- the two predictions
V = hexVerts();
chunkV = [1 3 5];        % the learned chunk, schematically
cued   = 3;
preds = { 'Item-specific retrieval', [0 0 1 0 0 0]
          'Pointer / whole-chunk retrieval', [0.55 0 1 0 0.55 0] };
for k = 1:2
    ax = nexttile(tl);
    drawHexPred(ax, V, chunkV, cued, preds{k,2}, s);
    title(ax, preds{k,1}, 'FontSize', 11);
end

%% ------------------------------------------------- predicted time courses
for k = 1:2
    ax = nexttile(tl); hold(ax,'on');
    t = 0:10:1400;
    cuedCurve = 0.12 + 0.38 * gaussk(t, 420, 260);
    if k == 1
        mateCurve = 0.04 + 0.02 * gaussk(t, 500, 300);
    else
        mateCurve = 0.04 + 0.24 * gaussk(t, 620, 320);
    end
    base = 0.05 + 0.01 * gaussk(t, 500, 300);
    plot(ax, t, cuedCurve, '-', 'Color', s.col.red, 'LineWidth', 2);
    plot(ax, t, mateCurve, '-', 'Color', s.col.blue, 'LineWidth', 2);
    plot(ax, t, base, '--', 'Color', s.col.grey, 'LineWidth', 1.4);
    xlim(ax,[0 1400]); ylim(ax,[0 0.6]);
    xlabel(ax, 'ms from cue onset'); ylabel(ax, 'P(gaze in AOI)');
    if k == 1
        legend(ax, {'cued chunk item', 'the two non-cued chunk items', ...
                    'non-chunk baseline (C1)'}, 'Box','off', 'Location','northeast', ...
                    'FontSize', 8);
    end
    title(ax, 'predicted', 'FontSize', 9, 'FontWeight','normal');
end

title(tl, 'The primary test: where does gaze go after a cue into a learned chunk?', ...
    'FontWeight','bold', 'FontSize', 12);
subtitle(tl, ['Top: one trial. The two green windows carry the memory measures - ' ...
    'the display is blank throughout both.'], 'FontSize', 9.5);
H.finish(f, fullfile(P.figDirShared, 'fig00_predictions.png'));
end

function V = hexVerts()
a = (30:60:330)';
V = [cosd(a), sind(a)];
end

function drawHexPred(ax, V, chunkV, cued, weight, s)
hold(ax,'on');
plot(ax, V([1:6 1],1), V([1:6 1],2), '-', 'Color', [0 0 0 0.25], 'LineWidth', 1);
th = linspace(0, 2*pi, 80);
for v = 1:6
    isChunk = any(chunkV == v);
    % predicted looking, as a filled halo
    if weight(v) > 0
        r = 0.19 + 0.24*weight(v);
        fill(ax, V(v,1)+r*cos(th), V(v,2)+r*sin(th), s.col.blue, ...
            'EdgeColor','none', 'FaceAlpha', 0.16 + 0.5*weight(v));
    end
    if isChunk
        fc = s.col.blue; ec = s.col.blue;
    else
        fc = [0.86 0.86 0.86]; ec = [0.65 0.65 0.65];
    end
    fill(ax, V(v,1)+0.18*cos(th), V(v,2)+0.18*sin(th), fc, 'EdgeColor', ec, 'LineWidth', 1);
end
% the cue: a wedge at centre pointing at the cued vertex
ang = atan2d(V(cued,2), V(cued,1));
w = 30;
aa = deg2rad(linspace(ang-w, ang+w, 24));
fill(ax, [0 0.38*cos(aa) 0], [0 0.38*sin(aa) 0], s.col.red, 'EdgeColor','none');
text(ax, V(cued,1)*1.62, V(cued,2)*1.62, 'cued', 'HorizontalAlignment','center', ...
    'FontSize', 9, 'Color', s.col.red, 'FontWeight','bold');
axis(ax, 'equal'); xlim(ax,[-1.5 1.5]); ylim(ax,[-1.32 1.32]);
set(ax,'YDir','reverse'); axis(ax,'off');
end

function y = gaussk(t, mu, sd)
y = exp(-0.5*((t-mu)/sd).^2);
end
