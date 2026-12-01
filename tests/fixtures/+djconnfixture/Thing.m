%{
# Table for TestTableConn; never declared on a server
thing_id : int
%}
classdef Thing < dj.Manual
    methods
        function self = Thing()
            % Set the schema directly instead of through getSchema, which
            % would build a real dj.Schema and query the server.
            self.schema = djconnfixture.offlineSchema();
        end
    end
end
