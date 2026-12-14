function status = copyRecording(app, bucket_rel_recording_directory, local_directory, recording_modality, delete_local)
%COPYRECORDING Copy (or move) recording files from the local machine to cup
%
%   Copies the raw data onto the lab's network storage before the
%   recording is registered, which is why createRecording can skip straight to
%   status_recording_id = 2. The destination root is looked up per modality in
%   app.RootDirectories.(recording_modality) and joined with the cup-relative
%   recording_directory built by createRecording; the folder is created if it does
%   not exist. The ROBOCOPY command comes from buildRobocopyCommand: /E includes
%   empty subdirectories, and only when delete_local is true does /MOV remove
%   each source file after it is copied. Windows only.
%
%   Inputs:
%       app (RecordingProcessJobGUI)      - The GUI application object
%       bucket_rel_recording_directory    - Cup-relative destination path, with the
%                                           platform's separators
%       local_directory                   - Full path of the local source directory
%       recording_modality                - 'electrophysiology' or 'imaging'; keys
%                                           into app.RootDirectories
%       delete_local                      - true to delete the local files after
%                                           copying them (optional, default true,
%                                           the behavior before this option existed)
%
%   Outputs:
%       status - 1 if files were copied, 3 if files were copied and the
%                destination also contained extra files, or -1 on failure.
%
%   Dependencies:
%       - ROBOCOPY (Windows), buildRobocopyCommand
%       - app.RootDirectories, populated from the modality configuration
%
%   See also: createRecording, buildRobocopyCommand, spec_fullfile

this_root_directory = app.RootDirectories.(recording_modality);

full_recording_dir = fullfile(this_root_directory, bucket_rel_recording_directory);

if ~isfolder(full_recording_dir)
    mkdir(full_recording_dir);
end

if nargin < 5
    delete_local = true;
end

copy_command = buildRobocopyCommand(local_directory, full_recording_dir, delete_local);

[status, ~] = system(copy_command);

if status ~= 1 && status ~= 3
    status = -1;
end



end

