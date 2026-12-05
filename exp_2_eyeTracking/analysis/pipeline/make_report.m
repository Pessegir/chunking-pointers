function out = make_report(subj)
%MAKE_REPORT  Write the single-participant report from the saved stage outputs.
%
%   make_report('101')
%
% Called at the end of run_subject, so a finished session produces its own
% readout with no hand-writing. Everything here is pulled from the stage .mat
% files - if a number appears in the report it came from the data, not from a
% template.
%
% The report deliberately leads with data QUALITY and integrity rather than
% results. For a single participant the results are not evidence; what the
% report is for is deciding whether the session is usable and whether anything
% in the apparatus went wrong.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
g = @(f, v) getfield(load(fullfile(P.resDir, sprintf(f, P.subj))), v); %#ok<GFLD>

B  = g('behaviour_sbj%s.mat','B');
T  = g('trials_sbj%s.mat','T');
R  = g('measures_sbj%s.mat','R');
MS = g('microsacc_sbj%s.mat','MS');
D  = g('drift_sbj%s.mat','D');
ST = g('stats_behaviour_sbj%s.mat','ST');
M = B.main; Q = T.qual;

haveMouse = exist(fullfile(P.resDir, sprintf('mousetrace_sbj%s.mat', P.subj)), 'file') == 2;
if haveMouse, MT = g('mousetrace_sbj%s.mat','MT'); end

out = fullfile(P.repDir, sprintf('REPORT_sbj%s.md', P.subj));
fid = fopen(out, 'w'); cl = onCleanup(@() fclose(fid));
w = @(varargin) fprintf(fid, varargin{:});

w('# r0013 session report - subject %s\n\n', P.subj);
w('Generated %s by `make_report`. Every number is read from the saved\n', ...
  datestr(now, 'yyyy-mm-dd HH:MM')); %#ok<TNOW1,DATST>
w('stage outputs; nothing here is hand-entered.\n\n');
w('**%d main trials** in %d blocks | learning %d trials | %s, %g Hz, %s\n\n', ...
  height(M), numel(unique(M.block)), height(B.learn), ...
  strtrim(T.hdr.trackerVersion), T.hdr.sampleRate, T.hdr.eyesRecorded);

%% ---- verdict
w('## Is this session usable?\n\n');
flags = {};
if median(Q.pctValid) < 85, flags{end+1} = sprintf('tracking loss (median %.0f%% valid)', median(Q.pctValid)); end
if D.meanVectorMag > R.geom.aoiRadiusDeg, flags{end+1} = sprintf('gaze offset %.2f deg exceeds the %.1f deg AOI radius', D.meanVectorMag, R.geom.aoiRadiusDeg); end
if mean(M.correct) < 0.4, flags{end+1} = sprintf('accuracy %.0f%% is near chance', 100*mean(M.correct)); end
if T.msgLoss.totalLost > 50, flags{end+1} = sprintf('%d EDF messages lost', T.msgLoss.totalLost); end
if isempty(flags)
    w('No blocking problems found.\n\n');
else
    w('**Check these before using the data:**\n\n');
    for i = 1:numel(flags), w('- %s\n', flags{i}); end
    w('\n');
end

fn = fieldnames(B.qc);
w('| integrity check | |\n|---|---|\n');
for i = 1:numel(fn)
    mark = 'ok'; if ~B.qc.(fn{i}).ok, mark = '**FAIL**'; end
    w('| %s | %s - %s |\n', fn{i}, mark, B.qc.(fn{i}).msg);
end

%% ---- behaviour
w('\n## Behaviour\n\n');
w('Hit rate **%.3f** (|error| <= %g deg), mean |error| **%.1f deg**, median RT %.2f s.\n', ...
  mean(M.correct), B.cfg.p.continuousToleranceDeg, mean(abs(M.hueErrorDeg),'omitnan'), median(M.rt));
