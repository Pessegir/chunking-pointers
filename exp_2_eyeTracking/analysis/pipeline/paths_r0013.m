function P = paths_r0013(subj)
% Central path config for the r0013 pilot analysis.
% Everything downstream asks this function where things live, so moving the
% data folder is a one-line change here rather than a grep across the tree.

if nargin < 1, subj = '88'; end
subj = char(string(subj));

thisDir  = fileparts(mfilename('fullpath'));          % .../analysis/pipeline
P.analysisDir = fileparts(thisDir);                   % .../analysis
P.expRoot     = fileparts(P.analysisDir);             % .../exp_2_eyeTracking
P.repoRoot    = fileparts(P.expRoot);

P.subj = subj;

% The pilot folder was dropped at the repository root rather than under
% exp_2_eyeTracking/data_r0013/. Look in both, prefer whichever exists.
cand = { fullfile(P.repoRoot, ['sbj_' subj]), ...
         fullfile(P.expRoot, 'data_r0013', ['sbj_' subj]) };
P.dataDir = '';
for i = 1:numel(cand)
    if exist(cand{i}, 'dir'), P.dataDir = cand{i}; break; end
end
assert(~isempty(P.dataDir), 'paths_r0013:noData', ...
    'No data folder for subject %s in:\n  %s\n  %s', subj, cand{1}, cand{2});

% Scratch for the big intermediate files - never inside the repo.
P.workDir = fullfile(tempdir, 'r0013_work', ['sbj_' subj]);
if ~exist(P.workDir, 'dir'), mkdir(P.workDir); end

P.ascDir  = P.workDir;
% Figures go in a PER-SUBJECT folder. They used to share one directory, so
% analysing a second participant silently overwrote the first's figures and left
% their report pointing at somebody else's data.
P.figDirShared = fullfile(P.analysisDir, 'figs');
P.figDir  = fullfile(P.figDirShared, ['sbj_' subj]);
P.resDir  = fullfile(P.analysisDir, 'results');
P.repDir  = fullfile(P.analysisDir, 'report');
for d = {P.figDirShared, P.figDir, P.resDir, P.repDir}
    if ~exist(d{1}, 'dir'), mkdir(d{1}); end
end

P.edfLearn = fullfile(P.dataDir, ['LP' subj '.edf']);
P.edfMain  = fullfile(P.dataDir, ['MN' subj '.edf']);
P.ascLearn = fullfile(P.ascDir,  ['LP' subj '.asc']);
P.ascMain  = fullfile(P.ascDir,  ['MN' subj '.asc']);
P.matLearn = fullfile(P.workDir, ['LP' subj '_edf.mat']);
P.matMain  = fullfile(P.workDir, ['MN' subj '_edf.mat']);

% edf2asc: SR Research's own converter, extracted from their .deb without a
% root install. Searched in order of durability.
%
% This USED to point only at tempdir, which a reboot wipes - and did, on
% 2026-08-21, taking the converter and every cached .mat with it right before
% sbj_61 needed converting. The candidate list is ordered so a machine that has
% it installed properly wins, and tempdir stays last for backward compatibility.
cands = { ...
    fullfile(getenv('HOME'), '.local', 'opt', 'eyelink', 'root', 'usr', 'bin', 'edf2asc'), ...
    fullfile(getenv('HOME'), '.local', 'bin', 'edf2asc'), ...
    '/usr/bin/edf2asc', ...
    fullfile(tempdir, 'r0013_edfapi', 'root', 'usr', 'bin', 'edf2asc')};
P.edf2asc = cands{end};                      % reported in the error if none exist
for c = 1:numel(cands)
    if exist(cands{c}, 'file') == 2, P.edf2asc = cands{c}; break; end
end
% The 5.1.607.0 build is statically linked and needs no libedfapi, but older
% extractions did; keep the path for those.
P.edfapiLib = fullfile(tempdir, 'r0013_edfapi', 'root', 'usr', 'lib', 'x86_64-linux-gnu');
end
