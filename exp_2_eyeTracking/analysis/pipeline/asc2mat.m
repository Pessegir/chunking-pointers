function edf = asc2mat(ascFile, matFile)
% ASC2MAT  Parse an EyeLink .asc (from edf2asc) into a MATLAB struct.
%
%   edf = asc2mat(ascFile)            parses and returns
%   edf = asc2mat(ascFile, matFile)   also saves to matFile
%
% Why not Edf2Mat: the shipped edfmex binaries are Windows/macOS only, and
% Edf2Mat's field names drift between versions (posX vs gavx), which the
% reference pipeline flags as a live hazard. edf2asc is SR Research's own
% converter, the ASC layout is stable and documented, and parsing it here
% means the field names are ours and cannot silently change.
%
% Expects the file to have been produced with:
%     edf2asc -y -t -res -miss NaN <file.edf>
%   -t    tab delimiters only
%   -res  append per-sample resolution (px/deg) to samples and events
%   -miss NaN   blinks/losses appear as NaN rather than '.'
%
% Returned struct
%   .hdr    sampleRate, eyesRecorded, displayCoords, gazeCoords, recDate,
%           trackerVersion, srcFile
%   .msg    struct arrays of fields: time (n x 1), text (n x 1 cellstr)
%   .fix    eye,tstart,tend,dur,x,y,pupil,xres,yres
%   .sacc   eye,tstart,tend,dur,xs,ys,xe,ye,ampDeg,pvel,xres,yres
%   .blink  eye,tstart,tend,dur
%   .rec    tstart,tend  (one row per START/END recording block)
%   .samp   t,xL,yL,pL,xR,yR,pR,xres,yres   (binocular) or the monocular
%           subset with the unused eye's columns NaN
%   .lost   n x 1 count of messages the tracker reported dropped, and the
%           time each ERROR MESSAGES LOST was logged
%
% Eye codes: 1 = LEFT, 2 = RIGHT.

t0 = tic;
if nargin < 2, matFile = ''; end
assert(exist(ascFile, 'file') == 2, 'asc2mat:missing', 'No such file: %s', ascFile);

NL = sprintf('\n');
txt = fileread(ascFile);
if txt(end) ~= NL, txt(end+1) = NL; end

% ---- line index, vectorised -------------------------------------------
nlIdx  = find(txt == NL);
starts = [1, nlIdx(1:end-1) + 1];
ends   = nlIdx;
fc     = txt(starts);                       % first character of every line

isSamp = fc >= '0' & fc <= '9';             % sample lines begin with a timestamp
isEvt  = ~isSamp;

fprintf('  %s: %d lines (%d samples, %d events)\n', ...
    ascFile, numel(starts), sum(isSamp), sum(isEvt));

% ---- samples -----------------------------------------------------------
sampTxt = catLines(txt, starts(isSamp), ends(isSamp));
% time xL yL pL xR yR pR xres yres <flags>   (binocular)
% time x  y  p           xres yres <flags>   (monocular)
nCol = countCols(txt, starts(isSamp), ends(isSamp));
if nCol >= 10
    binoc = true;
    fmt = '%f%f%f%f%f%f%f%f%f%*[^\n]';
else
    binoc = false;
    fmt = '%f%f%f%f%f%f%*[^\n]';
end
C = textscan(sampTxt, fmt, 'Delimiter', '\t', 'TreatAsEmpty', {'.'}, ...
    'EmptyValue', NaN, 'CollectOutput', true);
S = C{1};
clear sampTxt C

if binoc
    edf.samp = struct('t', S(:,1), 'xL', S(:,2), 'yL', S(:,3), 'pL', S(:,4), ...
        'xR', S(:,5), 'yR', S(:,6), 'pR', S(:,7), 'xres', S(:,8), 'yres', S(:,9));
else
    n = size(S,1);
    edf.samp = struct('t', S(:,1), 'xL', S(:,2), 'yL', S(:,3), 'pL', S(:,4), ...
        'xR', nan(n,1), 'yR', nan(n,1), 'pR', nan(n,1), ...
        'xres', S(:,5), 'yres', S(:,6));
end
clear S

% ---- event lines -------------------------------------------------------
evtTxt = catLines(txt, starts(isEvt), ends(isEvt));
clear txt
L = strsplit(evtTxt, NL);
L = L(~cellfun('isempty', L));
clear evtTxt

tag = cell(numel(L),1);
for i = 1:numel(L)
    s = L{i};
    k = find(s == sprintf('\t'), 1);
    if isempty(k), k = numel(s)+1; end
    tag{i} = s(1:k-1);
end

edf.hdr    = parseHeader(L);
edf.msg    = parseMsg(L(strcmp(tag, 'MSG')));
% Field lists follow the ASC layout produced with -res; the numeric column
% count is taken from the list itself so the two can never drift apart.
edf.fix    = parseEye(L(strcmp(tag, 'EFIX')), ...
                {'tstart','tend','dur','x','y','pupil','xres','yres'});
edf.sacc   = parseEye(L(strcmp(tag, 'ESACC')), ...
                {'tstart','tend','dur','xs','ys','xe','ye','ampDeg','pvel','xres','yres'});
