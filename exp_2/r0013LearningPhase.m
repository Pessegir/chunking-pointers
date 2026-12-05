% % 1. Define your path (Change this part )
% my_ptb_path = 'C:\path\to\your\Psychtoolbox';
% % 2. Add PTB to the MATLAB path
% addpath(genpath(my_ptb_path));
% 
% % 3. NOW you can c    all your checker function
% status = checkPsychtoolbox(my_ptb_path);
% disp(status);

% Comment out those lines on Windows
setenv('WAYLAND_DISPLAY');
Screen('Preference', 'ConserveVRAM', 2^19);

%%   
%%%% The Learning phase of the follow-up experiment (r0013) with TWO chunks %%%%
%
% Two chunks of three colours each, on non-overlapping hexagon vertices
% (chunk 1 on 1,2,4 and chunk 2 on 3,5,6). Six of the twelve pool colours are
% assigned to the chunks; the other six are never learned and are handed to the
% main phase as non-chunk material.

sca;                      % Close any open Psychtoolbox screen windows
close all;                % Close all figure windows
clear;                    % Clear all variables from workspace

cur_path = fileparts(mfilename('fullpath'));
% Experiment root - derived from this file's own location, so no editing needed

addpath(cur_path);          % make setupPath visible
projectRoot = setupPath();  % put code/shared, code/learningPhase, code/mainPhase, stimuli on the path

save_path = fullfile(projectRoot, 'data_r0013');
% Base save path - will store subject data (create 'data_r0013' folder if not already present)

getSubjectInfo            % Run script to get subject information (e.g., subject number)

createSubjectFolder       % Create a new folder for the subject to prevent data overwriting

ScreenSettings(2, 0, 0);  % Open a Psychtoolbox screen with specified display settings (Should be 2,0,0)

%% Experimental Setting Variables | Durations & Texts & Hexagon, Cue, Probe Settings - data allocation and design matrix

experimentalSettings         % Run script to load or define experimental settings

beginFromCue = 12;                   % Trials 1-12 show the encoding screen; later trials start from the cue
DesignMat = DesignMatrixr0013_lp();  % Generate the design matrix for the experiment

data_LP2 = zeros(size(DesignMat,1), 7);  % Preallocate data matrix, one row per designed trial

accuracy_check = 0;          % Flag to track if accuracy check condition is met
trial_keypoint = 0;          % Counter to mark a specific trial point (e.g., 42nd trial)
additional_trials = 0;       % Counter for any extra trials added after key trial point
is_quit = 0;                 % Flag to indicate if the experiment should be terminated early


%%   
drawingIntro % Drawing - Introduction Page - Texts  
%}
% Start the main loop
for trial = 1:size(DesignMat,1)
    if is_quit == 1
        break
    end
    encoding % encoding and cue screen
    discreteColorWheel % response screen ColorWheel
    feedback % Feedback screen

    % Save data data in the matrix
    data_LP2(trial,1) = trial;
    data_LP2(trial,2) = ChunkRand;
    data_LP2(trial,3) = CueIndex;
    data_LP2(trial,4) = cuedColorIndex;
    data_LP2(trial,5) = respondedColorIndex;
    data_LP2(trial,6) = ResponseCheck;
    data_LP2(trial,7) = rt;

    if trial == 24
        giveShortBreak
    end

    if trial == 36
        % save to file in each block (in case the experiment does not finalize)
        save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013LearningP_']), 'data_LP2');

        accuracies = calculateAccuracy(data_LP2, trial-11, trial);  % last 12 trials, 6 per chunk
        accuracy_check = all(accuracies(:,2) == 1);

    elseif trial == 42 || trial == trial_keypoint+additional_trials
        trial_keypoint = trial;
        accuracies = calculateAccuracy(data_LP2, trial-5, trial);   % last 6 trials, 3 per chunk
        accuracy_check = all(accuracies(:,2) == 1);
        not_fulfilled = accuracies(accuracies(:,2) ~= 1);

        [chunk, cue] = ndgrid(not_fulfilled, 1:3); % creates all pairs
        pairs = [chunk(:), cue(:)];     % convert to 6x2 matrix (2 chunks x 3 cues)
        additional_trials = size(not_fulfilled, 1)*3;
        % Shuffle the rows randomly
        pairs = repmat(pairs, 1, 1);
        shuffled_pairs = pairs(randperm(size(pairs, 1)), :);
        % Only fill slots that exist - the design matrix caps the remedial trials
        nSlots = min(additional_trials, size(DesignMat,1) - trial);
        DesignMat(trial+1:trial+nSlots, 2:3) = shuffled_pairs(1:nSlots, :);
    end

    if accuracy_check == 1
        break
    end

end
ListenChar(0);
ShowCursor;
  
   
%% Saving data as .mat and .csv

% Convert the matrix to a table with column names
dataTable = array2table(data_LP2, 'VariableNames', {'trial', 'ChunkRand', 'CueIndex', 'cuedColorIndex', ...
                                                    'respondedColorIndex', 'ResponseCheck', 'rt'});


% Export the table to a CSV file
writetable(dataTable, fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013LearningP.csv']));

% save to file in each block (in case the experiment does not finalize)
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013LearningP_']), 'data_LP2');


% Combine the structs into one and save the combined struct to a .mat file
SIandP.SubjectInfo = SubjectInfo;
SIandP.p = p;

save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013SIandP.mat']), 'SIandP');

% Save the current workspace | Just in Case
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_r0013LP' '_workspace.mat']));


%%                  Outro - Texts
WaitSecs(1);  


if is_quit ~= 1
    Screen('FillRect', window, grey);
    DrawFormattedText(window, P1Outro_text, 'center', 'center', black);
    Screen('Flip', window);
    
    WaitSecs(3);  
                                              
    % Wait for space key to proceed
    while true
        [keyIsDown, ~, keyCode] = KbCheck(-1); % keyCode is a logical array
        if keyIsDown && keyCode(space) % Check if space key is pressed
            break; % Exit loop if space is pressed
        end
        WaitSecs(0.01); % Small pause to reduce CPU usage
    end
    
    KbReleaseWait;
                
    sca;
end



