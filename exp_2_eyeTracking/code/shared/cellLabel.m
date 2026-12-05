function s = cellLabel(row)
%CELLLABEL  Short human-readable name for a design-matrix row.
%
%   Used only for the Host operator display, so a person watching the session can
%   see what kind of trial is running rather than just a number. Columns follow
%   DesignMatrixMainr0013: 3 EncodingType, 6 CueCount, 7/9 first/second cue
%   target (1 chunk, 2 non-chunk).

disp_ = {'6col', 'chunk', 'indep'};
d = disp_{max(1, min(3, row(3)))};
if row(6) == 1
    s = sprintf('%s 1cue', d);
else
    tgt = {'C', 'I'};
    s = sprintf('%s %s>%s', d, tgt{max(1,min(2,row(7)))}, tgt{max(1,min(2,row(9)))});
end
end
