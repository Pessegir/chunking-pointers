if practiceSession == 1
    %% Practice Session
    % A shortened run over the same ten design cells. Exits early once accuracy
    % over the last TrialNum-19 trials reaches 80%.
    DesignMatrix_main = DesignMatrixMainr0013(Blocks, TrialNum, SbjNo);
    % Take the first two blocks' worth of trials
    subset = DesignMatrix_main(1:TrialNum*2, :);

    % Shuffle the rows randomly
    shuffled_subset = subset(randperm(size(subset, 1)), :);
    DesignMatrix_main(1:TrialNum*2, :) = shuffled_subset;

    drawingIntro_main
    WaitSecs(1);

    for trial = 1:TrialNum*2

        if trial > TrialNum && mean(DesignMatrix_main(trial-TrialNum+19:trial, 14)) >= 0.8
            break;
        end

        encoding_main
        response_and_feedbackScreen_main

    %%  Save Data | Saving data to the matrix for the current trial
        DesignMatrix_main(trial, 13) = response;
        DesignMatrix_main(trial, 14) = ResponseCheck;
        DesignMatrix_main(trial, 15) = rt;
        DesignMatrix_main(trial, 17) = TargetPoolIdx;
        DesignMatrix_main(trial, 18) = respondedColorIndex;

    end


    Screen('FillRect', window, grey); % Clear screen with grey background

    accuracy_practice = mean(DesignMatrix_main(1:trial, 14)); % Calculate practice accuracy
    accuracy_percent = round(accuracy_practice * 100); % Convert to percentage and round

    % Create formatted instruction string
    PracticeOutro_text = sprintf(['The practice phase is completed.\n\n' ...
        'Your accuracy was: %d%%\n\n' ...
        'Resuming to the main phase...'], accuracy_percent);

    DrawFormattedText(window, PracticeOutro_text, 'center', 'center', black); % Show the text
    Screen('Flip', window); % Display on screen

    p.accuracy_practice = accuracy_practice;

    WaitSecs(5);

    practiceSession = 0;
end
