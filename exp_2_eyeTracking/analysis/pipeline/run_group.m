function run_group(subjs, pilots)
%RUN_GROUP  Multi-participant preliminary report, end to end.
%
%   run_group({'51','61','62'}, {'88'})
%
%   subjs   sessions on the current main-phase design, pooled in every analysis
%   pilots  sessions shown only in the version and data-quality comparison
%
% Each subject needs its single-subject pipeline run first (run_subject), which
% produces the behaviour/trials/measures/drift files this reads. Writes
%   results/group_*.mat, figs/group/*.png, report/report_group_preliminary.html
% in about a minute. Everything it writes is git-ignored: the results files
% derive from participant data.

if nargin < 1, subjs = {'51','61','62'}; end
if nargin < 2, pilots = {'88'}; end
t0 = tic;
for s = 1:numel(subjs)
    group_eye(subjs{s});
end
fprintf('=== GROUP: behaviour and session comparison ===\n');
group_behaviour(subjs, pilots);
fprintf('=== GROUP: within-participant statistics ===\n');
group_stats(subjs);
fprintf('=== GROUP: power ===\n');
group_power(subjs);
fprintf('=== GROUP: figures ===\n');
group_figs(subjs);
fprintf('=== GROUP: report ===\n');
make_group_report(subjs, pilots);
fprintf('\nGroup report complete in %.0f s.\n', toc(t0));
end
