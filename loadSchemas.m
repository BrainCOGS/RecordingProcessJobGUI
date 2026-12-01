function loadSchemas(packages)
%LOADSCHEMAS Build each schema now, while dj.conn still holds the login
%
%   Call this right after connect_tech, with every schema package the GUI uses.
%
%   A U19-pipeline-matlab schema package builds its dj.Schema the first time
%   one of its tables is used, as dj.Schema(dj.conn, ...) in its getSchema,
%   and keeps it, with its dj.Connection, in a persistent. connect_tech logs in
%   through dj.conn but never stores the credentials in dj.config. So once the
%   dj.conn MATLAB resolves holds no saved connection (its persistent cleared,
%   or a second DataJoint copy on the path), it cannot open a new one, and the
%   first use of a schema after that fails with 'Output argument "connObj" ...
%   not assigned' (#50, #54). Building every schema right after the login
%   gives each one the login's connection. Its tables, and tableConn, then use
%   that connection and never go back to dj.conn.
%
%   This covers dj.conn losing the login on its own: its persistent cleared
%   with 'clear conn', or a second +dj/conn.m first on the path. 'clear
%   functions' or 'clear all' also wipes the getSchema persistents, so the
%   next use of a table rebuilds its schema through dj.conn; for the write
%   callbacks tableConn covers that by logging in again with connect_tech.
%
%   A package that fails to load gives a warning naming it, and the rest still
%   load, so one schema (say pipeline_imaging_element on an ephys rig) cannot
%   stop the GUI from opening. That schema then loads on its first use, as
%   before.
%
%   Building a dj.Schema loads its table list from the server. That is work
%   the first use of the schema did anyway; it now happens at startup.
%
%   Inputs:
%       packages (cellstr or string) - Schema package names, e.g.
%                                      {'recording', 'action'}
%
%   Outputs:
%       None - Each <package>.getSchema keeps its schema in its persistent
%
%   Example:
%       connect_tech();
%       loadSchemas({'action', 'recording', 'recording_process'});
%
%   See also: configParams, tableConn, connect_tech

arguments
    packages {mustBeText}
end

packages = cellstr(packages);
for i = 1:numel(packages)
    try
        feval([packages{i} '.getSchema']);
    catch err
        warning('loadSchemas:NotLoaded', 'Schema %s not loaded at startup: %s', ...
            packages{i}, err.message);
    end
end
end
