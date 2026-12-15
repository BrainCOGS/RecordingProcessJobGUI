
function createRecording(app, event)
%CREATERECORDING Copy recording files to cup and insert the recording into recording.Recording
%
%   The centerpiece of the "Add Recording" flow. Assembles the recording.Recording
%   key from the Tab 1 form, ROBOCOPYs the local data directory to cup (deleting
%   the local files afterwards only if app.DeleteLocalDataCheckBox is checked), and then
%   inserts Recording + its session part table + DefaultParams inside a single
%   DataJoint transaction. Called by createRecordingButton (default-params path)
%   or by checkParamSelection (hand-picked-params path).
%
%   Behavior vs no-behavior branch (app.IstherebehaviorSessionCheckBox):
%     - Checked: the part-table key is taken from the row of app.BehaviorSessions
%       matching app.BehaviorSessionDropDown.Value, giving subject_fullname,
%       session_date and session_number; user_id comes from the session. The row
%       is inserted into recording.RecordingBehaviorSession. session_date is
%       compacted to 'yyyymmdd' for the cup path.
%     - Unchecked: subject comes from app.RecordingSubjectDropDown, user_id is the
%       prefix of subject_fullname before the first '_', and the datetime is built
%       by buildRecordingDatetime from app.RecordingDateDatePicker (date) plus
%       app.RecordingDateTimePicker (a uispinner holding an hour 0-24). A RANDOM
%       number of minutes (rand()*60) is added to that hour to produce
%       recording_datetime, so the key is unique per registration. An empty date
%       picker or an hour outside 0-24 stops here with an error dialog. The row
%       goes into recording.RecordingRecordingSession instead.
%
%   recording_directory (the cup-relative path) differs between the two:
%     - with behavior:    /<user_id>/<subject_fullname>/<yyyymmdd>_g<session_number>/<last_folder>
%     - without behavior: /<user_id>/<subject_fullname>/<yyyymmdd_HHMMSS>/<last_folder>
%   where <last_folder> is the leaf of the selected local directory. local_directory
%   is stored with forward slashes; the Windows-separator form is what is handed to
%   copyRecording.
%
%   status_recording_id is set to 2 directly: because this method already copies
%   the data to cup itself (moving it when app.DeleteLocalDataCheckBox is checked,
%   copying and keeping the local files when not), statuses 0 (new) and 1
%   (copying) are skipped.
%
%   If app.SurgeryCheckBox is set and action.Surgery has no entry for the subject,
%   addSurgeryData is called first. If the surgery was not registered (the insert
%   failed, or the dialog was closed), confirmRecordingWithoutSurgery asks whether
%   to register the recording without one. Cancel stops there, before any file
%   is copied, and frees the button again. On success the recording id is reported, the
%   Recording Table tab is refreshed and selected, and the param selection state
%   (app.PreParamSelectionTable / app.ParamSelectionTable and the fragment list
%   boxes) is reset, as is app.DeleteLocalDataCheckBox (back to checked), so
%   keeping the local files is chosen again for each recording. On any error
%   inside the transaction it is cancelled, so a failed insert never leaves a
%   half-registered recording. Files already copied remain on cup (and, if they
%   were moved, are no longer on this computer). Any failure -- reading the form
%   and the DB before the copy, the copy itself, or the insert -- shows one error
%   dialog, re-enables the button and is reported to Slack through
%   notifySlackJobFailure. A copy that did not succeed (copyRecording returns -1,
%   see interpretRobocopyExitCode) says why, and whether it was a copy or a move.
%   If something fails after the commit (refreshing the tables or the dialog),
%   the recording is registered: the GUI says so with a warning, nothing goes
%   to Slack, the checkbox is reset and the button stays off, so it cannot be
%   registered twice.
%
%   Inputs:
%       app (RecordingProcessJobGUI) - The GUI application object
%       event                        - ButtonPushed event of the calling button;
%                                      only event.Source.Enable is used, to
%                                      re-enable the button on failure
%
%   Outputs:
%       None - Inserts recording.Recording, one of
%              recording.RecordingBehaviorSession / RecordingRecordingSession,
%              and recording.DefaultParams; copies (or moves) recording files
%              to cup
%
%   Dependencies:
%       - DataJoint tables: recording.Recording, recording.RecordingBehaviorSession,
%         recording.RecordingRecordingSession, recording.DefaultParams,
%         action.Surgery; a transaction on their connection (tableConn)
%       - createDefaultParamsRecord, buildRecordingDatetime, copyRecording,
%         addSurgeryData, confirmRecordingWithoutSurgery, spec_fullfile, tableConn,
%         fillRecordingTable, fillRecordingSubjectRT, fillRecordingUserRT,
%         updateBusyLabel, notifySlackJobFailure
%       - ROBOCOPY (via copyRecording)
%
%   See also: createRecordingButton, createDefaultParamsRecord, copyRecording,
%             checkParamSelection

