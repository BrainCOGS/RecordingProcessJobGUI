function obj = getSchema
%GETSCHEMA Stand-in schema package for TestLoadSchemas
%
%   The same as a U19-pipeline-matlab getSchema, except that it takes the
%   connection from djschemafixture.loginConn instead of dj.conn, and builds a
%   djschemafixture.OfflineSchema instead of a dj.Schema. The real ones talk to
%   the server, so the tests could not run without a database.
%
%   See also: TestLoadSchemas, loadSchemas, djschemafixture.loginConn,
%             djschemafixture.OfflineSchema

persistent schemaObject
if isempty(schemaObject)
    schemaObject = djschemafixture.OfflineSchema( ...
        djschemafixture.loginConn, 'djschemafixture', 'offline_db');
end
obj = schemaObject;
end
