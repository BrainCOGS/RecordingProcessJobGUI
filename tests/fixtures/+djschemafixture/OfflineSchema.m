classdef OfflineSchema < dj.Schema
%OFFLINESCHEMA A dj.Schema that never loads its table list
%
%   A real dj.Schema loads its table list from the server while it is built,
%   so TestLoadSchemas could not run without a database. This one keeps the
%   list empty and otherwise is a dj.Schema with its own connection.
%
%   See also: djschemafixture.getSchema, TestLoadSchemas

    methods
        function reload(~, varargin)
            % No server to load the table list from
        end
    end
end