w('Mixture fit: SD %.1f deg, guess rate %.2f.\n\n', ST.mixture.all.sdDeg, ST.mixture.all.guessRate);
w('| condition | n | hit rate | mean \\|err\\| | median RT |\n|---|---|---|---|---|\n');
for et = [2 3 1]
    k = M.encodingType == et; nm = {'6 mixed','3 chunk','3 non-chunk'};
    w('| %s | %d | %.3f | %.1f deg | %.2f s |\n', nm{(et==1)+(et==2)*2+(et==3)*3}, ...
      sum(k), mean(M.correct(k)), mean(abs(M.hueErrorDeg(k)),'omitnan'), median(M.rt(k)));
end
w('| chunk probed | %d | %.3f | %.1f deg | %.2f s |\n', sum(M.probedIsChunk==1), ...
  mean(M.correct(M.probedIsChunk==1)), mean(abs(M.hueErrorDeg(M.probedIsChunk==1)),'omitnan'), ...
  median(M.rt(M.probedIsChunk==1)));
w('| non-chunk probed | %d | %.3f | %.1f deg | %.2f s |\n', sum(M.probedIsChunk==0), ...
  mean(M.correct(M.probedIsChunk==0)), mean(abs(M.hueErrorDeg(M.probedIsChunk==0)),'omitnan'), ...
  median(M.rt(M.probedIsChunk==0)));
w('\nSwaps: %d responses landed on the probed item, %d on a different shown item, %d on neither.\n', ...
  sum(M.matchedItem==1), sum(M.matchedItem==0), sum(isnan(M.matchedItem)));
w('\n![behaviour](../figs/sbj_%s/fig02_cells.png)\n\n![contrasts](../figs/sbj_%s/fig03_contrasts.png)\n', P.subj, P.subj);

%% ---- eye quality
w('\n## Eye data quality\n\n');
w('| | |\n|---|---|\n');
w('| valid gaze samples | median %.1f%%, %d trials below 80%% |\n', median(Q.pctValid), sum(Q.pctValid<80));
w('| blinks | %.2f per trial, median %.0f ms |\n', mean(Q.nBlink), median(Q.medBlinkDur,'omitnan'));
w('| baseline gaze offset | %.2f deg, systematic ratio %.2f |\n', D.meanVectorMag, D.systematicRatio);
w('| drift | %+.3f deg/min horizontal (r = %+.2f, p = %.2g) |\n', D.driftPerMin(1), D.rTimeX, D.pTimeX);
w('| EDF messages lost | %d across %d trials |\n', T.msgLoss.totalLost, T.msgLoss.nTrialsAffected);
w('| px/deg | %.2f screenCal vs %.2f tracker (%.0f%% apart) |\n', ...
  T.geom.pxPerDeg_screenCal, T.geom.pxPerDeg_tracker, ...
  100*abs(T.geom.pxPerDeg_screenCal-T.geom.pxPerDeg_tracker)/T.geom.pxPerDeg_tracker);
w('\n![quality](../figs/sbj_%s/fig05_quality.png)\n', P.subj);

%% ---- gaze
w('\n## Gaze\n\n');
wi = find(strcmp({R.win.name},'cueInterval'));
w('**The primary test.** During the cue interval the participant spent **%.1f%%**\n', ...
  100*mean(R.dwell(:,wi,strcmp(R.cats,'centre')),'omitnan'));
w('of the time within %.1f deg of centre, made %.2f fixations, and entered the\n', ...
  R.opt.centreRadiusDeg, mean(R.nFixWin(:,wi),'omitnan'));
w('probed AOI on **%d of %d trials**.\n\n', sum(~isnan(R.entryProbedMs(:,wi))), height(M));
if sum(~isnan(R.entryProbedMs(:,wi))) < 0.1*height(M)
    w('> That is too few to analyse. If the free-viewing instruction and the enlarged\n');
    w('> cue are both in place, the next lever is the cue SHAPE, not its size.\n\n');
