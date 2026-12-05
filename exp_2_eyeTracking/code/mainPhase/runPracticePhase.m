if practiceSession == 1
    %% Practice Session
    %
    % Two parts, because they do different jobs.
    %
    %   PART 1 - guided. A fixed sequence in which every new thing is introduced
    %   by a text screen before the participant meets it: three new colours,
    %   then three learned colours, then six, and only then the second cue. The
    %   screens wait for SPACE rather than a timer, so the experimenter can talk
    %   the participant through each new thing as it arrives.
    %
    %   PART 2 - unguided. The same trial types shuffled together, exactly as
    %   they appear in the real task, so the experimenter can watch and confirm
    %   the participant has actually understood before real data starts.
    %
    % Both parts are fixed length. There is no accuracy-based early exit: the
    % point of part 2 is that somebody watches it, and a criterion that cut it
    % short would remove the thing it exists for. Accuracy is reported at the end
    % for both parts, so the experimenter has a number as well as an impression.
    %
    % Practice is NOT data - every trial is tagged PRACTICE and dropped.

    % --- Build the trial list ------------------------------------------
    %
    % Rows come from a real generated design matrix rather than being built by
    % hand, so ChunkID, NonChunkSet, the cue indices and the transition type stay
    % internally consistent. practiceIntro and practiceMixedTrials are set in
    % r0013MainPhase.m.
    pool = DesignMatrixMainr0013(Blocks, repsOneCue, repsTwoCue, SbjNo);
    poolUsed = false(size(pool,1), 1);

    nGuided = sum(arrayfun(@(s) size(s.cells,1), practiceIntro));
    nPracticeTotal = nGuided + practiceMixedTrials;

    DesignMatrix_main = zeros(nPracticeTotal, size(pool,2));
    introText = repmat({''}, nPracticeTotal, 1);   % '' = no screen before this trial

    k = 0;
    for st = 1:numel(practiceIntro)
        cells = practiceIntro(st).cells;
        if size(cells,2) < 3, cells(:,3) = 0; end   % no ChunkID constraint given
        for j = 1:size(cells,1)
            k = k + 1;
            % Third column optionally pins WHICH learned set appears, so a stage
            % can show both of them rather than leaving it to chance. It is only
            % meaningful for EncodingType 1 and 2; type 3 (new colours only) has
            % ChunkID 0 by construction, so pass 0 there.
            want = pool(:,3) == cells(j,1) & pool(:,6) == cells(j,2) & ~poolUsed;
            if cells(j,3) > 0
                want = want & pool(:,4) == cells(j,3);
            end
            cand = find(want);
            if isempty(cand)
                error('runPracticePhase:curriculum', ...
                    ['No design row left for practice stage %d trial %d ' ...
                     '(EncodingType %d, CueCount %d, ChunkID %d).'], st, j, ...
                     cells(j,1), cells(j,2), cells(j,3));
            end
            pick = cand(randi(numel(cand)));
            poolUsed(pick) = true;
            DesignMatrix_main(k,:) = pool(pick,:);
            if j == 1
                introText{k} = practiceIntro(st).text;   % screen before the stage
            end
        end
    end

    % Part 2: all types shuffled, like the real task.
    %
    % The cue-count split is FIXED by practiceMixedOneCue, not drawn freely and
    % not matched to the real 28.6%. Two reasons:
    %
    %   A free draw from what part 1 leaves comes out skewed - part 1 consumes
    %   one-cue rows out of proportion, and one draw gave 5 of 24. Part 2 is what
    %   the experimenter judges understanding against, so it should not depend on
    %   the luck of the draw.
    %
    %   It is deliberately ABOVE the real rate. Part 2 is where a participant
    %   forms an expectation about how often a second cue comes; if one-cue
    %   trials look rare they learn to wait for the second cue and stop attending
    %   the first, which is the one thing one-cue trials exist to prevent. The
    %   error is safe in this direction only - over-attending the first cue costs
    %   nothing, under-attending it breaks the design.
    nMixedOneCue = practiceMixedOneCue;
    nMixedTwoCue = practiceMixedTrials - nMixedOneCue;
    if nMixedOneCue < 0 || nMixedOneCue > practiceMixedTrials
        error('runPracticePhase:mixedSplit', ...
            'practiceMixedOneCue (%d) must be between 0 and practiceMixedTrials (%d).', ...
            nMixedOneCue, practiceMixedTrials);
    end

    spareOne = find(~poolUsed & pool(:,6) == 1);
    spareTwo = find(~poolUsed & pool(:,6) == 2);
    if numel(spareOne) < nMixedOneCue || numel(spareTwo) < nMixedTwoCue
        error('runPracticePhase:mixed', ...
            ['Not enough design rows left for the mixed practice block ' ...
             '(need %d one-cue and %d two-cue, have %d and %d).'], ...
            nMixedOneCue, nMixedTwoCue, numel(spareOne), numel(spareTwo));
    end
    spare = [spareOne(randperm(numel(spareOne), nMixedOneCue)); ...
             spareTwo(randperm(numel(spareTwo), nMixedTwoCue))];
    spare = spare(randperm(numel(spare)));          % then shuffle the order
    DesignMatrix_main(nGuided+1 : end, :) = pool(spare, :);
    introText{nGuided+1} = practiceMixedText;

    DesignMatrix_main(:,1) = 0;                     % block 0 marks practice
    DesignMatrix_main(:,2) = (1:nPracticeTotal)';

    % --- Eye tracking ---------------------------------------------------
    %
    % Practice is not recorded by default, and therefore not calibrated before.
    % Two reasons beyond the ~2 minutes it saves:
    %
    %   Recording before the first calibration would write gaze coordinates
    %   derived from whatever calibration was last loaded on the Host - possibly
    %   the previous participant's. That is data which looks valid and is not,
    %   which is worse than no data.
    %
    %   Calibration accuracy decays with time, so it belongs as close to the
    %   first real trial as possible. Block 1 calibrates in interBlockScreen,
    %   immediately before real data, rather than several minutes earlier.
    %
    % Set recordPractice = true in r0013MainPhase.m to track it anyway.
    if recordPractice
        eyeTrackCalibrate(eyeTrack)
        if isfield(eyeTrack, 'driftCorrect') && eyeTrack.driftCorrect
            eyeTrackDriftCorrect(eyeTrack, xCenter, yCenter)
        end
    end
    eyeTrackMessage(eyeTrack, 'PRACTICE_BLOCK_START %d', double(recordPractice));

    drawingIntro_main
    WaitSecs(1);

    % --- Run ------------------------------------------------------------
    sixSoFar = 0;
    for trial = 1:nPracticeTotal

        if ~isempty(introText{trial})
            showTextAndWait(window, introText{trial}, black, space, keyboardIndex, grey);
            eyeTrackMessage(eyeTrack, 'PRACTICE_STAGE %d', trial);
            WaitSecs(0.5);
        end

        % Ring the chunk on the first few six-colour guided trials only.
        highlightChunk = trial <= nGuided && DesignMatrix_main(trial,3) == 1 && ...
                         sixSoFar < practiceHighlightTrials;
        if highlightChunk, sixSoFar = sixSoFar + 1; end

        ringTag = '';
        if highlightChunk, ringTag = ' [ring]'; end
        eyeTrackStatus(eyeTrack, 'PRACTICE %d/%d  %s%s', trial, nPracticeTotal, ...
            cellLabel(DesignMatrix_main(trial,:)), ringTag);
        eyeTrackDrawHost(eyeTrack, xPosVector, yPosVector, xCenter, yCenter, dotSizePix);
        if recordPractice, eyeTrackStart(eyeTrack); end
        eyeTrackMessage(eyeTrack, 'PRACTICE 1');
        eyeTrackMessage(eyeTrack, 'TRIAL_START %d', trial);

        encoding_main
        response_and_feedbackScreen_main

        eyeTrackMessage(eyeTrack, 'TRIAL_CORRECT %d', ResponseCheck);
        eyeTrackMessage(eyeTrack, 'TRIAL_END %d', trial);
        if recordPractice, eyeTrackStop(eyeTrack); end

    %%  Save Data | Saving data to the matrix for the current trial
        DesignMatrix_main(trial, 13) = response;
        DesignMatrix_main(trial, 14) = ResponseCheck;
        DesignMatrix_main(trial, 15) = rt;
        DesignMatrix_main(trial, 17) = TargetPoolIdx;
        DesignMatrix_main(trial, 18) = respondedColorIndex;
        DesignMatrix_main(trial, 19) = firstCorner;
        DesignMatrix_main(trial, 20) = secondCorner;
        if strcmp(responseMode, 'continuousWheel')
            DesignMatrix_main(trial, 22) = targetHueDeg;
            DesignMatrix_main(trial, 23) = respondedHueDeg;
            DesignMatrix_main(trial, 24) = hueErrorDeg;
        end

    end

    clear highlightChunk        % must not leak into the main phase
    eyeTrackMessage(eyeTrack, 'PRACTICE_BLOCK_END');

    Screen('FillRect', window, grey); % Clear screen with grey background

    % Part 2 is the representative one, so report it separately - guided-part
    % accuracy is inflated by the easy trials it opens with.
    accuracy_guided   = mean(DesignMatrix_main(1:nGuided, 14));
    accuracy_practice = mean(DesignMatrix_main(nGuided+1:end, 14));

    % The number SHOWN to the participant is scored at the looser
    % feedbackToleranceDeg; everything above stays on the strict scoring
    % tolerance and is what the experimenter and the analysis see. Column 24 is
    % HueErrorDeg, NaN on a response-deadline timeout - which must count as a
    % miss, and does, because NaN <= tol is false.
    if strcmp(responseMode, 'continuousWheel')
        mixedErr = DesignMatrix_main(nGuided+1:end, 24);
        accuracy_shown = mean(abs(mixedErr) <= feedbackToleranceDeg);
    else
        accuracy_shown = accuracy_practice;
    end
    accuracy_percent  = round(accuracy_shown * 100);

    fprintf(['Practice: guided %d trials %.0f%%, mixed %d trials %.0f%%.\n' ...
             '  Judge by the mixed part - it is the one that matches the real task.\n'], ...
        nGuided, 100*accuracy_guided, practiceMixedTrials, 100*accuracy_practice);
    if strcmp(responseMode, 'continuousWheel') && feedbackToleranceDeg ~= continuousToleranceDeg
        fprintf('  (participant was shown %.0f%%, scored at the %.0f deg feedback tolerance)\n', ...
            100*accuracy_shown, feedbackToleranceDeg);
    end
    if accuracy_practice < practiceAccuracyCriterion
        fprintf(['  *** BELOW the %.0f%% advisory threshold. Consider re-explaining\n' ...
                 '      the task before starting real trials - especially the rule\n' ...
                 '      that a SECOND cue overrides the first.\n'], ...
                 100*practiceAccuracyCriterion);
    end

    % Create formatted instruction string
    PracticeOutro_text = sprintf(['The practice phase is completed.\n\n' ...
        'Your accuracy was: %d%%\n\n' ...
        'Resuming to the main phase...'], accuracy_percent);

    DrawFormattedText(window, PracticeOutro_text, 'center', 'center', black); % Show the text
    Screen('Flip', window); % Display on screen

    p.accuracy_practice = accuracy_practice;          % strict, for analysis
    p.accuracy_practice_guided = accuracy_guided;
    p.accuracy_practice_shown = accuracy_shown;       % what the participant saw

    WaitSecs(5);

    practiceSession = 0;
end
