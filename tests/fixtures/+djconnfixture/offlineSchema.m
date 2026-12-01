function schema = offlineSchema
%OFFLINESCHEMA Stand-in schema for TestTableConn
%
%   Holds one dj.Connection, like the persistent dj.Schema of a U19-pipeline-matlab
%   getSchema, except that the connection is never opened. A real dj.Schema
%   queries the server as soon as it is built, so the tests could not run
%   without a database.
%
%   See also: TestTableConn, tableConn, djconnfixture.Thing

persistent schemaObject
if isempty(schemaObject)
    schemaObject = struct('conn', ...
        dj.Connection('offline.invalid:3306', 'nobody', '', '', 'none'));
end
schema = schemaObject;
end
