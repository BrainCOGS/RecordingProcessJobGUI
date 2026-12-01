function connObj = loginConn(action, conn)
%LOGINCONN Stand-in for dj.conn in TestLoadSchemas
%
%   Keeps one connection in a persistent, like dj.conn, and like the vendored
%   modDataJoint/+dj/conn.m returns without assigning its output when it holds
%   none and has no credentials to log in with.
%
%       djschemafixture.loginConn('set', conn)  % what connect_tech leaves
%       djschemafixture.loginConn('forget')     % what the rig hit (#50)
%       conn = djschemafixture.loginConn()      % what getSchema calls
%
%   See also: TestLoadSchemas, djschemafixture.getSchema

persistent CONN
if nargin >= 1
    switch action
        case 'set'
            CONN = conn;
        case 'forget'
            CONN = [];
    end
    return
end
if isempty(CONN)
    return
end
connObj = CONN;
end