updateBusyLabel(app, false);

% Everything up to the copy reads the form and the DB; a failure here is
% reported like the copy and the insert below, and frees the button again.
try
    % Get default parameters record (or records)
    default_params_record = createDefaultParamsRecord(app);

    %Filter behavior session
    if app.IstherebehaviorSessionCheckBox.Value
        behavior_session = app.BehaviorSessions( ...
            matches(app.BehaviorSessions.session_name, app.BehaviorSessionDropDown.Value), :);
        %Generate key for part table
        key_part.subject_fullname    = behavior_session.subject_fullname{:};
        user_id = behavior_session.user_id{:};
        key_part.session_date        = behavior_session.session_date{:};
        key_part.session_number      = behavior_session.session_number;
        session_date = [key_part.session_date(1:4) key_part.session_date(6:7) key_part.session_date(9:10)];

    % If there is not associated behavior
    else
        key_part.subject_fullname = app.RecordingSubjectDropDown.Value;
        user_id = strsplit(key_part.subject_fullname,'_');
        user_id = user_id{1};
        %An untouched date picker is NaT, which datestr can't format. A
        %missing date is the user's to fix, so it is not reported to Slack.
        try
            [key_part.recording_datetime, session_date] = buildRecordingDatetime( ...
                app.RecordingDateDatePicker.Value, app.RecordingDateTimePicker.Value, rand()*60);
        catch err
            uiconfirm(app.UIFigure,['Recording was not created: ' err.message], ...
                'Recording date', ...
                'Options',{'OK'}, ...
                'Icon','error');
            event.Source.Enable = 'on';
            updateBusyLabel(app, true);
            return
        end
    end


    % Add surgery if needed. If it was not registered (insert failed, or the
    % dialog was closed), the operator decides now, before any file is copied.
    surgery_info = fetch(action.Surgery & key_part);
    if app.SurgeryCheckBox.Value && isempty(surgery_info)
        surgery_outcome = addSurgeryData(app, key_part.subject_fullname, user_id, app.Configuration.RecordingModality);
        proceed = confirmRecordingWithoutSurgery(key_part.subject_fullname, surgery_outcome, ...
            @(msg, title, options, cancel_option) uiconfirm(app.UIFigure, msg, title, ...
                'Options', options, ...
                'DefaultOption', cancel_option, ...
                'CancelOption', cancel_option, ...
                'Icon', 'warning'), ...
            app.AllSurgeryStuff.error_message);
        if ~proceed
            event.Source.Enable = 'on';
            updateBusyLabel(app, true);
            return
        end
    end


    % Generate key for recording table
    key.recording_modality  = app.Configuration.RecordingModality;
    key.location            = app.Configuration.System;


    this_local_directory = app.RecordingDirectoryTable{...
        matches(app.RecordingDirectoryTable.rec_dir_dropdown, app.RecordingDirectoryDropDown.Value), 'full_recording_directory'};
    this_local_directory = this_local_directory{:};
    %this_local_directory         = fullfile(app.Configuration.RecordingRootDirectory, app.RecordingDirectoryDropDown.Value);
    last_folder             = strsplit(this_local_directory,filesep);
    last_folder             = last_folder{end};
    %key.recording_directory = spec_fullfile('/', user_id, key_part.subject_fullname, session_date, [session_date '_g' num2str(key_part.session_number)], last_folder);
    %Slight difference if there is behavior or not how is saved directory
    if app.IstherebehaviorSessionCheckBox.Value
        key.recording_directory = spec_fullfile('/', user_id, key_part.subject_fullname, [session_date '_g' num2str(key_part.session_number)], last_folder);
    else
        key.recording_directory = spec_fullfile('/', user_id, key_part.subject_fullname, session_date, last_folder);
    end
    if ispc
        key.local_directory     = strrep(this_local_directory,'\','/');
        this_recording_directory = strrep(key.recording_directory,'/','\');
    else
        key.local_directory     = this_local_directory;
        this_recording_directory = key.recording_directory;
    end
    % The GUI transfers the files before registration, skipping status 0 & 1.
    key.status_recording_id = 2;


    % Whether ROBOCOPY deletes the local files once they are on cup (/MOV)
    delete_local = logical(app.DeleteLocalDataCheckBox.Value);

    % What to tell Slack if the copy or the insert fails
    slack_context = struct( ...
        'system', key.location, ...
        'recording_modality', key.recording_modality, ...
        'subject_fullname', key_part.subject_fullname, ...
        'local_directory', this_local_directory, ...
        'recording_directory', key.recording_directory, ...
        'delete_local', delete_local);

    % The connection the inserts go through, taken before anything is copied.
    % dj.conn() may hold no connection at all (see tableConn).
    conn = tableConn(recording.Recording);
catch err
    notifySlackJobFailure('Recording preparation', struct( ...
        'system', app.Configuration.System, ...
        'recording_modality', app.Configuration.RecordingModality, ...
        'recording_directory', app.RecordingDirectoryDropDown.Value), err);
    uiconfirm(app.UIFigure,['Recording was not created: ' err.message], ...
        '', ...
        'Options',{'OK'}, ...
        'Icon','error');
    event.Source.Enable = 'on';
    updateBusyLabel(app, true);
    return
end

% Copy (or move) recording files from the local machine to cup
try
    if delete_local
        copy_message = 'Moving session files to cup. Local files are removed after copying.';
    else
        copy_message = 'Copying session files to cup. Local files are kept.';
    end
    progressdlg = uiprogressdlg(app.UIFigure, 'Message', copy_message, 'Indeterminate','on');
    [status, copy_problem] = copyRecording(app, this_recording_directory, this_local_directory, key.recording_modality, delete_local);
    close(progressdlg)
catch err
    if exist('progressdlg', 'var') && isvalid(progressdlg)
        close(progressdlg)
    end
    notifySlackJobFailure('Recording copy to cup', slack_context, err);
    uiconfirm(app.UIFigure,['Recording was not created: ' err.message], ...
        '', ...
        'Options',{'OK'}, ...
        'Icon','error');
    event.Source.Enable = 'on';
    updateBusyLabel(app, true);
    %Already reported; the status == -1 branch below would report it again
    return
end
%error(err.message);
if status ~= -1
    
    %insert values
    committed = false;
    try
        conn.startTransaction();
        %Insert recording and then recordingProcess
        insert(recording.Recording, key);
        recording_id = fetch(recording.Recording, 'ORDER BY recording_id desc LIMIT 1');
        key_part.recording_id = recording_id.recording_id;
        [default_params_record.('recording_id')] = deal(recording_id.recording_id);
        %If there is no preprocessing steps set to 0 (for imaging right now)
        if isempty(default_params_record.preprocess_param_steps_id)
            default_params_record.preprocess_param_steps_id = 0;
        end
        %process_key.recording_id = key_part.recording_id;
        if app.IstherebehaviorSessionCheckBox.Value
            insert(recording.RecordingBehaviorSession, key_part);
        else
            insert(recording.RecordingRecordingSession, key_part);
        end
        insert(recording.DefaultParams, default_params_record);
        conn.commitTransaction
        committed = true;

        fillRecordingTable(app);
        fillRecordingSubjectRT(app);
        fillRecordingUserRT(app);
        app.TabGroup.SelectedTab = app.RecordingTableTab;
        
        updateBusyLabel(app, true);
        
        uiconfirm(app.UIFigure,['Recording was registered successfully with id: ' num2str(recording_id.recording_id)] , ...
            'Job Creation Success', ...
            'Options',{'OK'}, ...
            'Icon','success');
        
        app.PreParamSelectionTable = [];
        app.ParamSelectionTable = [];
        
        app.ListBoxFragmentRecordingPreParams.Items = {'0', '1', '2', '3', '4'};
        app.ListBoxFragmentRecording2Params.Items = {'0', '1', '2', '3', '4'};
        
        app.CreateProcessingJobButton2.Enable = 'off';
        
        % Keeping the local files is chosen per recording, not carried over
        app.DeleteLocalDataCheckBox.Value = true;
        
    catch err
        if committed
            % The recording is registered; only updating the GUI failed. The
            % button stays off, as on success: a retry would register it twice.
            app.DeleteLocalDataCheckBox.Value = true;
            updateBusyLabel(app, true);
            uiconfirm(app.UIFigure, ['Recording was registered with id ' ...
                num2str(recording_id.recording_id) ...
                ', but updating the GUI afterwards failed: ' err.message], ...
                '', ...
                'Options',{'OK'}, ...
                'Icon','warning');
        else
            err = cancelOpenTransaction(conn, err);
            notifySlackJobFailure('Recording registration', slack_context, err);
            uiconfirm(app.UIFigure,['Recording was not created: ' err.message], ...
                '', ...
                'Options',{'OK'}, ...
                'Icon','error');
            event.Source.Enable = 'on';
            updateBusyLabel(app, true);
        end
    end
    
else
    %copyRecording returned -1 without throwing, so there is no err to report
    notifySlackJobFailure('Recording copy to cup', slack_context, ...
        ['copyRecording returned -1: ' copy_problem]);
    if delete_local
        copy_verb = 'move';
    else
        copy_verb = 'copy';
    end
    uiconfirm(app.UIFigure,['Recording was not created because the ' copy_verb ...
        ' to cup did not succeed. ' copy_problem], ...
        '', ...
        'Options',{'OK'}, ...
        'Icon','error');
    event.Source.Enable = 'on';
    updateBusyLabel(app, true);
end



