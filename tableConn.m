function conn = tableConn(table, loginFcn)
%TABLECONN The dj.Connection a DataJoint table sends its queries through
%
%   Use this, not dj.conn(), to get the connection for a transaction or a raw
%   query. dj.conn() goes through the persistent connection saved in whichever
%   +dj/conn.m MATLAB resolves at that moment. connect_tech hands its
%   credentials straight to dj.conn and never stores them in dj.config, so when
%   that copy has nothing saved (a second DataJoint on the path, such as the
%   DataJoint Add-On the rig startup loads, or its persistent cleared) the
%   vendored dj.conn returns without assigning an output and the GUI crashed
%   with 'Output argument "connObj" ... not assigned'. The tables kept working,
%   because each schema (U19-pipeline-matlab getSchema) holds the connection it
%   was built with.
%
%   Taking the connection from the table also makes the transaction land on
%   the same connection the inserts go through. A different dj.Connection
%   object would start and cancel a transaction that the inserts never join.
%
%   The first use of a schema in a session still goes through dj.conn, because
%   U19 getSchema builds dj.Schema(dj.conn, ...). configParams therefore builds
%   every schema the GUI uses with loadSchemas right after connect_tech, while
%   dj.conn still holds the login.
%
%   If the schema is not built and dj.conn has lost the login anyway (for
%   example 'clear functions' wiped both), tableConn logs in again with
%   connect_tech once and retries, so a write callback does not fail with
%   'Output argument "connObj" ... not assigned'. Any other error is rethrown.
%
%   Inputs:
%       table (dj.internal.Table) - A table object, e.g. recording.Recording
%       loginFcn (function handle, optional) - Logs in again when dj.conn has
%                               lost the login. Default @connect_tech; tests
%                               pass a stand-in.
%
%   Outputs:
%       conn (dj.Connection) - The connection of the table's schema
%
%   Example:
%       conn = tableConn(recording.Recording);
%       conn.startTransaction();
%
%   See also: loadSchemas, createRecording, registerSurgery, CreateNewJob,
%             RerunJob, RegisterPreParamList, getParamsFromMatlab,
%             fetch_table_except

if ~isa(table, 'dj.internal.Table')
    error('tableConn:NotATable', ...
        'tableConn needs a DataJoint table object, not a %s', class(table));
end
if nargin < 2
    loginFcn = @connect_tech;
end
try
    conn = table.schema.conn;
catch err
    % The vendored dj.conn returns no output when it holds no login.
    if ~strcmp(err.identifier, 'MATLAB:unassignedOutputs')
        rethrow(err);
    end
    loginFcn();
    conn = table.schema.conn;
end
end
