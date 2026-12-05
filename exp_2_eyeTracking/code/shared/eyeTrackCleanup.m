function eyeTrackCleanup(eyeTrack, destDir)
%EYETRACKCLEANUP  Close the EDF, pull it off the host PC, and shut down.
%
%   eyeTrackCleanup(eyeTrack, destDir)
%
%   destDir is where the EDF is written locally - pass the participant's
%   folder so the gaze data sits next to their behavioural files.
%
%   Every step is wrapped so that a failure here can never lose the
%   behavioural data that has already been saved.

if ~eyeTrack.enabled || ~eyeTrack.initialized
    return
end

fprintf('Cleaning up eye tracking...\n');

try
    Eyelink('Command', 'set_idle_mode');
    Eyelink('message', '%s', sprintf('EXPERIMENT_END %s', datestr(now)));
    WaitSecs(0.5);
    Eyelink('CloseFile');
catch ME
    fprintf('Warning: problem closing the EDF file: %s\n', ME.message);
end

try
    if ~isfolder(destDir)
        mkdir(destDir);
    end

    edfPath = fullfile(destDir, eyeTrack.edfFile);
    if isfile(edfPath)
        % Never silently overwrite gaze data - move the old file aside
        [~, stem, ext] = fileparts(eyeTrack.edfFile);
        backup = fullfile(destDir, sprintf('%s_%s%s', stem, datestr(now,'yyyymmdd_HHMMSS'), ext));
        movefile(edfPath, backup);
        fprintf('Existing EDF moved aside to: %s\n', backup);
    end

    fprintf('Downloading EDF file: %s\n', eyeTrack.edfFile);
    status = Eyelink('ReceiveFile', eyeTrack.edfFile, destDir, 1);

    if status > 0
        fprintf('EDF file successfully downloaded (status: %d)\n', status);
    else
        fprintf('Warning: ReceiveFile returned status %d\n', status);
    end

    if isfile(edfPath)
        fprintf('EDF file saved to: %s\n', edfPath);
    else
        fprintf('Warning: EDF file not found at %s after download.\n', edfPath);
        fprintf('It should still be on the Host PC - transfer it manually.\n');
    end
catch ME
    fprintf('Warning: problem downloading the EDF file: %s\n', ME.message);
    fprintf('The file should still be on the Host PC - transfer it manually.\n');
end

try
    Eyelink('Shutdown');
catch
    % Silent - nothing useful left to do
end

fprintf('Eye tracking cleanup complete.\n');
end
