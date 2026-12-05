function h = fig_helpers()
% Small plotting utilities shared by the figure scripts.
h.newfig     = @newfig;
h.finish     = @finish;
h.barCI      = @barCI;
h.shade      = @shade;
h.wilsonCI   = @wilsonCI;
h.bootCI     = @bootCI;
h.mixtureFit = @mixtureFit;
h.circSD     = @circSD;
h.drawHex    = @drawHex;
end

function f = newfig(w, hgt)
f = figure('Visible','off','Units','centimeters','Position',[2 2 w hgt], ...
    'Color','w','PaperUnits','centimeters','PaperPosition',[0 0 w hgt], ...
    'PaperSize',[w hgt]);
end

function finish(f, outfile)
% MATLAB R2026a inherits a dark desktop theme into new axes, which turns every
% panel background black regardless of the figure colour. Force the light
% palette explicitly on every graphics object before printing.
s = fig_style();
set(findall(f,'-property','FontName'), 'FontName', s.font);

ax = findall(f, 'Type', 'axes');
for a = ax(:)'
    if strcmp(get(a,'XColor'), 'none') || isequal(get(a,'XColor'), 'none')
        set(a, 'Color', 'w');
    else
        set(a, 'Color','w', 'XColor','k', 'YColor','k', 'ZColor','k');
    end
    set(a, 'FontSize', s.axFontSize, 'Box','off', 'TickDir','out', ...
        'Layer','top', 'LineWidth', 0.75, 'GridColor', [0.15 0.15 0.15]);
    set(get(a,'Title'),  'Color','k');
    set(get(a,'XLabel'), 'Color','k');
    set(get(a,'YLabel'), 'Color','k');
end
for a = findall(f, 'Type', 'polaraxes')'
    set(a, 'Color','w', 'RColor','k', 'ThetaColor','k', 'FontSize', s.axFontSize);
    set(get(a,'Title'), 'Color','k');
end
set(findall(f, 'Type', 'legend'), 'TextColor','k', 'Color','w', 'EdgeColor','none');
set(findall(f, 'Type', 'colorbar'), 'Color','k');
set(findall(f, 'Type', 'text'), 'Color', 'k');
for t = findall(f, 'Type', 'tiledlayout')'
    % Title and Subtitle of a tiledlayout are not caught by the findall above.
    for prop = {'Title', 'Subtitle'}
        try, set(get(t, prop{1}), 'Color', 'k'); catch, end
    end
end
set(f, 'Color', 'w', 'InvertHardcopy', 'off');

print(f, outfile, '-dpng', '-r200');
close(f);
fprintf('    %s\n', outfile);
end

function barCI(ax, x, y, lo, hi, col, w)
if nargin < 7, w = 0.65; end
hold(ax,'on');
for i = 1:numel(x)
    c = col; if size(col,1) > 1, c = col(i,:); end
    fill(ax, x(i)+[-1 1 1 -1]*w/2, [0 0 y(i) y(i)], c, ...
        'EdgeColor','none', 'FaceAlpha', 0.85);
    plot(ax, [x(i) x(i)], [lo(i) hi(i)], 'k-', 'LineWidth', 1);
    plot(ax, x(i)+[-1 1]*w/6, [lo(i) lo(i)], 'k-', 'LineWidth', 1);
    plot(ax, x(i)+[-1 1]*w/6, [hi(i) hi(i)], 'k-', 'LineWidth', 1);
end
end

function h = shade(ax, t, m, e, col)
% Returns the LINE handle. Each series draws two objects (band + line), so a
% legend built from axes children would pair the wrong name with the wrong
% series; callers must collect these handles and pass them to legend.
t = t(:)'; m = m(:)'; e = e(:)';
ok = ~isnan(m) & ~isnan(e);
if any(ok)
    hb = fill(ax, [t(ok) fliplr(t(ok))], [m(ok)-e(ok) fliplr(m(ok)+e(ok))], col, ...
        'EdgeColor','none','FaceAlpha',0.18);
    set(get(get(hb,'Annotation'),'LegendInformation'), 'IconDisplayStyle','off');
