function stage1_convert(subj)
% STAGE 1  EDF -> ASC -> .mat
%
% Converts both phases' EDF files and parses them into edf structs.
% Re-uses an existing .asc / .mat if it is newer than its source, so
% re-running the pipeline is cheap.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);

fprintf('=== STAGE 1: convert EDF for subject %s ===\n', P.subj);

pairs = { P.edfLearn, P.ascLearn, P.matLearn, 'learning'
          P.edfMain,  P.ascMain,  P.matMain,  'main' };

for i = 1:size(pairs,1)
    [edfF, ascF, matF, label] = pairs{i,:};
    fprintf('\n-- %s phase\n', label);
    if ~exist(edfF, 'file')
        warning('stage1:noEDF', 'missing %s - skipped', edfF); continue
    end
    if ~isNewer(ascF, edfF)
        runEdf2asc(P, edfF, ascF);
    else
        fprintf('  asc up to date\n');
    end
    if ~isNewer(matF, ascF)
        asc2mat(ascF, matF);
    else
        fprintf('  mat up to date\n');
    end
end
fprintf('\nSTAGE 1 done.\n');
end

function tf = isNewer(a, b)
da = dir(a); db = dir(b);
tf = ~isempty(da) && ~isempty(db) && da.datenum >= db.datenum;
end

function runEdf2asc(P, edfF, ascF)
% edf2asc flags, and why each one:
%   -y         overwrite silently
%   -t         tab delimiters only, so the parser can split on \t alone
%   -res       per-sample resolution (px/deg); lets us convert px to degrees
%              from the tracker's own geometry instead of assuming one
%   -miss NaN  blinks and track losses arrive as NaN, not '.'
%   -q         quiet
outDir = fileparts(ascF);
assert(exist(P.edf2asc, 'file') == 2, 'stage1:noConverter', ...
    ['edf2asc not found at %s\n' ...
     'Get it without root with:\n' ...
     '  curl -O https://apt.sr-research.com/dists/release_2026/main/binary-amd64/' ...
     'api64/linuxDisplaySoftwareRelease/deb/edf2asc_5.1.607.0_amd64.deb\n' ...
     '  dpkg-deb -x edf2asc_5.1.607.0_amd64.deb %s'], P.edf2asc, fileparts(fileparts(P.edf2asc)));

cmd = sprintf('LD_LIBRARY_PATH="%s" "%s" -y -t -res -miss NaN -q -p "%s" "%s"', ...
    P.edfapiLib, P.edf2asc, outDir, edfF);
fprintf('  edf2asc ...\n');
[st, out] = system(cmd);
if st ~= 0
    error('stage1:edf2asc', 'edf2asc failed (%d):\n%s', st, out);
end
% edf2asc names the output after the input; rename if that differs.
[~, base] = fileparts(edfF);
produced = fullfile(outDir, [base '.asc']);
if ~strcmp(produced, ascF) && exist(produced, 'file')
    movefile(produced, ascF);
end
fprintf('  wrote %s (%.0f MB)\n', ascF, dir(ascF).bytes/1e6);
end
