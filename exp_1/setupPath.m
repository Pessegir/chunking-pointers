function projectRoot = setupPath()
%SETUPPATH  Put every r0012 code folder on the MATLAB path.
%
%   projectRoot = setupPath() adds the experiment's code folders to the
%   MATLAB path and returns the absolute path of the experiment root.
%
%   Both entry points (r0012LearningPhase.m and r0012MainPhase.m) call this
%   first, so the scripts resolve each other no matter which folder MATLAB
%   happens to be sitting in.
%
%   Note: _archive/ is deliberately NOT added to the path. It holds unused
%   and superseded copies that must never shadow the live scripts.

projectRoot = fileparts(mfilename('fullpath'));

addpath(projectRoot, ...
        fullfile(projectRoot, 'code', 'shared'), ...
        fullfile(projectRoot, 'code', 'learningPhase'), ...
        fullfile(projectRoot, 'code', 'mainPhase'), ...
        fullfile(projectRoot, 'stimuli'));
end
