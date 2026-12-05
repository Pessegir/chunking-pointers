%% Practice Session
DesignMatrix_main_practice = DesignMatrixMainr001C(1, 80);
DesignMatrix_main = DesignMatrix_main_practice;
 
drawingIntro_main  
WaitSecs(1);

for trial = 1:80        
    
    if trial > 40 && size(DesignMatrix_main_practice,1) >= 40 && mean(DesignMatrix_main_practice(1:40, 13)) >= 0.8
        break;
    end

    encoding_main
    response_and_feedbackScreen_main

%%  Save Data | Saving data to the matrix for the current trial   
    DesignMatrix_main_practice(trial, 12) = response;
    DesignMatrix_main_practice(trial, 13) = ResponseCheck;
    DesignMatrix_main_practice(trial, 14) = rt;
 
end
practiceSession = 0;