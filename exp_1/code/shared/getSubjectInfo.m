%%                   3| Get the Subject Info
%clc;

prompt = {'Subject Number','Age','Gender','Handedness'}; % Define subject info prompts
box = inputdlg(prompt, 'Enter Subject Information', 1); % Create input dialog box

if length(box) == 4   % Check if all required inputs are provided
    SbjNo_str = num2str(box{1}); % Convert subject number to string
    SbjNo = str2double(box{1}); % Convert subject number to double
    Age = num2str(box{2}); % Convert age to string
    Gender = num2str(box{3}); % Convert gender to string
    Handedness = num2str(box{4}); % Convert handedness to string
else
    return; % Exit if inputs are insufficient
end

StartTime = GetSecs; % Save experiment start time

% Store subject information in a structure
SubjectInfo.SbjNo = SbjNo;
SubjectInfo.Age = Age;
SubjectInfo.Gender = Gender;
SubjectInfo.Handedness = Handedness;
SubjectInfo.StartTime = StartTime;