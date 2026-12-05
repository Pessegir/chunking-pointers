function s = fig_style()
% Shared look for every figure in the pipeline, so a report made of a dozen
% of them reads as one document.

s.font     = 'Helvetica';
s.fontSize = 11;
s.axFontSize = 10;

% Okabe-Ito: colourblind-safe, and the same eight colours everywhere.
s.col.blue   = [0.00 0.45 0.70];
s.col.orange = [0.90 0.62 0.00];
s.col.green  = [0.00 0.62 0.45];
s.col.red    = [0.84 0.37 0.00];
s.col.purple = [0.80 0.47 0.65];
s.col.sky    = [0.34 0.71 0.91];
s.col.yellow = [0.95 0.90 0.25];
s.col.grey   = [0.45 0.45 0.45];
s.order = [s.col.blue; s.col.orange; s.col.green; s.col.red; ...
           s.col.purple; s.col.sky; s.col.grey; s.col.yellow];

% Fixed colours for the roles that recur across figures.
s.chunk    = s.col.blue;
s.nonchunk = s.col.orange;
s.oneCue   = s.col.green;
s.twoCue   = s.col.purple;
end
