% Comment out those lines on Windows
setenv('WAYLAND_DISPLAY');
Screen('Preference', 'ConserveVRAM', 2^19);

%%%% The Main phase of the follow-up experiment (r0013) %%%%
%
% Each trial shows one of three encoding displays:
%   1  a learned chunk + three random non-chunk colours   (6 colours)
%   2  a learned chunk alone                              (3 colours)
%   3  three random non-chunk colours alone               (3 colours)
%
% crossed with one-cue and two-cue trials; on six-colour two-cue trials the
% second cue may stay within the cued triplet or cross to the other one.
% Colours, chunks and the participant's rotated vertices all come from the
% learning phase. See README.md.

cur_path = fileparts(mfilename('fullpath'));
addpath(cur_path);          % make setupPath visible
projectRoot = setupPath();  % put code/shared, code/learningPhase, code/mainPhase, stimuli on the path

save_path = fullfile(projectRoot, 'data_r0013');

getSubjectInfo

% Write into the folder the learning phase already created for this subject.
sbj_folder_path = resolveSubjectFolder(save_path, SbjNo_str);

ScreenSettings(2, 0, 0); % This should be 2, 0, 0

%%

responseMode = 'twoAFC';  % 'twoAFC' (default) or 'colorWheel'
experimentalSettings_main

%% Practice Session
practiceSession = 1;
runPracticePhase

experimentalSettings_main % This should stay here

%%          6| Preallocate fields in the data structure

data_timing = zeros(Blocks * TrialNum, 14); % Preallocate timing data matrix
data_Colors = cell(Blocks, TrialNum);

%%

drawingIntro_main
WaitSecs(0.5)

for iBlock = 1:Blocks

    interBlockScreen

    WaitSecs(1);
    for trial = (iBlock*TrialNum)-(TrialNum-1):iBlock*TrialNum

        encoding_main
        response_and_feedbackScreen_main

        %%  Save Data | Saving data to the matrix for the current trial
        DesignMatrix_main(trial, 13) = response;
        DesignMatrix_main(trial, 14) = ResponseCheck;
        DesignMatrix_main(trial, 15) = rt;
        DesignMatrix_main(trial, 17) = TargetPoolIdx;
        DesignMatrix_main(trial, 18) = respondedColorIndex;

        data_Colors{iBlock, trial}.EncodingType = EncodingType;
        data_Colors{iBlock, trial}.ChunkID = ChunkID;
        data_Colors{iBlock, trial}.NonChunkSet = NonChunkSet;
        data_Colors{iBlock, trial}.EncodingColorIndexes = EncodingColorIndexes;
        data_Colors{iBlock, trial}.EncodingColors = EncodingColorMatrix;
        data_Colors{iBlock, trial}.NonChunkColors_trial = NonChunkColors_trial;

        data_Colors{iBlock, trial}.FirstCue = FirstCue;
        data_Colors{iBlock, trial}.SecondCue = SecondCue;
        data_Colors{iBlock, trial}.FirstCueColor = FirstCueColor;
        data_Colors{iBlock, trial}.SecondCueColor = SecondCueColor;
        data_Colors{iBlock, trial}.TargetColor = TargetColor;
        data_Colors{iBlock, trial}.FoilColor = FoilColor;

        data_timing(trial, 1) = trial_onset;
        data_timing(trial, 2) = NaN;
        data_timing(trial, 3) = encoding_onset;
        data_timing(trial, 4) = ISI_onset_I;
        data_timing(trial, 5) = firstcue_onset;
        data_timing(trial, 6) = ISI_onset_II;
        data_timing(trial, 7) = secondcue_onset;   % NaN on one-cue trials
        data_timing(trial, 8) = ISI_onset_III;
        data_timing(trial, 9) = startResp;
        data_timing(trial, 10) = endResp;
        data_timing(trial, 11) = feedback_Onset;
        data_timing(trial, 12) = ITI_onset;
        data_timing(trial, 13) = trial;
    end
    %%  Save Data | Saving each block as .mat (in case the experiment does not finalize)
    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str 'b_' num2str(iBlock)]),'DesignMatrix_main')
    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str 'Tb_' num2str(iBlock)]),'data_timing')
    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str 'Cb_' num2str(iBlock)]),'data_Colors')
    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_workspace.mat']));

end

%%  Save Data | Transform whole matrix to .csv

save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_total' ]),'DesignMatrix_main')
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_timing_total']),'data_timing')


% Column names

columnNames = {'Block', 'Trial', 'EncodingType', 'ChunkID', 'NonChunkSet', 'CueCount', ...
    'FirstCueTarget', 'FirstCueIndex', 'SecondCueTarget', 'SecondCueIndex', ...
    'TransitionType', 'TargetProbe', 'Response', 'ResponseCheck', 'RT', 'ID', ...
    'TargetColorIndex', 'RespondedColorIndex'};

% Convert matrix to table
dataTable = array2table(DesignMatrix_main, 'VariableNames', columnNames);

% Export the table to a CSV file
writetable(dataTable, fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_total.csv']));

% Save the current workspace | Just in Case
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_workspace.mat']));

% Save the all color info used in each trial
save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str 'ColorMeta']),'data_Colors')

%%                  Outro - Texts
WaitSecs(2);

Screen('FillRect', window, grey);
DrawFormattedText(window, P2Outro_text, 'center', 'center', black);
Screen('Flip', window);

WaitSecs(2);

% Wait for space key to proceed
while true
    [keyIsDown, ~, keyCode] = KbCheck(-1); % keyCode is a logical array
    if keyIsDown && keyCode(space) % Check if space key is pressed
        break; % Exit loop if space is pressed
    end
    WaitSecs(0.01); % Small pause to reduce CPU usage
end

KbReleaseWait;
%% Clean Screen
sca
