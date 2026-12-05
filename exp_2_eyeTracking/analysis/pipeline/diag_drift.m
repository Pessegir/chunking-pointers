function D = diag_drift(subj)
% Is the baseline gaze offset a systematic calibration/drift error, or just
% the participant looking around during the ITI?
%
% The distinction matters. A systematic offset shifts every AOI hit rate in
% the same direction and has to be corrected before scoring; scatter around
% centre is noise that averages out. The experiment runs no drift correction
% at any point, so this is the only check available after the fact.
%
% During the ITI the screen shows the fixation circle plus the hexagon frame,
% so the participant has an explicit target: median gaze there is a fair
% estimate of the offset between reported and true gaze.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
S = load(fullfile(P.resDir, sprintf('trials_sbj%s.mat', P.subj)));
T = S.T; g = T.geom; tr = T.main;
n = numel(tr);

D.trial = nan(n,1); D.dx = nan(n,1); D.dy = nan(n,1);
D.block = nan(n,1); D.tSess = nan(n,1);
for i = 1:n
    a = tr(i);
    if isnan(a.ev.baseline), continue; end
    w = a.t >= a.ev.baseline & a.t <= a.ev.trialEnd & a.valid;
    if ~any(w), continue; end
    D.trial(i) = a.trial;  D.block(i) = a.block;
    D.dx(i) = median(a.x(w)) - g.center(1);
    D.dy(i) = median(a.y(w)) - g.center(2);
    D.tSess(i) = a.ev.trialStart;
end
D.tSess = (D.tSess - min(D.tSess)) / 60000;          % minutes into the session
D.dxDeg = D.dx / g.pxPerDeg;
D.dyDeg = D.dy / g.pxPerDeg;
D.rDeg  = hypot(D.dxDeg, D.dyDeg);

ok = ~isnan(D.rDeg);
D.medianOffsetDeg = median(D.rDeg(ok));
D.meanVectorDeg   = [mean(D.dxDeg(ok)) mean(D.dyDeg(ok))];
D.meanVectorMag   = hypot(D.meanVectorDeg(1), D.meanVectorDeg(2));
% If the offset is systematic, the mean vector length is close to the mean
% radial distance. If it is scatter, the vectors cancel and it is much less.
D.systematicRatio = D.meanVectorMag / mean(D.rDeg(ok));

% Drift over time: does the offset grow through the session?
b = [ones(sum(ok),1) D.tSess(ok)] \ [D.dxDeg(ok) D.dyDeg(ok)];
D.driftPerMin = b(2,:);
[rx, px] = corrcoef(D.tSess(ok), D.dxDeg(ok));
[ry, py] = corrcoef(D.tSess(ok), D.dyDeg(ok));
D.rTimeX = rx(1,2); D.pTimeX = px(1,2);
D.rTimeY = ry(1,2); D.pTimeY = py(1,2);

fprintf('\n--- baseline gaze offset (ITI, fixation circle on screen) ---\n');
fprintf('  median radial offset      %.2f deg\n', D.medianOffsetDeg);
fprintf('  mean offset vector        [%+.2f %+.2f] deg, magnitude %.2f\n', ...
    D.meanVectorDeg, D.meanVectorMag);
fprintf('  systematic ratio          %.2f  (1 = pure bias, 0 = pure scatter)\n', ...
    D.systematicRatio);
fprintf('  drift per minute          [%+.3f %+.3f] deg/min\n', D.driftPerMin);
fprintf('  offset vs time            x: r=%+.2f p=%.3g | y: r=%+.2f p=%.3g\n', ...
    D.rTimeX, D.pTimeX, D.rTimeY, D.pTimeY);
fprintf('  trials > 1 deg  %d / %d      > 2 deg  %d / %d\n', ...
    sum(D.rDeg > 1), sum(ok), sum(D.rDeg > 2), sum(ok));

% AOI consequence: how far is the mean offset relative to the AOI radius?
fprintf('  AOI radius %.0f px (%.1f deg); mean bias is %.0f%% of it\n', ...
    g.aoiRadiusPx, g.aoiRadiusDeg, 100*D.meanVectorMag/g.aoiRadiusDeg);

save(fullfile(P.resDir, sprintf('drift_sbj%s.mat', P.subj)), 'D');
end
