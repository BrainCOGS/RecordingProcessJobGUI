function [copied, message] = interpretRobocopyExitCode(exit_code)
%INTERPRETROBOCOPYEXITCODE Whether a ROBOCOPY run sent a recording to cup, and why not
%
%   [copied, message] = interpretRobocopyExitCode(exit_code)
%
%   ROBOCOPY's exit code is a bit field:
%       1  one or more files were copied
%       2  extra files or folders exist at the destination (not an error)
%       4  mismatched files or folders: a file on one side has the same name
%          as a folder on the other, so it was skipped
%       8  some files or folders could not be copied (retries exhausted)
%       16 fatal error: nothing was copied (bad path, no access, ...)
%
%   The recording is registered only when the copy is known to be complete:
%     - 1 or 3 (files copied, maybe with extra files on cup): copied.
%     - 0 or 2 (nothing copied): buildRobocopyCommand passes /IS /IT, so files
%       already on cup are copied again; nothing copied means the local
%       directory has no files. Registering an empty recording is refused.
%     - 4 to 7 (mismatches): the mismatched files were skipped, so the copy on
%       cup is incomplete. Refused, so the operator sorts it out and retries;
%       with /MOV only the files that were copied have left this computer.
%     - 8 and above, a negative code, or anything that is not a whole number
%       (system() could not run ROBOCOPY at all): the copy failed.
%
%   Inputs:
%       exit_code - Exit status returned by system() for the ROBOCOPY command
%
%   Outputs:
%       copied  - true if the recording can be registered
%       message - '' when copied, otherwise why not, for the operator. Says
%                 "copy" whatever delete_local was; createRecording adds whether
%                 it was a copy or a move.
%
%   See also: copyRecording, buildRobocopyCommand, createRecording

copied = false;

if ~isnumeric(exit_code) || ~isscalar(exit_code) || ~isreal(exit_code) ...
        || exit_code ~= fix(exit_code) || exit_code < 0
    message = 'ROBOCOPY did not run or returned an invalid exit code; nothing was copied.';
    return
end

if exit_code >= 16
    message = sprintf(['ROBOCOPY failed with a fatal error (exit code %d); nothing was copied. ' ...
        'Check that the local directory and cup are reachable.'], exit_code);
elseif exit_code >= 8
    message = sprintf(['Some files could not be copied to cup (ROBOCOPY exit code %d). ' ...
        'Files that were not copied are still in the local directory.'], exit_code);
elseif exit_code >= 4
    message = sprintf(['ROBOCOPY found mismatched files or folders (exit code %d): a file and ' ...
        'a folder share a name, so they were not copied and the copy on cup is incomplete.'], exit_code);
elseif bitand(exit_code, 1)
    copied = true;
    message = '';
else
    message = sprintf(['No files were copied (ROBOCOPY exit code %d): the local directory ' ...
        'has no files to copy.'], exit_code);
end

end
