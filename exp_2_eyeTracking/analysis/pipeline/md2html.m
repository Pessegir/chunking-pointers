function out = md2html(mdFile, htmlFile, figDir)
%MD2HTML  Render a generated report to a self-contained HTML page.
%
%   Converts only the markdown make_report actually emits - headings, tables,
%   bold, inline code, images, blockquotes, bullets, rules - rather than trying
%   to be a general converter. Images are embedded as data URIs because the
%   Artifact viewer blocks every external request, so a page that links to a
%   file would render with broken images.
%
%   Generating the HTML FROM the markdown, rather than writing both, means the
%   two cannot drift apart.

lines = strsplit(fileread(mdFile), newline);
body = {};
inTable = false; inList = false;

for i = 1:numel(lines)
    L = strtrim(lines{i});

    if isempty(L)
        [body, inTable, inList] = closeBlocks(body, inTable, inList); continue
    end
    if startsWith(L, '---') && numel(L) >= 3
        [body, inTable, inList] = closeBlocks(body, inTable, inList);
        body{end+1} = '<hr>'; continue %#ok<AGROW>
    end

    % image
    tok = regexp(L, '^!\[([^\]]*)\]\(([^)]+)\)$', 'tokens', 'once');
    if ~isempty(tok)
        [body, inTable, inList] = closeBlocks(body, inTable, inList);
        [~, nm, ext] = fileparts(tok{2});
        f = fullfile(figDir, [nm ext]);
        if isfile(f)
            % Raw BYTES, not characters. fileread returns a char array, and
            % base64encode then re-encodes those chars as UTF-8 - which mangles
            % every byte above 127 and produces a PNG that starts "wolQTkcN"
            % instead of "iVBORw0K". Silent: the page loads, the images just
            % never appear.
            fh = fopen(f, 'r');
            raw = fread(fh, inf, '*uint8');
            fclose(fh);
            b64 = matlab.net.base64encode(raw);
            body{end+1} = sprintf(['<figure><img src="data:image/png;base64,%s" ' ...
                'alt="%s"><figcaption>%s</figcaption></figure>'], b64, tok{1}, tok{1}); %#ok<AGROW>
        end
        continue
    end

    % heading
    h = regexp(L, '^(#+)\s+(.*)$', 'tokens', 'once');
    if ~isempty(h)
        [body, inTable, inList] = closeBlocks(body, inTable, inList);
        n = numel(h{1});
        body{end+1} = sprintf('<h%d>%s</h%d>', n, inline(h{2}), n); continue %#ok<AGROW>
    end

    % table
    if startsWith(L, '|')
        cells = strsplit(regexprep(L, '^\||\|$', ''), '|');
        if all(~cellfun('isempty', regexp(strtrim(cells), '^:?-+:?$', 'once')))
            continue    % the |---|---| separator row
        end
        if ~inTable
            [body, ~, inList] = closeBlocks(body, false, inList);
            body{end+1} = '<div class="tw"><table>'; inTable = true; %#ok<AGROW>
            tag = 'th';
        else
            tag = 'td';
        end
        r = '<tr>';
        for c = 1:numel(cells)
            r = [r sprintf('<%s>%s</%s>', tag, inline(strtrim(cells{c})), tag)]; %#ok<AGROW>
        end
        body{end+1} = [r '</tr>']; continue %#ok<AGROW>
    end

    % blockquote
    if startsWith(L, '>')
        [body, inTable, inList] = closeBlocks(body, inTable, inList);
        body{end+1} = sprintf('<blockquote>%s</blockquote>', ...
            inline(strtrim(extractAfter(L, 1)))); continue %#ok<AGROW>
    end

    % bullet
    if startsWith(L, '- ')
        [body, inTable, ~] = closeBlocks(body, inTable, false);
        if ~inList, body{end+1} = '<ul>'; inList = true; end %#ok<AGROW>
        body{end+1} = sprintf('<li>%s</li>', inline(extractAfter(L, 2))); continue %#ok<AGROW>
    end

    [body, inTable, inList] = closeBlocks(body, inTable, inList);
    body{end+1} = sprintf('<p>%s</p>', inline(L)); %#ok<AGROW>
end
[body, ~, ~] = closeBlocks(body, inTable, inList);

