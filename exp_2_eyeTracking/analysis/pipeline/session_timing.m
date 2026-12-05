function S = session_timing(subj)
% Measured session timing from the pilot EDFs, and what the CURRENT code would
% take. Everything is wall clock off the tracker's own message timestamps, so
% calibration, instruction screens and operator pauses are all included - this
% is not a model of the nominal durations.
%
% The pilot ran the OLD timings (retention and cue interval 0.8 s) and the OLD
% practice floor (it hit the 100-trial ceiling). The projection re-costs those
% two changes against measured per-trial time.

if nargin < 1, subj = '88'; end
P = paths_r0013(subj);
S = struct();

for phase = {'learn','main'}
    ph = phase{1};
    if strcmp(ph,'learn'), f = P.matLearn; else, f = P.matMain; end
    load(f, 'edf');
    txt = edf.msg.text; tm = edf.msg.time;

    iS = find(startsWith(txt,'TRIAL_START'));
    iE = find(startsWith(txt,'TRIAL_END'));
    n  = min(numel(iS), numel(iE));
    tS = tm(iS(1:n));  tE = tm(iE(1:n));

    dur = (tE - tS)/1000;
    gap = [0; (tS(2:end) - tE(1:end-1))/1000];

    isPrac = false(n,1);
    if strcmp(ph,'main')
        iP = find(startsWith(txt,'PRACTICE'));
        iB = find(startsWith(txt,'BLOCK '));
        for k = 1:n
            lastP = max([0; iP(iP < iS(k))]);
            lastB = max([0; iB(iB < iS(k))]);
            isPrac(k) = lastP > lastB;
        end
    end

    S.(ph) = struct('n',n,'dur',dur,'gap',gap,'isPrac',isPrac, ...
        'totalMin',(tm(end)-tm(1))/60000,'tS',tS,'tE',tE);
end

L = S.learn;  M = S.main;
line = @() fprintf('%s\n', repmat('-',1,70));

fprintf('\n=== MEASURED from the pilot (old timings) ===\n'); line();
fprintf('LEARNING PHASE\n');
fprintf('  trials                    %d (stopped at criterion; design allows 54)\n', L.n);
fprintf('  median trial              %.2f s   [IQR %.2f - %.2f]\n', ...
    median(L.dur), prctile(L.dur,25), prctile(L.dur,75));
fprintf('  median gap between trials %.2f s\n', median(L.gap(2:end)));
big = L.gap > 20;
fprintf('  gaps >20 s                %d, totalling %.1f min (break + recalibration)\n', ...
    sum(big), sum(L.gap(big))/60);
fprintf('  first trial to last trial %.1f min\n', (L.tE(end)-L.tS(1))/60000);
fprintf('  whole EDF incl. setup     %.1f min\n', L.totalMin);

p = M.isPrac; m = ~M.isPrac;
fprintf('\nMAIN PHASE\n');
fprintf('  practice trials           %d\n', sum(p));
fprintf('  main trials               %d  (3 blocks + 1)\n', sum(m));
fprintf('  median trial, practice    %.2f s\n', median(M.dur(p)));
fprintf('  median trial, main        %.2f s   [IQR %.2f - %.2f]\n', ...
    median(M.dur(m)), prctile(M.dur(m),25), prctile(M.dur(m),75));
fprintf('  median gap between trials %.2f s\n', median(M.gap(2:end)));
bigM = M.gap > 20;
fprintf('  gaps >20 s                %d, totalling %.1f min\n', sum(bigM), sum(M.gap(bigM))/60);
fprintf('  longest single pause      %.1f min (operator)\n', max(M.gap)/60);
fprintf('  whole EDF                 %.1f min\n', M.totalMin);
fprintf('  --> observed rate         %.1f min per 50-trial block\n', ...
    50*(median(M.dur(m))+median(M.gap(2:end)))/60);

oldFixed = 0.5+2.0+0.8+0.15+0.8+0.15+0.2+1.0;
newFixed = 0.5+2.0+1.4+0.15+1.4+0.15+0.2+1.0;
mainTrial = median(M.dur(m));
rt = mainTrial - oldFixed;
newTrial = newFixed + rt;
medGap = median(M.gap(2:end));
g = M.gap(bigM); calOverhead = median(g(g < 200));
perTrial = newTrial + medGap;
lTrial = median(L.dur) + median(L.gap(2:end));
tLum = 60*(newFixed - rt + 1.0 + medGap)/60;

fprintf('\n'); line();
fprintf('=== PROJECTED for the current code (1.4 s windows, 20-trial floor) ===\n'); line();
fprintf('  measured response time            %.2f s per trial\n', rt);
fprintf('  fixed display time  %.2f -> %.2f s  (+%.2f)\n', oldFixed, newFixed, newFixed-oldFixed);
fprintf('  trial + gap         %.2f -> %.2f s\n', mainTrial+medGap, perTrial);
fprintf('  calibration + drift               %.0f s each (measured)\n', calOverhead);

fprintf('\n  LEARNING PHASE  (durations unchanged by the fixes)\n');
for nt = [36 54]
    fprintf('    %2d trials  %5.0f min   %s\n', nt, ...
        nt*lTrial/60 + calOverhead/60 + 2.5, ...
        ternary(nt==36,'pilot, reached criterion','design maximum'));
end

fprintf('\n  MAIN PHASE\n');
fprintf('    %-12s %8s %10s %10s %10s\n','blocks','trials','blocks+prac','+control','total');
for B = [8 6 5 4]
    tMain = B*50*perTrial/60;
    tPrac = 20*perTrial/60;
    tCal  = (B+1)*calOverhead/60;
    tInst = 3;
    core  = tMain + tPrac + tCal + tInst;
    fprintf('    Blocks = %-4d %8d %10.0f %10.0f %10.0f\n', B, B*50, core, ...
        tLum + calOverhead/60, core + tLum + calOverhead/60);
end
fprintf('    practice at its 20-trial floor; +%.0f min if it runs to the 100 ceiling\n', ...
    80*perTrial/60);

fprintf('\n  WHOLE SESSION (learning 36 + main, control block included)\n');
for B = [8 6 5 4]
    fprintf('    Blocks = %d   %.0f min learning + %.0f min main = %.0f min\n', B, ...
        36*lTrial/60 + calOverhead/60 + 2.5, ...
        B*50*perTrial/60 + 20*perTrial/60 + (B+1)*calOverhead/60 + 3 + tLum + calOverhead/60, ...
        36*lTrial/60 + calOverhead/60 + 2.5 + B*50*perTrial/60 + 20*perTrial/60 + ...
        (B+1)*calOverhead/60 + 3 + tLum + calOverhead/60);
end
line();
end

function v = ternary(c,a,b), if c, v=a; else, v=b; end, end
