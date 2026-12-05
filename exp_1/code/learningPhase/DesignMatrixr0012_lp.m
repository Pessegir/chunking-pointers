function [DesignMat] = DesignMatrixr0012_lp()
    % Initialize the individual matrices
    DesignMat_constant = zeros(72, 3);
    DesignMat_dynamic = zeros(36, 3);
    
    % --- Populate ExpMatrix_constant ---
    % TrialNum for ExpMatrix_constant (1 to 36)
    DesignMat_constant(:, 1) = (1:72)';
    
    % Chunk patterns
    chunk_pattern_1 = repmat([1; 1; 1], 1, 1); % The first chunk is presented 3 times.
    chunk_pattern_2 = repmat([2; 2; 2], 1, 1); % The second chunk is presented 3 times.
    chunk_pattern_3_base = [1; 2; 2; 1; 1; 2]; % Base pattern for chunks 1 and 2, presented 6 times total.
    chunk_pattern_3 = chunk_pattern_3_base(randperm(length(chunk_pattern_3_base))); % Randomizes pattern 3.
    chunk_pattern_4 = repmat([3; 3; 3], 1, 1); % The third chunk is presented 3 times.
    chunk_pattern_5 = repmat([4; 4; 4], 1, 1); % The fourth chunk is presented 3 times.
    chunk_pattern_6_base = [3; 4; 3; 3; 4; 4;]; % Base pattern for chunks 3 and 4, presented 6 times total.
    chunk_pattern_6 = chunk_pattern_6_base(randperm(length(chunk_pattern_6_base))); % Randomizes pattern 6.
    chunk_pattern_all_base1 = repmat([1;2;3;4], 6, 1); % All chunks presented randomly 6 times, totaling 24 trials. Trials start from the cue screen, skipping the encoding screen.
    chunk_pattern_all_random1 = chunk_pattern_all_base1(randperm(length(chunk_pattern_all_base1))); % Randomizes the 'all chunks' pattern.
    chunk_pattern_all_base2 = repmat([1;2;3;4], 6, 1); % All chunks presented randomly 6 times, totaling 24 trials. Accuracy is measured at the end; if not 100%, an additional 12 trials are added.
    chunk_pattern_all_random2 = chunk_pattern_all_base2(randperm(length(chunk_pattern_all_base2))); % Randomizes the second 'all chunks' pattern.
        
    % Assign Chunk numbers to ExpMatrix_constant
    DesignMat_constant(1:3, 2) = chunk_pattern_1;
    DesignMat_constant(4:6, 2) = chunk_pattern_2;
    DesignMat_constant(7:12, 2) = chunk_pattern_3;
    DesignMat_constant(13:15, 2) = chunk_pattern_4;
    DesignMat_constant(16:18, 2) = chunk_pattern_5;
    DesignMat_constant(19:24, 2) = chunk_pattern_6;
    DesignMat_constant(25:48, 2) = chunk_pattern_all_random1;
    DesignMat_constant(49:72, 2) = chunk_pattern_all_random2;
    
    % cue_patterns 
    cue_p1 = repmat([1;2;3], 1, 1);
    cueEven = repmat([1;2;3], 1, 1);
    cueOdd = repmat([1;2;3], 1, 1);
    cueRest = repmat([1;2;3], 4, 1);
    for p1 = 1:7
        if p1 < 4
            rowOnset = (p1*3)-2;
            rowOffset = rowOnset + 2;
        elseif p1 == 7
            rowOnset = 25;
            rowOffset = 72;
        else
            rowOnset = (p1*3)-2+3;
            rowOffset = rowOnset + 2;
        end

        if mod(p1,3) == 0
            cueEven_shuffled = cueEven(randperm(length(cueEven)));
            cueOdd_shuffled = cueOdd(randperm(length(cueOdd)));
            evenIdx = 1;
            oddIdx = 1;
            for a = rowOnset:rowOffset+3
                if mod(DesignMat_constant(a, 2), 2) == 0 
                    DesignMat_constant(a, 3) = cueEven_shuffled(evenIdx);
                    evenIdx = evenIdx + 1;
                else
                    DesignMat_constant(a, 3) = cueOdd_shuffled(oddIdx);
                    oddIdx = oddIdx +1;
                end
            end
            evenIdx = 1;
            oddIdx = 1;
        elseif p1 < 7
            cue_p1_shuffled = cue_p1(randperm(length(cue_p1)));    
            DesignMat_constant(rowOnset:rowOffset, 3) = cue_p1_shuffled;
        else
            for x = 1:4
                cueRest_shuffled = cueRest(randperm(length(cueRest)));
                cueRest_index = 1;
                for y = rowOnset:72
                    if mod(DesignMat_constant(y, 2), 4)+1 == x
                        DesignMat_constant(y, 3) = cueRest_shuffled(cueRest_index);
                        cueRest_index = cueRest_index + 1;
                    end
                end
                cueRest_index = 1;
            end
        end
    end
    
    
    [chunk, cue] = ndgrid(1:4, 1:3); % creates all pairs
    pairs = [chunk(:), cue(:)];     % convert to 12x2 matrix
    
    % Shuffle the rows randomly
    pairs = repmat(pairs, 1, 1);
    shuffled_pairs = pairs(randperm(size(pairs, 1)), :);
    DesignMat_dynamic(:,1) = (73:108)'; 
    DesignMat_dynamic(1:12,2:3) = shuffled_pairs;
    DesignMat = [DesignMat_constant;DesignMat_dynamic];
end