fid = fopen(htmlFile, 'w'); cl = onCleanup(@() fclose(fid));
fprintf(fid, '%s\n', pageHead());
fprintf(fid, '<div class="wrap">\n%s\n</div>\n', strjoin(body, newline));
out = htmlFile;
end

% =======================================================================
function [b, t, l] = closeBlocks(b, t, l)
if t, b{end+1} = '</table></div>'; end
if l, b{end+1} = '</ul>'; end
t = false; l = false;
end

function s = inline(s)
s = strrep(s, '&', '&amp;'); s = strrep(s, '<', '&lt;'); s = strrep(s, '>', '&gt;');
s = regexprep(s, '\\\|', '|');
s = regexprep(s, '\*\*(.-?)\*\*', '<strong>$1</strong>');
s = regexprep(s, '\*\*([^*]+)\*\*', '<strong>$1</strong>');
s = regexprep(s, '`([^`]+)`', '<code>$1</code>');
end

function h = pageHead()
h = ['<title>r0013 Session Report</title>' newline ...
'<meta name="viewport" content="width=device-width, initial-scale=1">' newline ...
'<style>' newline ...
':root{--bg:#f7f8fb;--sf:#fff;--sf2:#eef1f6;--ln:#d9dfe8;--ink:#14181f;--ink2:#48525f;--ink3:#7b8593;--ac:#1367a5;--acs:#cfdef7;--bad:#a8434a;}' newline ...
'@media(prefers-color-scheme:dark){:root:not([data-theme="light"]){--bg:#101319;--sf:#171b23;--sf2:#1d222b;--ln:#2b323d;--ink:#e6eaf1;--ink2:#a5aeba;--ink3:#7c8593;--ac:#6fa1de;--acs:#16283c;--bad:#e08b90;}}' newline ...
':root[data-theme="dark"]{--bg:#101319;--sf:#171b23;--sf2:#1d222b;--ln:#2b323d;--ink:#e6eaf1;--ink2:#a5aeba;--ink3:#7c8593;--ac:#6fa1de;--acs:#16283c;--bad:#e08b90;}' newline ...
'*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);' newline ...
'font-family:Charter,"Bitstream Charter",Cambria,Georgia,serif;font-size:17px;line-height:1.62}' newline ...
'.wrap{max-width:1000px;margin:0 auto;padding:48px 24px 90px}' newline ...
'h1,h2,h3{line-height:1.22;margin:0 0 .2em;font-weight:600;text-wrap:balance}' newline ...
'h1{font-size:2.3rem;letter-spacing:-.02em}h2{font-size:1.45rem;margin-top:2.2em;' newline ...
'border-bottom:1px solid var(--ln);padding-bottom:.25em}h3{font-size:1.08rem;margin-top:1.6em}' newline ...
'p{margin:0 0 1em;max-width:68ch;color:var(--ink2)}' newline ...
'strong{color:var(--ink);font-weight:600}' newline ...
'code,table,th{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;font-variant-numeric:tabular-nums}' newline ...
'code{font-size:.85em;background:var(--sf2);padding:.1em .34em;border-radius:2px;color:var(--ink)}' newline ...
'.tw{overflow-x:auto;border:1px solid var(--ln);border-radius:3px;background:var(--sf);margin:0 0 1.4em}' newline ...
'table{border-collapse:collapse;width:100%;font-size:.83rem}' newline ...
'th,td{padding:8px 13px;text-align:left;border-bottom:1px solid var(--ln)}' newline ...
'th{font-size:.69rem;letter-spacing:.07em;text-transform:uppercase;color:var(--ink3);background:var(--sf2)}' newline ...
'tbody tr:last-child td{border-bottom:none}' newline ...
'ul{margin:0 0 1.2em;padding-left:1.15em;max-width:68ch;color:var(--ink2)}li{margin-bottom:.4em}' newline ...
'blockquote{margin:0 0 1.3em;padding:14px 18px;background:var(--sf2);' newline ...
'border-left:3px solid var(--ac);border-radius:0 3px 3px 0;color:var(--ink2);max-width:80ch}' newline ...
'figure{margin:0 0 1.8em}figure img{width:100%;height:auto;display:block;' newline ...
'border:1px solid var(--ln);border-radius:3px;background:#fff}' newline ...
'figcaption{font-size:.8rem;color:var(--ink3);padding-top:.5em}' newline ...
'hr{border:0;border-top:1px solid var(--ln);margin:2.5em 0}' newline ...
'</style>'];
end
