function status_message = checkPsychtoolbox(psychtoolbox_path)
% checkPsychtoolbox Verifies Psychtoolbox installation and attempts a common fix.
%
%   STATUS = checkPsychtoolbox() attempts to auto-detect the Psychtoolbox
%   path, checks if 'sca' (Screen('CloseAll')) runs, and if not, attempts
%   to fix a common Windows file location issue.
%
%   STATUS = checkPsychtoolbox(PSYCHTOOLBOX_PATH) uses the provided path
%   to perform the check and fix.
%
%   Returns 'psychtoolbox is working properly' if sca succeeds.
%   Errors out if the check and fix both fail.

% --- 1. Detect or Assign Psychtoolbox Path ---

% Check if path was provided. If not, try to detect it.
if nargin < 1 || isempty(psychtoolbox_path)
    fprintf('Psychtoolbox path not provided, attempting auto-detection...\n');
    try
        % Try to find a core Psychtoolbox function
        ptb_function = which('sca');
        if ~isempty(ptb_function)
            % Parse backwards to get the base Psychtoolbox directory
            parts = strsplit(ptb_function, filesep);
            % Find 'Psychtoolbox' in the path
            ptb_idx = find(strcmp(parts, 'Psychtoolbox'));
            if ~isempty(ptb_idx)
                % Rebuild the base path
                psychtoolbox_path = fullfile(parts{1:ptb_idx(1)});
                fprintf('Auto-detected path: %s\n', psychtoolbox_path);
            else
                warning('Found ''sca'' but could not parse ''Psychtoolbox'' directory from it.');
                psychtoolbox_path = ''; % Set to empty to trigger error later if fix is needed
            end
        else
            warning('Could not find ''sca'' via which(). Is Psychtoolbox in the MATLAB path?');
            psychtoolbox_path = ''; % Set to empty
        end
    catch ME
        warning('Auto-detection failed: %s', ME.message);
        psychtoolbox_path = ''; % Set to empty
    end
else
    fprintf('Using provided path: %s\n', psychtoolbox_path);
end

% --- 2. Test and Fix ---

try
    % Check if Psychtoolbox works as-is
    sca;
    fprintf('Initial ''sca'' test successful.\n');
    
catch ME
    % Initial 'sca' failed, log it and attempt the fix.
    fprintf('Initial ''sca'' call failed. Attempting fix...\n');
    
    % Check if we have a valid path to work with
    if isempty(psychtoolbox_path) || ~exist(psychtoolbox_path, 'dir')
        % If we couldn't detect the path, we can't apply the fix.
        error('Psychtoolbox path is unknown or invalid. Cannot attempt fix. Original error: %s', ME.message);
    end
    

    % If both exist, do nothing; otherwise, try to fix placement
    base_dir = fullfile(psychtoolbox_path);
    inside_path = fullfile(base_dir, 'PsychBasic', 'MatlabWindowsFilesR2007a');
    outside_path = fullfile(base_dir, 'MatlabWindowsFilesR2007a');
    % If both exist, do nothing; otherwise, try to fix placement
    if exist(outside_path, 'dir') && ~exist(inside_path, 'dir')
        % Try moving inside
        movefile(outside_path, fullfile(base_dir, 'PsychBasic', 'MatlabWindowsFilesR2007a'));
        fprintf('Moved MatlabWindowsFilesR2007a inside PsychBasic.\n');
    elseif exist(inside_path, 'dir') && ~exist(outside_path, 'dir')
        % Try moving outside - specify the exact destination path
        movefile(inside_path, outside_path);
        fprintf('Moved MatlabWindowsFilesR2007a outside PsychBasic.\n');
    end
    % --- End of fix logic ---
    
    % After attempting the fix, try 'sca' again
    try
        sca;
        fprintf('''sca'' test successful after fix.\n');
    catch ME_after_fix
        % If it *still* fails, throw an error.
        error('Psychtoolbox is still not working after attempting fix. Error: %s', ME_after_fix.message);
    end
end

% --- 3. Return Success Message ---
status_message = 'psychtoolbox is working properly';

end