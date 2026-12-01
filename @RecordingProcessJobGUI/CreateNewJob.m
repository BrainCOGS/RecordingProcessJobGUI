
function CreateNewJob(app, event)
%CREATENEWJOB Clone the selected job as a new job with the parameters chosen in Tab 2
%
%   ButtonPushed callback that RunJobDiffParams attaches to
%   app.CreateProcessingJobButton2 ('Register Job') on the "Select Parameters"
%   tab. It inserts a brand-new recording_process.Processing job over the same
%   recording and fragment as app.jobid_to_copy, but with the paramset currently
%   selected in app.ProcessingParamsDropDown / app.PreprocessingParamsDropDown.
%
%   The source job is fetched for recording_id, fragment_number and
%   recording_process_pre_path; job_id is stripped so the DB auto-assigns a new
%   one, and status_processing_id is set to 0 so the automatic pipeline picks the
%   job up. Everything then runs in one DataJoint transaction:
%     - insert the Processing row;
%     - re-read the highest job_id to learn the new job's id, and update its
%       recording_process_post_path to <pre_path>/job_id_<new id> (built with
%       spec_fullfile so the separator is '/' regardless of platform);
%     - for electrophysiology only, insert the params record into
%       app.job_part_parms_table.electrophysiology.table_class
%       (recording_process.ProcessingEphysParams), resolving the dropdown
%       selections back to indices through the modality-filtered
%       app.PreProcessParamList and app.ProcessParams. There is no imaging branch:
%       an imaging clone gets a Processing row but no ProcessingImagingParams row.
%   On success the job table and its filter dropdowns are refreshed and the GUI
%   returns to the "Manage Processing Jobs" tab. On failure the transaction is
%   cancelled, so a job can never be left without its params record, and the
%   failure is reported to Slack through notifySlackJobFailure.
%   If something fails after the commit, the job exists: the GUI says so with a
%   warning, nothing goes to Slack and the button stays off.
%
%   Inputs:
%       app (RecordingProcessJobGUI) - The application object. Reads
%                                      app.jobid_to_copy and
%                                      app.modality_job_id_copy, both set by
%                                      RunJobDiffParams
%       event                        - ButtonPushed event; event.Source is
%                                      re-enabled on error
%
%   Outputs:
%       None - Inserts a recording_process.Processing row (plus a
%              recording_process.ProcessingEphysParams row for ephys) and
%              refreshes app.JobTable
%
%   Dependencies:
%       - recording_process.Processing, recording_process.ProcessingEphysParams
%       - fillJobTable, fillRecordingSubject, fillRecordingUser
%       - spec_fullfile, updateBusyLabel, notifySlackJobFailure
%       - tableConn (transaction handling)
%
%   See also: RunJobDiffParams, RerunJob, fillParams2Select, fillJobTable

% Get all info to insert recording_process.Processing table

updateBusyLabel(app, false);

modality = app.modality_job_id_copy;
this_PreProcessParamList = app.PreProcessParamList(app.PreProcessParamList.recording_modality == modality, :);
this_ProcessParams = app.ProcessParams(app.ProcessParams.recording_modality == modality, :);


job_data = fetch(recording_process.Processing & app.jobid_to_copy,'recording_id', 'fragment_number', 'recording_process_pre_path');

job_data = rmfield(job_data, 'job_id');
job_data.status_processing_id = 0;

committed = false;
try
    conn = tableConn(recording_process.Processing);
    conn.startTransaction();
    %Insert recording and then recordingProcess
    insert(recording_process.Processing, job_data);
    new_job_id = fetch(recording_process.Processing, 'ORDER BY job_id desc LIMIT 1');
    post_path = spec_fullfile('/', job_data.recording_process_pre_path, ['job_id_' num2str(new_job_id.job_id)]);
    update(recording_process.Processing & new_job_id, 'recording_process_post_path', post_path);
    
    if strcmp(app.modality_job_id_copy,'electrophysiology')
        %Create param record for job
        new_record_params.job_id = new_job_id.job_id;
        
        %Get preparam selected for new job
        preprocess_idx_field = app.preparam_steps_table_names.electrophysiology.preprocess_steps_idx_field;
        idx_selected_preparam = find(this_PreProcessParamList.(app.preprocess_steps_name_field) == app.PreprocessingParamsDropDown.Value,1,'first');
        new_record_params.(preprocess_idx_field) = this_PreProcessParamList{idx_selected_preparam, app.preparam_steps_idx_field};
        
        %Get param selected for new job
        idx_params = find(this_ProcessParams.paramset_desc == app.ProcessingParamsDropDown.Value,1,'first');
        new_record_params.(app.params_idx_field) = this_ProcessParams{idx_params, app.params_idx_field};
    
        insert(app.job_part_parms_table.electrophysiology.table_class, new_record_params);
    
    end
    conn.commitTransaction;
    committed = true;

    fillJobTable(app);
    fillRecordingSubject(app);
    fillRecordingUser(app);
    app.TabGroup.SelectedTab = app.ManageProcessingJobsTab;
    
    uiconfirm(app.UIFigure,['Job was registered successfully with id: ' num2str(new_job_id.job_id)], ...
    'Job Creation Success', ...
    'Options',{'OK'}, ...
    'Icon','success');

     updateBusyLabel(app, true);

catch err
    if committed
        % The job is registered; only updating the GUI failed. The button stays
        % off, as on success: a retry would create a second job.
        updateBusyLabel(app, true);
        uiconfirm(app.UIFigure, ['Job was registered with id ' ...
            num2str(new_job_id.job_id) ...
            ', but updating the GUI afterwards failed: ' err.message], ...
            '', ...
            'Options',{'OK'}, ...
            'Icon','warning');
        return
    end
    if exist('conn', 'var')
        err = cancelOpenTransaction(conn, err);
    end
    notifySlackJobFailure('Job creation', struct( ...
        'system', app.Configuration.System, ...
        'source_job_id', app.jobid_to_copy.job_id, ...
        'recording_modality', modality), err);
    uiconfirm(app.UIFigure,['Job was not created: ' err.message], ...
    '', ...
    'Options',{'OK'}, ...
    'Icon','error');
    event.Source.Enable = 'on';
    updateBusyLabel(app, true);
    %error(err.message);
end


