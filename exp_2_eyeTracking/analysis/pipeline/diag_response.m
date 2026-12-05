function diag_response(subj)
% Main-phase hit rate is near chance. Before reading anything into that, rule
% out the alternatives: a broken hue mapping, a wheel the participant never
% engaged with, or a scoring error.
%
% Chance on the continuous wheel is 2*tolerance/360 for the hit rate and
% 90 deg for mean absolute error.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
S = load(fullfile(P.resDir, sprintf('behaviour_sbj%s.mat', P.subj))); B = S.B;
M = B.main; Pr = B.practice; L = B.learn;
tol = B.cfg.p.continuousToleranceDeg;
H = fig_helpers();

chanceHit = 2*tol/360;
fprintf('\n--- is the main-phase response above chance? ---\n');
fprintf('  chance hit rate           %.3f   observed %.3f  (%d/%d)\n', ...
    chanceHit, mean(M.correct), sum(M.correct), height(M));
[~, pbin] = binofit(sum(M.correct), height(M));
p = 1 - binocdf(sum(M.correct)-1, height(M), chanceHit);
fprintf('  one-sided binomial vs chance   p = %.3f   [95%% CI %.3f %.3f]\n', ...
    p, pbin(1), pbin(2));
fprintf('  chance mean |error| 90 deg     observed %.1f deg\n', ...
    mean(abs(M.hueErrorDeg),'omitnan'));

% Rayleigh test: is the error distribution non-uniform at all?
e = deg2rad(M.hueErrorDeg(~isnan(M.hueErrorDeg)));
n = numel(e); Rbar = abs(mean(exp(1i*e)));
Z = n * Rbar^2;
pray = exp(-Z) * (1 + (2*Z - Z^2)/(4*n));
fprintf('  Rayleigh on errors        Rbar = %.3f, Z = %.2f, p = %.4f\n', Rbar, Z, pray);
mx = H.mixtureFit(M.hueErrorDeg);
fprintf('  mixture fit               guess rate %.2f, SD %.1f deg (n=%d)\n', ...
    mx.guessRate, mx.sdDeg, mx.n);

fprintf('\n--- same test on the practice block and the learning phase ---\n');
fprintf('  practice hit rate         %.3f (%d/%d), mean |err| %.1f deg\n', ...
    mean(Pr.correct), sum(Pr.correct), height(Pr), mean(abs(Pr.hueErrorDeg),'omitnan'));
fprintf('  learning hit rate         %.3f (%d/%d)  [12-alternative wheel, chance %.3f]\n', ...
    mean(L.correct), sum(L.correct), height(L), 1/12);
fprintf('  learning last 12 trials   %.3f\n', mean(L.correct(end-11:end)));

fprintf('\n--- is the participant clicking, or just clicking anywhere? ---\n');
fprintf('  responded hue: Rayleigh    ');
r = deg2rad(M.respHueDeg(~isnan(M.respHueDeg)));
nr = numel(r); Rr = abs(mean(exp(1i*r))); Zr = nr*Rr^2;
fprintf('Rbar = %.3f, p = %.4f  (a strong bias means a fixed screen spot)\n', ...
    Rr, exp(-Zr)*(1+(2*Zr-Zr^2)/(4*nr)));
fprintf('  target hue: Rayleigh       ');
tg = deg2rad(M.targetHueDeg(~isnan(M.targetHueDeg)));
nt = numel(tg); Rt = abs(mean(exp(1i*tg))); Zt = nt*Rt^2;
fprintf('Rbar = %.3f, p = %.4f  (should be flat by design)\n', ...
    Rt, exp(-Zt)*(1+(2*Zt-Zt^2)/(4*nt)));

fprintf('\n--- does the response track the target at all? ---\n');
[rc, pc] = circCorr(deg2rad(M.targetHueTrueDeg), deg2rad(M.respHueDeg));
fprintf('  circular corr(true target, response)   r = %+.3f, p = %.4f\n', rc, pc);
[rl, pl] = circCorr(deg2rad(M.targetHueDeg), deg2rad(M.respHueDeg));
fprintf('  circular corr(labelled target, resp)   r = %+.3f, p = %.4f   <- what the experiment scored\n', rl, pl);

% Only the 12 pool hues are ever correct answers, so a participant who
% understood the task should land near one of them.
d = min(abs(mod(M.respHueDeg - B.cfg.poolHueTrue' + 180, 360) - 180), [], 2);
fprintf('  |response - nearest pool hue|: median %.1f deg (uniform would be 7.5)\n', ...
    median(d,'omitnan'));

fprintf('\n--- swap errors (response within tolerance of a shown item) ---\n');
fprintf('  probed item %d | a different shown item %d | neither %d\n', ...
    sum(M.matchedItem==1), sum(M.matchedItem==0), sum(isnan(M.matchedItem)));

fprintf('\n--- by set size (does 3 items beat 6?) ---\n');
for et = [2 3 1]
    k = M.encodingType == et;
    lbl = {'6 mixed','3 chunk','3 nonchunk'};
    nm = lbl{(et==1)*1 + (et==2)*2 + (et==3)*3};
    fprintf('  %-11s n=%3d  hit %.3f  mean|err| %5.1f  medianRT %.2f s\n', ...
        nm, sum(k), mean(M.correct(k)), mean(abs(M.hueErrorDeg(k)),'omitnan'), ...
        median(M.rt(k)));
end

fprintf('\n--- first vs second half of the completed blocks ---\n');
h1 = M.block <= 2; h2 = M.block == 3;
fprintf('  blocks 1-2  hit %.3f  mean|err| %.1f\n', mean(M.correct(h1)), ...
    mean(abs(M.hueErrorDeg(h1)),'omitnan'));
fprintf('  block 3     hit %.3f  mean|err| %.1f\n', mean(M.correct(h2)), ...
    mean(abs(M.hueErrorDeg(h2)),'omitnan'));
end

function [r, p] = circCorr(a, b)
ok = ~isnan(a) & ~isnan(b);
a = a(ok); b = b(ok); n = numel(a);
am = angle(mean(exp(1i*a))); bm = angle(mean(exp(1i*b)));
num = sum(sin(a-am) .* sin(b-bm));
den = sqrt(sum(sin(a-am).^2) * sum(sin(b-bm).^2));
r = num/den;
l20 = mean(sin(a-am).^2); l02 = mean(sin(b-bm).^2);
l22 = mean(sin(a-am).^2 .* sin(b-bm).^2);
z = sqrt((n*l20*l02)/l22) * r;
p = 2*(1 - normcdf(abs(z)));
end
