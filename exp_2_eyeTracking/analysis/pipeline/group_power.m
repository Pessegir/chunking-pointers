function PW = group_power(subjs)
%GROUP_POWER  Sample size for a group-level study, planned from these sessions.
%
%   PW = group_power({'51','61','62'})      % needs group_stats first
%
% The eventual group test is taken to be a one-sample t-test on per-participant
% effects (two-sided, alpha .05), the standard analysis for a within-subject
% contrast. Its power depends on the mean effect and on the SD of per-person
% effects, which combines real between-person differences with each person's
% trial sampling error at the planned trial count (the current design here).
%
% Both come from three participants, so:
%   - the SD is floored at the average within-person standard error: people
%     can differ more than their sampling error but cannot vary less;
%   - N is given for the observed mean AND for half of it, because a mean from
%     three people is as likely to be an overestimate as not (and published
%     pilots overestimate); planning on the observed mean alone is optimistic;
%   - the SD itself has 2 degrees of freedom; its 80% interval spans roughly
%     0.66x to 3.1x the estimate, i.e. N could be ~0.4x to ~9x the value shown.
%     The table is a planning range, not a promise.
% A test whose observed mean runs AGAINST its prediction gets no N: planning
% on a wrong-direction estimate is meaningless. Its minimum detectable effect
% (MDE) at fixed N is still reported.

if nargin < 1, subjs = {'51','61','62'}; end
P = paths_r0013(subjs{1});
S = getfield(load(fullfile(P.resDir, 'group_stats.mat')), 'S');
T = S.tests; nT = numel(T);
Ns = 3:100;

PW.tests = T; PW.Ns = Ns;
f = {'mean','sdBetween','sdUsed','seWithin','mdeWithin','N80obs','N80half','mde20','mde30','mde40','powObs','powHalf','againstPrediction'};
for k = 1:numel(f), PW.(f{k}) = nan(nT,1); end
PW.powObs = nan(nT, numel(Ns)); PW.powHalf = PW.powObs;
for t = 1:nT
    e = S.effect(t,:); se = (S.hi(t,:) - S.lo(t,:)) / (2*1.96);
    mu = mean(e); sdB = std(e); seW = sqrt(mean(se.^2));
    sd = max(sdB, seW);
    PW.mean(t) = mu; PW.sdBetween(t) = sdB; PW.seWithin(t) = seW; PW.sdUsed(t) = sd;
    PW.mdeWithin(t) = 2.8 * seW;                      % 80% power, two-sided .05, one person
    for j = 1:3
        n = [20 30 40]; n = n(j);
        PW.(sprintf('mde%d', n))(t) = abs(sampsizepwr('t', [0 sd], [], 0.80, n) - 0);
    end
    against = T(t).predictedSign ~= 0 && sign(mu) ~= T(t).predictedSign;
    PW.againstPrediction(t) = against;
    if ~against && abs(mu) > 0
        PW.N80obs(t)  = sampsizepwr('t', [0 sd], mu, 0.80);
        PW.N80half(t) = sampsizepwr('t', [0 sd], mu/2, 0.80);
        PW.powObs(t,:)  = arrayfun(@(n) sampsizepwr('t', [0 sd], mu, [], n), Ns);
        PW.powHalf(t,:) = arrayfun(@(n) sampsizepwr('t', [0 sd], mu/2, [], n), Ns);
    end
end
save(fullfile(P.resDir, 'group_power.mat'), 'PW');
fprintf('  %-4s %9s %9s %9s %9s %8s %8s %8s\n', 'test', 'mean', 'SD used', 'MDE 1 p', 'MDE N30', 'N80 obs', 'N80 half', 'against');
for t = 1:nT
    fprintf('  %-4s %+9.2f %9.2f %9.2f %9.2f %8.0f %8.0f %8d\n', T(t).id, PW.mean(t), PW.sdUsed(t), ...
        PW.mdeWithin(t), PW.mde30(t), PW.N80obs(t), PW.N80half(t), PW.againstPrediction(t));
end
fprintf('  saved group_power.mat\n');
end
