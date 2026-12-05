function sbj_folder_path = resolveSubjectFolder(save_path, SbjNo_str)
%RESOLVESUBJECTFOLDER  Find the folder the learning phase created for this subject.
%
%   sbj_folder_path = resolveSubjectFolder(save_path, SbjNo_str)
%
%   createSubjectFolder.m (learning phase) makes <save_path>/sbj_<ID>, and if
%   that name is already taken it appends _1, _2, ... This function finds every
%   folder belonging to the subject and returns the most recently modified one,
%   i.e. the folder the learning phase has just written into.
%
%   Errors if no folder exists, so the main phase stops with a clear message
%   before the Psychtoolbox window opens rather than failing mid-experiment.

base = ['sbj_' SbjNo_str];

listing = dir(fullfile(save_path, [base '*']));
listing = listing([listing.isdir]);

% Keep only exact matches - sbj_<ID> or sbj_<ID>_<n> - so that subject 1 does
% not pick up subject 12's folder.
isMatch = false(1, numel(listing));
for k = 1:numel(listing)
    name = listing(k).name;
    isMatch(k) = strcmp(name, base) || ...
        ~isempty(regexp(name, ['^' regexptranslate('escape', base) '_\d+$'], 'once'));
end
listing = listing(isMatch);

if isempty(listing)
    error('resolveSubjectFolder:notFound', ...
        ['No learning-phase folder found for subject %s in\n    %s\n' ...
         'Run r0013LearningPhase.m for this subject first.'], SbjNo_str, save_path);
end

[~, newest] = max([listing.datenum]);
sbj_folder_path = fullfile(save_path, listing(newest).name);

fprintf('Main phase writing into the learning-phase folder: %s\n', sbj_folder_path);
if numel(listing) > 1
    fprintf('  (%d folders exist for subject %s; picked the most recently modified)\n', ...
        numel(listing), SbjNo_str);
end
end
