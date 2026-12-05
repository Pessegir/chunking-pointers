% One-off exploration: dump every behavioural .mat in the pilot folder so we
% know exactly what shape the data is in before writing anything against it.
function explore_behav(dataDir)

if nargin < 1
    dataDir = fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), '..', 'sbj_88');
end
dataDir = char(dataDir);
fprintf('DATA DIR: %s\n\n', dataDir);

f = dir(fullfile(dataDir, '*.mat'));
for i = 1:numel(f)
    if strcmp(f(i).name, 'sbj_88_workspace.mat'), continue; end   % huge, handled separately
    fprintf('================ %s (%d bytes)\n', f(i).name, f(i).bytes);
    S = load(fullfile(dataDir, f(i).name));
    describe(S, '  ');
    fprintf('\n');
end

fprintf('================ CSV files\n');
c = dir(fullfile(dataDir, '*.csv'));
for i = 1:numel(c)
    fid = fopen(fullfile(dataDir, c(i).name));
    hdr = fgetl(fid);
    n = 0; while ischar(fgetl(fid)), n = n + 1; end
    fclose(fid);
    fprintf('%s : %d data rows\n  header: %s\n', c(i).name, n, hdr);
end
end

function describe(S, ind)
fn = fieldnames(S);
for k = 1:numel(fn)
    v = S.(fn{k});
    if isstruct(v) && numel(v) == 1
        fprintf('%s%s : struct\n', ind, fn{k});
        describe(v, [ind '  ']);
    elseif iscell(v)
        fprintf('%s%s : cell %s\n', ind, fn{k}, mat2str(size(v)));
        if ~isempty(v)
            fprintf('%s  {1} -> %s %s\n', ind, class(v{1}), mat2str(size(v{1})));
        end
    elseif ischar(v)
        fprintf('%s%s : char "%s"\n', ind, fn{k}, v);
    elseif isnumeric(v) || islogical(v)
        sz = mat2str(size(v));
        if numel(v) <= 12
            fprintf('%s%s : %s %s = %s\n', ind, fn{k}, class(v), sz, mat2str(v, 4));
        else
            fprintf('%s%s : %s %s  [min %g  max %g  nNaN %d]\n', ind, fn{k}, class(v), sz, ...
                min(v(:)), max(v(:)), sum(isnan(double(v(:)))));
        end
    else
        fprintf('%s%s : %s %s\n', ind, fn{k}, class(v), mat2str(size(v)));
    end
end
end