edf.blink  = parseEye(L(strcmp(tag, 'EBLINK')), {'tstart','tend','dur'});
edf.rec    = parseRec(L, tag);
edf.lost   = parseLost(edf.msg);
edf.hdr.srcFile = ascFile;
edf.hdr.binocular = binoc;

fprintf('  parsed in %.1f s | %d msg, %d fix, %d sacc, %d blink, %d rec blocks, %d msgs lost\n', ...
    toc(t0), numel(edf.msg.time), numel(edf.fix.tstart), numel(edf.sacc.tstart), ...
    numel(edf.blink.tstart), size(edf.rec,1), sum(edf.lost.n));

if ~isempty(matFile)
    save(matFile, 'edf', '-v7.3');
    fprintf('  saved %s\n', matFile);
end
end

% =======================================================================
function out = catLines(txt, s, e)
% Concatenate the character ranges s(i):e(i) of txt into one string.
len = e - s + 1;
if isempty(len), out = ''; return; end
tot = sum(len);
idx = ones(1, tot);
idx(1) = s(1);
cs = cumsum(len);
idx(cs(1:end-1) + 1) = s(2:end) - e(1:end-1);
out = txt(cumsum(idx));
end

function n = countCols(txt, s, e)
% Tab count of the first sample line, +1.
if isempty(s), n = 0; return; end
n = sum(txt(s(1):e(1)) == sprintf('\t')) + 1;
end

function h = parseHeader(L)
h = struct('sampleRate', NaN, 'eyesRecorded', '', 'displayCoords', [], ...
    'gazeCoords', [], 'recDate', '', 'trackerVersion', '', 'filterLevel', NaN);
for i = 1:min(numel(L), 4000)
    s = L{i};
    if startsWith(s, '** DATE:')
        h.recDate = strtrim(s(9:end));
    elseif startsWith(s, '** EYELINK')
        h.trackerVersion = strtrim(s(4:end));
    elseif contains(s, 'DISPLAY_COORDS')
        v = sscanf(s(strfind(s,'DISPLAY_COORDS')+14:end), '%f')';
        if numel(v) == 4, h.displayCoords = v; end
    elseif contains(s, 'GAZE_COORDS') && isempty(h.gazeCoords)
        v = sscanf(s(strfind(s,'GAZE_COORDS')+11:end), '%f')';
        if numel(v) == 4, h.gazeCoords = v; end
    elseif startsWith(s, 'SAMPLES')
        p = strsplit(s, sprintf('\t'));
        r = find(strcmp(p, 'RATE'));
        if ~isempty(r), h.sampleRate = str2double(p{r+1}); end
        f = find(strcmp(p, 'FILTER'));
        if ~isempty(f), h.filterLevel = str2double(p{f+1}); end
        eyes = {};
        if any(strcmp(p,'LEFT')),  eyes{end+1} = 'LEFT';  end %#ok<AGROW>
        if any(strcmp(p,'RIGHT')), eyes{end+1} = 'RIGHT'; end %#ok<AGROW>
        h.eyesRecorded = strjoin(eyes, '+');
    end
end
end

function m = parseMsg(L)
n = numel(L);
m.time = nan(n,1);
m.text = cell(n,1);
TAB = sprintf('\t');
for i = 1:n
    s = L{i};
    k = find(s == TAB);
    if numel(k) < 2, m.text{i} = ''; continue; end
    m.time(i) = str2double(s(k(1)+1 : k(2)-1));
    m.text{i} = s(k(2)+1 : end);
end
keep = ~isnan(m.time);
m.time = m.time(keep);
m.text = m.text(keep);
end

function E = parseEye(L, names)
% Lines look like: TAG <tab> L|R <tab> num <tab> num ...
nf = numel(names);
n = numel(L);
E.eye = zeros(n,1);
num = nan(n, nf);
TAB = sprintf('\t');
for i = 1:n
    s = L{i};
    k = find(s == TAB);
    if numel(k) < 2, continue; end
    switch s(k(1)+1)
        case 'L', E.eye(i) = 1;
        case 'R', E.eye(i) = 2;
    end
    v = sscanf(strrep(s(k(2)+1:end), TAB, ' '), '%f')';
    m = min(numel(v), nf);
    num(i, 1:m) = v(1:m);
end
for j = 1:nf
    E.(names{j}) = num(:,j);
end
end

function R = parseRec(L, tag)
si = find(strcmp(tag, 'START'));
ei = find(strcmp(tag, 'END'));
ts = cellfun(@(s) sscanf(s(7:end), '%f', 1), L(si));
te = cellfun(@(s) sscanf(s(5:end), '%f', 1), L(ei));
n = min(numel(ts), numel(te));
R = [ts(1:n)', te(1:n)'];
end

function lost = parseLost(msg)
hit = startsWith(msg.text, 'ERROR MESSAGES LOST');
lost.time = msg.time(hit);
lost.n = zeros(sum(hit), 1);
tx = msg.text(hit);
for i = 1:numel(tx)
    v = sscanf(tx{i}(20:end), '%f', 1);
    if ~isempty(v), lost.n(i) = v; end
end
end
