function projectRoot = setupPath()
%SETUPPATH  Put every r0013 (eye-tracking) code folder on the MATLAB path.
%
%   projectRoot = setupPath() adds this experiment's code folders to the
%   MATLAB path and returns the absolute path of the experiment root.
%
%   The entry points call this first, so the scripts resolve each other no
%   matter which folder MATLAB happens to be sitting in.
%
%   Sibling experiment trees are REMOVED from the path first. The r0013 tree
%   and its eye-tracking copy use identical filenames, so without this
%   whichever tree was added to the path last would silently win - including
%   setupPath itself. Running an entry point now always uses its own tree.
%
%   Only folders that exist are added, so this works before code/mainPhase/
%   has been written.

projectRoot = fileparts(mfilename('fullpath'));

%% Drop any sibling experiment tree from the path
parentDir = fileparts(projectRoot);
entries = strsplit(path, pathsep);

underParent = startsWith(entries, [parentDir filesep]);
underMine = strcmp(entries, projectRoot) | startsWith(entries, [projectRoot filesep]);
stale = entries(underParent & ~underMine);

if ~isempty(stale)
    rmpath(stale{:});
end

%% Add this experiment's folders
candidates = { projectRoot, ...
               fullfile(projectRoot, 'code', 'shared'), ...
               fullfile(projectRoot, 'code', 'learningPhase'), ...
               fullfile(projectRoot, 'code', 'mainPhase'), ...
               fullfile(projectRoot, 'stimuli') };

addpath(candidates{cellfun(@isfolder, candidates)});
end
