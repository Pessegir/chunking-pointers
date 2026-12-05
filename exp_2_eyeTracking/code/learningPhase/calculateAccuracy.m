function [accuracy_matrix] = calculateAccuracy(data, trialOnset, trialOffset)

% Assume 'data' is your 200x9 matrix

stimulus_column = 2;
response_column = 6;

% Filter data up to trial 84
filtered_data = data(trialOnset:trialOffset, :);

% Get unique stimulus types (excluding 0)
stimulus_types = unique(filtered_data(:, stimulus_column));
stimulus_types(stimulus_types == 0) = [];  % Remove zeros if any

% Initialize result matrix [stimulus_type, accuracy]
accuracy_matrix = zeros(length(stimulus_types), 2);

% Compute accuracy for each stimulus type
for i = 1:length(stimulus_types)
    stim = stimulus_types(i);
    stim_trials = filtered_data(filtered_data(:, stimulus_column) == stim, :);
    correct_responses = sum(stim_trials(:, response_column) == 1);
    total_trials = size(stim_trials, 1);
    accuracy = correct_responses / total_trials;
    
    accuracy_matrix(i, :) = [stim, accuracy];
end
