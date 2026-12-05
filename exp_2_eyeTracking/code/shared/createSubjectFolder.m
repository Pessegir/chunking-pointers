
% Initial subject folder name
base_folder_name = ['sbj_' SbjNo_str];
full_folder_path = fullfile(save_path, base_folder_name);

% If folder exists, add a suffix like _1, _2, etc.
suffix = 1;
sbj_folder_path = full_folder_path;

while exist(sbj_folder_path, 'dir')
    new_folder_name = [base_folder_name '_' num2str(suffix)];
    sbj_folder_path = fullfile(save_path, new_folder_name);
    suffix = suffix + 1;
end

% Create the folder
mkdir(sbj_folder_path);
disp(['Created folder: ' sbj_folder_path]);
WaitSecs(1);
