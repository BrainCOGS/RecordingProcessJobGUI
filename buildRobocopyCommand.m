function command = buildRobocopyCommand(local_directory, destination_directory, delete_local)
%BUILDROBOCOPYCOMMAND The ROBOCOPY command that sends a recording to cup
%
%   command = buildRobocopyCommand(local_directory, destination_directory, delete_local)
%
%   /E copies subdirectories, empty ones included. /IS /IT also copy files that
%   already exist on cup unchanged (or differ only in attributes), so a retry
%   after a failed registration copies them again instead of skipping them.
%
%   When delete_local is true, /MOV deletes each local file once it has been
%   copied (the folders stay). When false, the local files are left in place.
%
%   Inputs:
%       local_directory        - Full path of the local source directory
%       destination_directory  - Full path of the destination on cup
%       delete_local           - true to delete local files after copying them
%
%   Outputs:
%       command - char vector, to be passed to system()
%
%   See also: copyRecording, createRecording

if delete_local
    options = '/E /MOV /IS /IT';
else
    options = '/E /IS /IT';
end

command = sprintf('ROBOCOPY "%s" "%s" %s', local_directory, destination_directory, options);

end
