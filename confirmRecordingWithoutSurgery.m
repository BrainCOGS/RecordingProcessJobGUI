function proceed = confirmRecordingWithoutSurgery(subject_fullname, outcome, askFcn, error_message)
%CONFIRMRECORDINGWITHOUTSURGERY Ask whether to register a recording whose surgery is missing
%
%   With "Add surgery & insertion device if missing ?" checked, createRecording
%   opens the surgery dialog (addSurgeryData) for a subject with no
%   action.Surgery row. It used to carry on whatever happened there: a failed
%   surgery insert, or a dialog closed without registering, still moved the
%   files to cup (ROBOCOPY /MOV, local copies deleted) and registered the
%   recording without a surgery. Whether a missing surgery should block the
%   recording is not decided, so the operator decides here, before any file is
%   copied (or moved, see app.DeleteLocalDataCheckBox).
%
%   Kept free of the GUI and the DB so it can be tested; createRecording passes
%   a uiconfirm as askFcn.
%
%   Inputs:
%       subject_fullname (char/string) - The recording's subject
%       outcome (char/string) - How the surgery dialog ended (addSurgeryData):
%                               'registered' - the surgery was inserted
%                               'failed'     - the insert failed (registerSurgery
%                                              reported it to Slack)
%                               'closed'     - closed without registering
%       askFcn (function handle) - selection = askFcn(message, title, options,
%                               cancel_option). Shows message and returns the
%                               option chosen; closing the prompt must return
%                               cancel_option. Not called when the surgery was
%                               registered.
%       error_message (char/string, optional) - Why the insert failed, shown
%                               in the prompt for 'failed'. registerSurgery keeps
%                               it in app.AllSurgeryStuff.error_message rather than
%                               showing its own dialog, because a uiconfirm that
%                               does not wait would be covered by this prompt.
%
%   Outputs:
%       proceed (logical) - true to register the recording without a surgery
%                           (or when the surgery was registered), false to
%                           stop before the files are copied
%
%   Example:
%       proceed = confirmRecordingWithoutSurgery('jk8386_jknpx11', 'closed', ...
%           @(msg, title, opts, cancel) uiconfirm(fig, msg, title, ...
%               'Options', opts, 'DefaultOption', cancel, ...
%               'CancelOption', cancel, 'Icon', 'warning'));
%
%   See also: createRecording, addSurgeryData, registerSurgery

if nargin < 4
    error_message = '';
end

PROCEED_OPTION = 'Register without surgery';
CANCEL_OPTION = 'Cancel';

outcome = char(outcome);
subject_fullname = char(subject_fullname);
error_message = char(error_message);

switch outcome
    case 'registered'
        proceed = true;
        return
    case 'failed'
        why = sprintf('The surgery for %s could not be registered (reported to Slack).', ...
            subject_fullname);
        if ~isempty(error_message)
            why = sprintf('%s\n\nError: %s', why, error_message);
        end
    case 'closed'
        why = sprintf(['No surgery was registered for %s: ' ...
            'the surgery dialog was closed.'], subject_fullname);
    otherwise
        error('confirmRecordingWithoutSurgery:UnknownOutcome', ...
            'Unknown surgery dialog outcome "%s"', outcome);
end

message = sprintf(['%s\n\nRegister the recording without a surgery? ' ...
    'Its files are then copied to cup.\n\n' ...
    '%s stops here; nothing is copied or registered.'], why, CANCEL_OPTION);

selection = askFcn(message, 'Surgery not registered', ...
    {PROCEED_OPTION, CANCEL_OPTION}, CANCEL_OPTION);

% Anything but an explicit yes stops before the files are copied.
proceed = (ischar(selection) || (isstring(selection) && isscalar(selection))) ...
    && strcmp(selection, PROCEED_OPTION);

end
