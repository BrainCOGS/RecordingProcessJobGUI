function conn = tableConn(table)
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
%   Limitation: the first use of a schema in a session still goes through
%   dj.conn, because U19 getSchema builds dj.Schema(dj.conn, ...). recording
%   and recording_process load in startupFcn, and action in createRecording
%   just before the surgery dialog. The paramset tables only load in MATLAB
%   when the params come from getParamsFromMatlab rather than Python, so
%   RegisterPreParamList can still hit this.
%
%   Inputs:
%       table (dj.internal.Table) - A table object, e.g. recording.Recording
%
%   Outputs:
%       conn (dj.Connection) - The connection of the table's schema
%
%   Example:
%       conn = tableConn(recording.Recording);
%       conn.startTransaction();
%
%   See also: createRecording, registerSurgery, CreateNewJob, RerunJob,
%             RegisterPreParamList, getParamsFromMatlab, fetch_table_except

if ~isa(table, 'dj.internal.Table')
    error('tableConn:NotATable', ...
        'tableConn needs a DataJoint table object, not a %s', class(table));
end
conn = table.schema.conn;
end
