function [status, message] = copyRecording(app, bucket_rel_recording_directory, local_directory, recording_modality, delete_local)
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
%   Whether the copy succeeded is decided by interpretRobocopyExitCode: only
%   exit codes 1 and 3 (files copied) count. An empty local directory (0 or 2),
%   mismatched files (4-7) and failed copies (8 and above) return -1 with a
%   message saying which, for createRecording to show.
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
%       status  - 1 if files were copied, 3 if files were copied and the
%                 destination also contained extra files, or -1 when the
%                 recording must not be registered.
%       message - '' on success, otherwise why the copy did not succeed
%                 (see interpretRobocopyExitCode)
%
%   Dependencies:
%       - ROBOCOPY (Windows), buildRobocopyCommand, interpretRobocopyExitCode
%       - app.RootDirectories, populated from the modality configuration
%
%   See also: createRecording, buildRobocopyCommand, interpretRobocopyExitCode,
%             spec_fullfile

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

[copied, message] = interpretRobocopyExitCode(status);
if ~copied
    status = -1;
end



end

