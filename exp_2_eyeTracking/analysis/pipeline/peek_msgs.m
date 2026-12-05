function peek_msgs(subj, whichPhase, nTrials)
% Dump the message stream around the first few trials so the marker
% sequence can be read off rather than assumed.
if nargin < 1, subj = '88'; end
if nargin < 2, whichPhase = 'main'; end
if nargin < 3, nTrials = 2; end

P = paths_r0013(subj);
if strcmpi(whichPhase, 'main'), f = P.matMain; else, f = P.matLearn; end
load(f, 'edf');

isStart = startsWith(edf.msg.text, 'TRIAL_START');
si = find(isStart);
fprintf('%d TRIAL_START markers\n\n', numel(si));

% show the first nTrials after the last PRACTICE marker (i.e. real main trials)
pr = find(startsWith(edf.msg.text, 'PRACTICE'), 1, 'last');
if isempty(pr), pr = 0; end
si = si(si > pr);

for k = 1:min(nTrials, numel(si))
    a = si(k);
    if k < numel(si), b = si(k+1) - 1; else, b = numel(edf.msg.text); end
    t0 = edf.msg.time(a);
    fprintf('---- trial block starting at msg %d ----\n', a);
    for i = a-2:min(b, a+45)
        if i < 1, continue; end
        fprintf('  %+8.0f ms  %s\n', edf.msg.time(i) - t0, edf.msg.text{i});
    end
    fprintf('\n');
end
end
