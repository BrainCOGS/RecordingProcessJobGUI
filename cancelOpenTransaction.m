function err = cancelOpenTransaction(conn, err)
%CANCELOPENTRANSACTION Roll back an open transaction from a catch block, without ever throwing
%
%   The write callbacks (registerSurgery, createRecording, CreateNewJob,
%   RerunJob, RegisterPreParamList) cancel their transaction first thing in
%   their catch block. cancelTransaction runs a ROLLBACK query, which throws
%   when the connection dropped and cannot reconnect. Called directly, that
%   skipped the rest of the catch block: the error dialog, the Slack report,
%   re-enabling the button, resetting "Busy", and in registerSurgery closing
%   the surgery dialog that addSurgeryData's uiwait blocks on.
%
%   This cancels inside its own try/catch. The original error stays the one
%   reported; when the rollback fails too, its message is appended and the
%   original error is kept as the cause, with its stack.
%
%   Inputs:
%       conn (dj.Connection) - The connection the transaction was started on
%       err  (MException)    - The error the callback caught
%
%   Outputs:
%       err (MException) - err unchanged, or, if the rollback failed, an
%                          MException with the same identifier, the message
%                          "<err.message> (rollback also failed: <message>)",
%                          and err and the rollback error as its causes
%
%   Example:
%       catch err
%           err = cancelOpenTransaction(conn, err);
%           notifySlackJobFailure('Job rerun', context, err);
%
%   See also: tableConn, createRecording, registerSurgery, CreateNewJob,
%             RerunJob, RegisterPreParamList

try
    if conn.inTransaction
        conn.cancelTransaction();
    end
catch rollback_err
    combined = MException(err.identifier, '%s (rollback also failed: %s)', ...
        err.message, rollback_err.message);
    combined = addCause(combined, err);
    err = addCause(combined, rollback_err);
end
end