end
h = plot(ax, t, m, '-', 'Color', col, 'LineWidth', 1.6);
end

function [lo, hi] = wilsonCI(k, n)
% Wilson score interval - behaves at proportions near 0 and 1, unlike normal.
z = 1.96;
if n == 0, lo = NaN; hi = NaN; return; end
p = k/n;
d = 1 + z^2/n;
c = p + z^2/(2*n);
r = z * sqrt(p*(1-p)/n + z^2/(4*n^2));
lo = (c - r)/d; hi = (c + r)/d;
end

function [lo, hi] = bootCI(x, nboot, fn)
if nargin < 2, nboot = 2000; end
if nargin < 3, fn = @mean; end
x = x(~isnan(x));
if numel(x) < 3, lo = NaN; hi = NaN; return; end
n = numel(x);
b = zeros(nboot,1);
for i = 1:nboot
    b(i) = fn(x(randi(n, n, 1)));
end
lo = prctile(b, 2.5); hi = prctile(b, 97.5);
end

function out = mixtureFit(errDeg)
% Two-component mixture of a von Mises (memory) and a uniform (guessing),
% the standard decomposition for continuous-report errors.
% Returns guess rate, kappa, and the equivalent SD in degrees.
e = errDeg(~isnan(errDeg));
out = struct('n', numel(e), 'guessRate', NaN, 'kappa', NaN, 'sdDeg', NaN, ...
    'maeDeg', NaN, 'circSDdeg', NaN);
if numel(e) < 15, return; end
out.maeDeg = mean(abs(e));
out.circSDdeg = circSD(e);
x = deg2rad(e);
nll = @(pr) -sum(log( (1-pr(1)) .* exp(pr(2)*cos(x)) ./ (2*pi*besseli(0,pr(2))) ...
                      + pr(1)/(2*pi) ));
best = inf; bp = [NaN NaN];
for g0 = [0.05 0.2 0.5]
    for k0 = [1 4 12]
        try
            p = fminsearch(@(q) nll([clamp(q(1),0,1) max(q(2),0.01)]), [g0 k0], ...
                optimset('Display','off','MaxIter',800,'MaxFunEvals',800));
            v = nll([clamp(p(1),0,1) max(p(2),0.01)]);
            if v < best, best = v; bp = [clamp(p(1),0,1) max(p(2),0.01)]; end
        catch
        end
    end
end
out.guessRate = bp(1);
out.kappa = bp(2);
out.sdDeg = rad2deg(sqrt(-2*log(besseli(1,bp(2))/besseli(0,bp(2)))));
end

function v = clamp(x, a, b), v = min(max(x,a),b); end

function s = circSD(errDeg)
e = deg2rad(errDeg(~isnan(errDeg)));
R = abs(mean(exp(1i*e)));
s = rad2deg(sqrt(-2*log(R)));
end

function drawHex(ax, g, opt)
% Hexagon frame, vertices and AOI circles, in display coordinates.
if nargin < 3, opt = struct(); end
if ~isfield(opt,'aoi'), opt.aoi = true; end
if ~isfield(opt,'labels'), opt.labels = true; end
hold(ax,'on');
V = g.vertex;
plot(ax, V([1:6 1],1), V([1:6 1],2), '-', 'Color', [0 0 0 0.35], 'LineWidth', 1);
th = linspace(0, 2*pi, 60);
for v = 1:6
    if opt.aoi
        plot(ax, V(v,1)+g.aoiRadiusPx*cos(th), V(v,2)+g.aoiRadiusPx*sin(th), ...
            '-', 'Color', [0 0 0 0.45], 'LineWidth', 0.8);
    end
    if opt.labels
        text(ax, V(v,1), V(v,2), sprintf('%d', v), 'HorizontalAlignment','center', ...
            'VerticalAlignment','middle', 'FontSize', 9, 'Color', [0 0 0 0.8]);
    end
end
plot(ax, g.center(1), g.center(2), '+', 'Color', [0 0 0 0.6], 'MarkerSize', 8, 'LineWidth', 1);
end
