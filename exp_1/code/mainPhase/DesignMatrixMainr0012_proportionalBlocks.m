function DesignMatrix_main = DesignMatrixMainr0012_proportionalBlocks(BlockNumber, TrialNum, SubjectNumber)
    %{
    Updated Design Matrix Structure:
    1   block
    2   trial
    3   chunkX (chunk number: 1 or 2)
    4   chunkY (chunk number: 3 or 4)
    5   condition (0 Constant; 1 Change)
    6   conditiontype (0 Constant; 2 Between; 3 Within)
    7   firstcue (1 ChunkX; 2 ChunkY)
    8   firstcueindex (1, 2, or 3)
    9   secondcue (1 ChunkX; 2 ChunkY)
    10  secondcueindex (1, 2, or 3)
    11  targetProbe
    12  Response
    13  ResponseCheck 
    14  RT
    15  ID
    16  blockType (1 Between-weighted; 2 Within-weighted)
    %}

    % Initialize design matrix
    DesignMatrix_main = zeros(BlockNumber * TrialNum, 16);
    
    % Define chunk pairs
    chunkX_values = [1, 2];
    chunkY_values = [3, 4];
    chunk_pairs = [1, 3; 1, 4; 2, 3; 2, 4];  % All 4 pairs
    
    for block = 1:BlockNumber
        % Calculate row indices for current block
        start_row = (block - 1) * TrialNum + 1;
        end_row = block * TrialNum;
        
        % Determine block type based on subject number
        if mod(SubjectNumber, 2) == 1  % Odd subject number
            if block <= BlockNumber/2
                blockType = 1; % Between-weighted
            else
                blockType = 2; % Within-weighted
            end
        else  % Even subject number
            if block <= BlockNumber/2
                blockType = 2; % Within-weighted
            else
                blockType = 1; % Between-weighted
            end
        end
        
        % Fill block, trial numbers, and block type
        DesignMatrix_main(start_row:end_row, 1) = block;
        DesignMatrix_main(start_row:end_row, 2) = 1:TrialNum;
        DesignMatrix_main(start_row:end_row, 16) = blockType;
        
        % Calculate exact trial counts (using floor to ensure we don't exceed TrialNum)
        constant_trials = floor(TrialNum * 0.30);
        
        if blockType == 1  % Between-weighted: 50% between, 20% within
            between_trials = floor(TrialNum * 0.50);
            within_trials = TrialNum - constant_trials - between_trials;
        else  % Within-weighted: 20% between, 50% within
            within_trials = floor(TrialNum * 0.50);
            between_trials = TrialNum - constant_trials - within_trials;
        end
        
        % Create trial structure with exact counts per chunk pair
        trial_structure = [];
        
        % Distribute trials equally across 4 chunk pairs for each condition
        % CONSTANT CONDITION
        trials_per_pair_constant = floor(constant_trials / 4);
        remainder_constant = constant_trials - (trials_per_pair_constant * 4);
        remainder_pairs_const = randperm(4, remainder_constant);  % Randomize which pairs get extra
        
        for pair_idx = 1:4
            x = chunk_pairs(pair_idx, 1);
            y = chunk_pairs(pair_idx, 2);
            n_trials = trials_per_pair_constant;
            if ismember(pair_idx, remainder_pairs_const)
                n_trials = n_trials + 1;  % Distribute remainder
            end
            for rep = 1:n_trials
                trial_structure = [trial_structure; x, y, 0, 0];
            end
        end
        
        % BETWEEN CONDITION
        trials_per_pair_between = floor(between_trials / 4);
        remainder_between = between_trials - (trials_per_pair_between * 4);
        remainder_pairs_bet = randperm(4, remainder_between);  % Randomize which pairs get extra
        
        for pair_idx = 1:4
            x = chunk_pairs(pair_idx, 1);
            y = chunk_pairs(pair_idx, 2);
            n_trials = trials_per_pair_between;
            if ismember(pair_idx, remainder_pairs_bet)
                n_trials = n_trials + 1;
            end
            for rep = 1:n_trials
                trial_structure = [trial_structure; x, y, 1, 2];
            end
        end
        
        % WITHIN CONDITION
        trials_per_pair_within = floor(within_trials / 4);
        remainder_within = within_trials - (trials_per_pair_within * 4);
        remainder_pairs_with = randperm(4, remainder_within);  % Randomize which pairs get extra
        
        for pair_idx = 1:4
            x = chunk_pairs(pair_idx, 1);
            y = chunk_pairs(pair_idx, 2);
            n_trials = trials_per_pair_within;
            if ismember(pair_idx, remainder_pairs_with)
                n_trials = n_trials + 1;
            end
            for rep = 1:n_trials
                trial_structure = [trial_structure; x, y, 1, 3];
            end
        end
        
        % Verify we have exactly TrialNum trials
        if size(trial_structure, 1) ~= TrialNum
            error('Trial count mismatch in block %d: expected %d, got %d', ...
                  block, TrialNum, size(trial_structure, 1));
        end
        
        % Shuffle trial order
        shuffled_order = randperm(size(trial_structure, 1));
        trial_structure = trial_structure(shuffled_order, :);
        
        % Fill chunkX, chunkY, condition, conditiontype
        DesignMatrix_main(start_row:end_row, 3:6) = trial_structure;
        
        % Prepare cue index distributions for equal distribution
        % Get indices for each condition type in this block
        constant_idx = find(DesignMatrix_main(start_row:end_row, 5) == 0);
        between_idx = find(DesignMatrix_main(start_row:end_row, 6) == 2);
        within_idx = find(DesignMatrix_main(start_row:end_row, 6) == 3);
        
        % CONSTANT CONDITION: Equal distribution of firstcue and firstcueindex
        if ~isempty(constant_idx)
            n_const = length(constant_idx);
            % Balance firstcue (1=ChunkX, 2=ChunkY)
            n_chunkX = floor(n_const / 2);
            n_chunkY = n_const - n_chunkX;
            firstcue_const = [ones(1, n_chunkX), 2*ones(1, n_chunkY)];
            firstcue_const = firstcue_const(randperm(n_const));
            
            % Balance firstcueindex (1, 2, 3)
            n_per_index = floor(n_const / 3);
            remainder = n_const - (n_per_index * 3);
            firstcueindex_const = [ones(1, n_per_index), 2*ones(1, n_per_index), 3*ones(1, n_per_index)];
            if remainder > 0
                firstcueindex_const = [firstcueindex_const, randi(3, 1, remainder)];
            end
            firstcueindex_const = firstcueindex_const(randperm(n_const));
        end
        
        % BETWEEN CONDITION: Equal distribution of firstcue and both indices
        if ~isempty(between_idx)
            n_bet = length(between_idx);
            % Balance firstcue
            n_chunkX = floor(n_bet / 2);
            n_chunkY = n_bet - n_chunkX;
            firstcue_between = [ones(1, n_chunkX), 2*ones(1, n_chunkY)];
            firstcue_between = firstcue_between(randperm(n_bet));
            
            % Balance firstcueindex
            n_per_index = floor(n_bet / 3);
            remainder = n_bet - (n_per_index * 3);
            firstcueindex_between = [ones(1, n_per_index), 2*ones(1, n_per_index), 3*ones(1, n_per_index)];
            if remainder > 0
                firstcueindex_between = [firstcueindex_between, randi(3, 1, remainder)];
            end
            firstcueindex_between = firstcueindex_between(randperm(n_bet));
            
            % Balance secondcueindex
            secondcueindex_between = [ones(1, n_per_index), 2*ones(1, n_per_index), 3*ones(1, n_per_index)];
            if remainder > 0
                secondcueindex_between = [secondcueindex_between, randi(3, 1, remainder)];
            end
            secondcueindex_between = secondcueindex_between(randperm(n_bet));
        end
        
        % WITHIN CONDITION: Equal distribution of firstcue and firstcueindex
        if ~isempty(within_idx)
            n_with = length(within_idx);
            % Balance firstcue
            n_chunkX = floor(n_with / 2);
            n_chunkY = n_with - n_chunkX;
            firstcue_within = [ones(1, n_chunkX), 2*ones(1, n_chunkY)];
            firstcue_within = firstcue_within(randperm(n_with));
            
            % Balance firstcueindex
            n_per_index = floor(n_with / 3);
            remainder = n_with - (n_per_index * 3);
            firstcueindex_within = [ones(1, n_per_index), 2*ones(1, n_per_index), 3*ones(1, n_per_index)];
            if remainder > 0
                firstcueindex_within = [firstcueindex_within, randi(3, 1, remainder)];
            end
            firstcueindex_within = firstcueindex_within(randperm(n_with));
        end
        
        % Now fill cue information for each trial
        const_counter = 1;
        between_counter = 1;
        within_counter = 1;
        
        for trial = 1:TrialNum
            row = start_row + trial - 1;
            
            condition = DesignMatrix_main(row, 5);
            conditiontype = DesignMatrix_main(row, 6);
            
            if condition == 0  % CONSTANT condition
                firstcue = firstcue_const(const_counter);
                firstcueindex = firstcueindex_const(const_counter);
                const_counter = const_counter + 1;
                
                DesignMatrix_main(row, 7) = firstcue;
                DesignMatrix_main(row, 8) = firstcueindex;
                DesignMatrix_main(row, 9) = firstcue;  % Same as first cue
                DesignMatrix_main(row, 10) = firstcueindex;  % Same index
                DesignMatrix_main(row, 11) = randi([0, 1]);  % Target probe
                
            elseif conditiontype == 2  % BETWEEN condition
                firstcue = firstcue_between(between_counter);
                firstcueindex = firstcueindex_between(between_counter);
                secondcueindex = secondcueindex_between(between_counter);
                between_counter = between_counter + 1;
                
                DesignMatrix_main(row, 7) = firstcue;
                DesignMatrix_main(row, 8) = firstcueindex;
                DesignMatrix_main(row, 9) = 3 - firstcue;  % Opposite chunk (1->2, 2->1)
                DesignMatrix_main(row, 10) = secondcueindex;
                DesignMatrix_main(row, 11) = randi([0, 1]);  % Target probe
                
            else  % WITHIN condition (conditiontype == 3)
                firstcue = firstcue_within(within_counter);
                firstcueindex = firstcueindex_within(within_counter);
                within_counter = within_counter + 1;
                
                % Choose secondcueindex from remaining indices (equally distributed)
                remaining_indices = setdiff([1, 2, 3], firstcueindex);
                secondcueindex = remaining_indices(randi(2));
                
                DesignMatrix_main(row, 7) = firstcue;
                DesignMatrix_main(row, 8) = firstcueindex;
                DesignMatrix_main(row, 9) = firstcue;  % Same chunk
                DesignMatrix_main(row, 10) = secondcueindex;
                DesignMatrix_main(row, 11) = randi([0, 1]);  % Target probe
            end
        end
    end
end