end
w('| window | probed | chunk mate | other item | centre |\n|---|---|---|---|---|\n');
for k = 1:numel(R.win)
    w('| %s | %.3f | %.3f | %.3f | %.3f |\n', R.win(k).name, ...
      mean(R.dwell(:,k,1),'omitnan'), mean(R.dwell(:,k,3),'omitnan'), ...
      mean(R.dwell(:,k,4),'omitnan'), mean(R.dwell(:,k,6),'omitnan'));
end
w('\n![heatmaps](../figs/sbj_%s/fig06_heatmaps.png)\n\n![time course](../figs/sbj_%s/fig09_proportion_over_time.png)\n', P.subj, P.subj);

%% ---- pupil and microsaccades
w('\n## Pupil and microsaccades\n\n');
t = R.pupilT; seg = t >= 2000 & t < 2800;
w('| group | pupil, retention window (a.u.) |\n|---|---|\n');
grp = {'chunk probed', R.meta.probedIsChunk==1; 'non-chunk probed', R.meta.probedIsChunk==0; ...
       'correct', R.meta.correct==1; 'incorrect', R.meta.correct==0};
for i = 1:size(grp,1)
    w('| %s | %+.1f |\n', grp{i,1}, mean(mean(R.pupil(grp{i,2}, seg),2,'omitnan'),'omitnan'));
end
w('\n%d microsaccades, %.2f per trial, median amplitude %.2f deg.\n', ...
  height(MS.events), mean(MS.perTrial.nMS), median(MS.events.ampDeg));
w('Cue interval: %d toward vs %d away from the probed vertex (p = %.3f).\n', ...
  MS.cueIntervalBias.toward, MS.cueIntervalBias.away, MS.cueIntervalBias.p);
w('\n![pupil](../figs/sbj_%s/fig11_pupil.png)\n\n![microsaccades](../figs/sbj_%s/fig12_microsaccades.png)\n', P.subj, P.subj);

%% ---- mouse
if haveMouse
    X = MT.perTrial;
    w('\n## Response trajectories\n\n');
    w('Time to first movement %.2f s of a %.2f s response; directness %.2f;\n', ...
      median(X.tFirstMove,'omitnan'), median(X.rt,'omitnan'), median(X.directness,'omitnan'));
    w('%.2f direction reversals per trial.\n\n', mean(X.nReversals,'omitnan'));
    ch = X.probedIsChunk == 1 & X.nMates > 0 & X.nNonChunkItems > 0;
    if any(ch)
        pm = X.dwellMateMs(ch)./X.nMates(ch); pn = X.dwellNonChunkMs(ch)./X.nNonChunkItems(ch);
        w('On the %d chunk-probed trials, dwell per non-target item within %g deg:\n', ...
          sum(ch), MT.opt.nearDeg);
        w('**%.1f ms per chunk-mate** vs **%.1f ms per non-chunk item**, at mean hue\n', ...
          mean(pm,'omitnan'), mean(pn,'omitnan'));
        w('distances of %.0f and %.0f deg from the target.\n\n', ...
          mean(X.mateDistDeg(ch),'omitnan'), mean(X.nonChunkDistDeg(ch),'omitnan'));
        w('> Read the distances first. If they differ, the dwell difference is partly\n');
        w('> geometry - hues nearer the target are transited on the way regardless.\n\n');
    end
    w('![trajectories](../figs/sbj_%s/fig13_mousetrace.png)\n', P.subj);
end

w('\n---\n\n*Single participant. These are checks that the apparatus works, not results.*\n');
fprintf('  wrote %s\n', out);

% Same content as a self-contained page, generated FROM the markdown so the two
% cannot drift apart. Figures embedded as data URIs - the Artifact viewer blocks
% every external request, so linked images would render broken.
clear cl   % close the markdown file before reading it back
htmlOut = fullfile(P.repDir, sprintf('report_sbj%s.html', P.subj));
md2html(out, htmlOut, P.figDir);
fprintf('  wrote %s (%.1f MB)\n', htmlOut, dir(htmlOut).bytes/1e6);
end
