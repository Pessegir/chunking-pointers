if luminanceControl.enabled
    %% Luminance-only control block
    %
    % Passive viewing of the *same* displays as the main task, with no memory
    % demand and no response. Gives a per-condition estimate of the pupillary
    % light reflex, which can then be subtracted from the main-phase pupil
    % trajectories. See docs/ANALYSIS_PLAN.md, Flag 4.
    %
    % Runs AFTER the main blocks on purpose: presenting these displays first
    % would expose participants to the chunk / non-chunk structure without a
    % memory task and could change how they approach the real trials.
    %
    % The visual sequence is identical to a real trial (encoding_main is reused
    % verbatim), so every transition that matters for the pupil is reproduced.
    % Only the response screen is replaced by a fixation hold.

    DesignMatrix_beforeControl = DesignMatrix_main;   % restored at the end

    % Trials are drawn to contrast the ONE real luminance difference in the
    % display, rather than being spread across all ten design cells.
    %
    % Why the change. The first version sampled all ten cells and produced an
    % unusable estimate for sbj_51 (split-half r = 0.30 / 0.01 / -0.01). The
    % reason is in the logged covariate: display luminance by type came out
    % 0.3405 / 0.3396 / 0.3396, a range of 0.24%. The isoluminant palette had
    % already removed the thing the block was trying to measure, so it was
    % estimating noise, and Spearman-Brown put the trials needed for r = 0.7 at
    % ~91 and ~1584. That is unmeasurable, not under-sampled.
    %
    % What DOES differ is six coloured discs against three coloured plus three
    % grey placeholders, since the placeholder grey is not isoluminant with the
    % palette. So the block now contrasts exactly that, half the trials each,
    % and is reported as a MANIPULATION CHECK - "passive viewing of these same
    % displays produces no pupil difference" - rather than as something to
    % subtract trial by trial.
    nControlTrials = luminanceControl.trials;
    controlBlocks = max(1, ceil(4*nControlTrials / TrialNum));
    pool = DesignMatrixMainr0013(controlBlocks, repsOneCue, repsTwoCue, SbjNo);

    six   = find(pool(:,3) == 1);           % 6 colours
    three = find(pool(:,3) ~= 1);           % 3 colours + 3 placeholders
    nEach = floor(nControlTrials / 2);
    if numel(six) < nEach || numel(three) < nEach
        error('runLuminanceControl:pool', ...
            'Need %d trials of each display type, have %d and %d.', ...
            nEach, numel(six), numel(three));
    end
    sel = [six(randperm(numel(six), nEach)); three(randperm(numel(three), nEach))];
    DesignMatrix_control = pool(sel(randperm(numel(sel))), :);
    DesignMatrix_main = DesignMatrix_control;
    nControlTrials = size(DesignMatrix_control, 1);

    % --- Instructions ---
    Screen('FillRect', window, grey);
    DrawFormattedText(window, LumControl_text, 'center', 'center', black);
    Screen('Flip', window);
    WaitSecs(1);
    while true
        [keyIsDown, ~, keyCode] = KbCheck(keyboardIndex);
        if keyIsDown && keyCode(space)
            break;
        end
        WaitSecs(0.01);
    end
    KbReleaseWait(1);

    eyeTrackCalibrate(eyeTrack)
    if isfield(eyeTrack, 'driftCorrect') && eyeTrack.driftCorrect
        eyeTrackDriftCorrect(eyeTrack, xCenter, yCenter)
    end
    eyeTrackMessage(eyeTrack, 'LUMCONTROL_BLOCK_START');

    data_lumControl = cell(nControlTrials, 1);

    for trial = 1:nControlTrials

        eyeTrackStatus(eyeTrack, 'LUM CONTROL %d/%d', trial, nControlTrials);
        eyeTrackDrawHost(eyeTrack, xPosVector, yPosVector, xCenter, yCenter, dotSizePix);
        eyeTrackStart(eyeTrack)
        eyeTrackMessage(eyeTrack, 'LUMCONTROL 1');
        eyeTrackMessage(eyeTrack, 'TRIAL_START %d', trial);

        encoding_main   % identical visual sequence, cues included

        % No response is collected. Hold the fixation frame for a fixed period
        % so the post-cue portion of the trial has a comparable duration.
        drawHexFrame(window, showHexagon, fixTrial, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);
        [~, controlHold_onset] = Screen('Flip', window);
        eyeTrackMessage(eyeTrack, 'LUMCONTROL_HOLD_ONSET');
        WaitSecs('UntilTime', controlHold_onset + luminanceControl.holdDuration - 0.5*ifi);

        % Matched ITI, which is also the baseline window for the next trial
        Screen('FillRect', window, grey);
        drawHexFrame(window, showHexagon, fixBaseline, PolyColor, xPosVector, yPosVector, PolyLineWidth, black, circleRect, lineWidth);
        [~, controlITI_onset] = Screen('Flip', window);
        eyeTrackMessage(eyeTrack, 'ITI_ONSET');
        eyeTrackMessage(eyeTrack, 'BASELINE_WINDOW_START');

        eyeTrackMessage(eyeTrack, 'TRIAL_END %d', trial);
        eyeTrackStop(eyeTrack)

        % Keep the display record so the control can be analysed on its own
        data_lumControl{trial}.EncodingType = EncodingType;
        data_lumControl{trial}.ChunkID = ChunkID;
        data_lumControl{trial}.NonChunkSet = NonChunkSet;
        data_lumControl{trial}.EncodingColorIndexes = EncodingColorIndexes;
        data_lumControl{trial}.encodingLuminance = encodingLuminance;
        data_lumControl{trial}.retentionLuminance = retentionLuminance;
        data_lumControl{trial}.luminanceDelta = luminanceDelta;

        WaitSecs('UntilTime', controlITI_onset + interTrialInterval - 0.5*ifi);
    end

    eyeTrackMessage(eyeTrack, 'LUMCONTROL_BLOCK_END');

    save(fullfile(sbj_folder_path, ['sbj_' SbjNo_str '_lumControl']), ...
         'data_lumControl', 'DesignMatrix_control');

    DesignMatrix_main = DesignMatrix_beforeControl;   % restore the real data
end
