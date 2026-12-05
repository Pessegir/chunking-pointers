% Generate design matrix
BlockNumber = 8;
TrialNum = 50;
SubjectNumber = 1;  % or any subject number

DesignMatrix = DesignMatrixMainr0012_proportionalBlocks(BlockNumber, TrialNum, SubjectNumber);

% Validate the design matrix
results = ValidateDesignMatrix(DesignMatrix, BlockNumber, TrialNum, SubjectNumber);

function validation_results = ValidateDesignMatrix(DesignMatrix_main, BlockNumber, TrialNum, SubjectNumber)
    %{
    Validates the design matrix against all specifications
    Returns a structure with validation results and statistics
    %}
    
    validation_results = struct();
    
    fprintf('\n========================================\n');
    fprintf('DESIGN MATRIX VALIDATION\n');
    fprintf('========================================\n');
    fprintf('Subject Number: %d\n', SubjectNumber);
    fprintf('Total Blocks: %d\n', BlockNumber);
    fprintf('Trials per Block: %d\n', TrialNum);
    fprintf('Total Trials: %d\n\n', BlockNumber * TrialNum);
    
    %% 1. Block Type Assignment Check
    fprintf('1. BLOCK TYPE ASSIGNMENT\n');
    fprintf('----------------------------------------\n');
    
    block_types = DesignMatrix_main(1:TrialNum:end, 16);
    
    if mod(SubjectNumber, 2) == 1
        expected_first_half = 1;
        expected_second_half = 2;
        fprintf('Subject is ODD: First half should be Between-weighted (1)\n');
    else
        expected_first_half = 2;
        expected_second_half = 1;
        fprintf('Subject is EVEN: First half should be Within-weighted (2)\n');
    end
    
    first_half_types = block_types(1:BlockNumber/2);
    second_half_types = block_types(BlockNumber/2+1:end);
    
    fprintf('First half blocks: %s\n', mat2str(first_half_types'));
    fprintf('Second half blocks: %s\n', mat2str(second_half_types'));
    
    check1 = all(first_half_types == expected_first_half) && ...
             all(second_half_types == expected_second_half);
    fprintf('✓ Block type assignment: %s\n\n', string_check(check1));
    
    validation_results.block_type_correct = check1;
    
    %% 2. Trial Distribution per Block Type
    fprintf('2. TRIAL DISTRIBUTION BY BLOCK TYPE\n');
    fprintf('----------------------------------------\n');
    
    for bt = 1:2
        block_type_name = {'Between-weighted', 'Within-weighted'};
        fprintf('\n%s Blocks (Type %d):\n', block_type_name{bt}, bt);
        
        % Get all trials for this block type
        block_type_trials = DesignMatrix_main(DesignMatrix_main(:, 16) == bt, :);
        total_trials_bt = size(block_type_trials, 1);
        
        % Count conditions
        constant_count = sum(block_type_trials(:, 5) == 0);
        between_count = sum(block_type_trials(:, 6) == 2);
        within_count = sum(block_type_trials(:, 6) == 3);
        
        constant_pct = (constant_count / total_trials_bt) * 100;
        between_pct = (between_count / total_trials_bt) * 100;
        within_pct = (within_count / total_trials_bt) * 100;
        
        fprintf('  Total trials: %d\n', total_trials_bt);
        fprintf('  Constant: %d (%.1f%%) [Expected: 30%%]\n', constant_count, constant_pct);
        fprintf('  Between:  %d (%.1f%%) [Expected: %s]\n', between_count, between_pct, ...
                ternary(bt == 1, '50%', '20%'));
        fprintf('  Within:   %d (%.1f%%) [Expected: %s]\n', within_count, within_pct, ...
                ternary(bt == 1, '20%', '50%'));
        
        % Check if percentages are within acceptable range (±2%)
        if bt == 1  % Between-weighted
            check_const = abs(constant_pct - 30) <= 2;
            check_between = abs(between_pct - 50) <= 2;
            check_within = abs(within_pct - 20) <= 2;
        else  % Within-weighted
            check_const = abs(constant_pct - 30) <= 2;
            check_between = abs(between_pct - 20) <= 2;
            check_within = abs(within_pct - 50) <= 2;
        end
        
        fprintf('  ✓ Distribution check: %s\n', string_check(check_const && check_between && check_within));
        
        validation_results.(sprintf('block_type_%d_distribution', bt)) = ...
            struct('constant', constant_count, 'between', between_count, 'within', within_count);
    end
    
    fprintf('\n');
    
    %% 3. Chunk Pair Distribution
    fprintf('3. CHUNK PAIR DISTRIBUTION\n');
    fprintf('----------------------------------------\n');
    
    chunk_pairs = [DesignMatrix_main(:, 3), DesignMatrix_main(:, 4)];
    unique_pairs = unique(chunk_pairs, 'rows');
    
    fprintf('Chunk Pairs (X, Y):\n');
    for i = 1:size(unique_pairs, 1)
        pair = unique_pairs(i, :);
        count = sum(chunk_pairs(:, 1) == pair(1) & chunk_pairs(:, 2) == pair(2));
        pct = (count / size(DesignMatrix_main, 1)) * 100;
        fprintf('  X%d-Y%d: %d trials (%.1f%%) [Expected: 25%%]\n', pair(1), pair(2), count, pct);
    end
    
    % Check if all pairs are within ±2% of 25%
    pair_balanced = true;
    for i = 1:size(unique_pairs, 1)
        pair = unique_pairs(i, :);
        count = sum(chunk_pairs(:, 1) == pair(1) & chunk_pairs(:, 2) == pair(2));
        pct = (count / size(DesignMatrix_main, 1)) * 100;
        if abs(pct - 25) > 2
            pair_balanced = false;
        end
    end
    fprintf('✓ Chunk pair balance: %s\n\n', string_check(pair_balanced));
    
    validation_results.chunk_pairs_balanced = pair_balanced;
    
    %% 4. First Cue Distribution
    fprintf('4. FIRST CUE DISTRIBUTION (ChunkX vs ChunkY)\n');
    fprintf('----------------------------------------\n');
    
    for cond = [0, 2, 3]  % Constant, Between, Within
        if cond == 0
            cond_name = 'Constant';
            trials_cond = DesignMatrix_main(DesignMatrix_main(:, 5) == 0, :);
        elseif cond == 2
            cond_name = 'Between';
            trials_cond = DesignMatrix_main(DesignMatrix_main(:, 6) == 2, :);
        else
            cond_name = 'Within';
            trials_cond = DesignMatrix_main(DesignMatrix_main(:, 6) == 3, :);
        end
        
        if isempty(trials_cond)
            continue;
        end
        
        chunkX_count = sum(trials_cond(:, 7) == 1);
        chunkY_count = sum(trials_cond(:, 7) == 2);
        total_cond = size(trials_cond, 1);
        
        fprintf('%s condition:\n', cond_name);
        fprintf('  ChunkX (1): %d (%.1f%%)\n', chunkX_count, (chunkX_count/total_cond)*100);
        fprintf('  ChunkY (2): %d (%.1f%%)\n', chunkY_count, (chunkY_count/total_cond)*100);
        
        balance_check = abs((chunkX_count/total_cond)*100 - 50) <= 5;
        fprintf('  ✓ Balance: %s\n', string_check(balance_check));
    end
    
    fprintf('\n');
    
    %% 5. Cue Index Distribution
    fprintf('5. CUE INDEX DISTRIBUTION (1, 2, 3)\n');
    fprintf('----------------------------------------\n');
    
    for cond = [0, 2, 3]
        if cond == 0
            cond_name = 'Constant';
            trials_cond = DesignMatrix_main(DesignMatrix_main(:, 5) == 0, :);
        elseif cond == 2
            cond_name = 'Between';
            trials_cond = DesignMatrix_main(DesignMatrix_main(:, 6) == 2, :);
        else
            cond_name = 'Within';
            trials_cond = DesignMatrix_main(DesignMatrix_main(:, 6) == 3, :);
        end
        
        if isempty(trials_cond)
            continue;
        end
        
        fprintf('%s condition - First Cue Index:\n', cond_name);
        total_cond = size(trials_cond, 1);
        for idx = 1:3
            count = sum(trials_cond(:, 8) == idx);
            fprintf('  Index %d: %d (%.1f%%) [Expected: 33.3%%]\n', idx, count, (count/total_cond)*100);
        end
        
        if cond == 2  % Between also has independent second cue index
            fprintf('%s condition - Second Cue Index:\n', cond_name);
            for idx = 1:3
                count = sum(trials_cond(:, 10) == idx);
                fprintf('  Index %d: %d (%.1f%%) [Expected: 33.3%%]\n', idx, count, (count/total_cond)*100);
            end
        end
    end
    
    fprintf('\n');
    
    %% 6. Condition Logic Validation
    fprintf('6. CONDITION LOGIC VALIDATION\n');
    fprintf('----------------------------------------\n');
    
    % Check CONSTANT: same cue, same index
    constant_trials = DesignMatrix_main(DesignMatrix_main(:, 5) == 0, :);
    constant_check = all(constant_trials(:, 7) == constant_trials(:, 9)) && ...
                     all(constant_trials(:, 8) == constant_trials(:, 10));
    fprintf('Constant trials: Same cue & same index: %s\n', string_check(constant_check));
    
    % Check BETWEEN: opposite chunk
    between_trials = DesignMatrix_main(DesignMatrix_main(:, 6) == 2, :);
    between_check = all((between_trials(:, 7) + between_trials(:, 9)) == 3);
    fprintf('Between trials: Opposite chunks: %s\n', string_check(between_check));
    
    % Check WITHIN: same chunk, different index
    within_trials = DesignMatrix_main(DesignMatrix_main(:, 6) == 3, :);
    within_check = all(within_trials(:, 7) == within_trials(:, 9)) && ...
                   all(within_trials(:, 8) ~= within_trials(:, 10));
    fprintf('Within trials: Same chunk, different index: %s\n', string_check(within_check));
    
    fprintf('\n');
    
    validation_results.logic_checks = struct('constant', constant_check, ...
                                             'between', between_check, ...
                                             'within', within_check);
    
    %% 7. Summary
    fprintf('========================================\n');
    fprintf('VALIDATION SUMMARY\n');
    fprintf('========================================\n');
    
    all_checks = [check1, pair_balanced, constant_check, between_check, within_check];
    
    if all(all_checks)
        fprintf('✓✓✓ ALL CHECKS PASSED ✓✓✓\n');
        validation_results.overall_pass = true;
    else
        fprintf('✗✗✗ SOME CHECKS FAILED ✗✗✗\n');
        validation_results.overall_pass = false;
    end
    
    fprintf('========================================\n\n');
end

function result = string_check(logical_value)
    if logical_value
        result = 'PASS ✓';
    else
        result = 'FAIL ✗';
    end
end

function result = ternary(condition, true_val, false_val)
    if condition
        result = true_val;
    else
        result = false_val;
    end
end