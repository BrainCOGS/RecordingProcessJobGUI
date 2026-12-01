%{
# Table for TestLoadSchemas; never declared on a server
item_id : int
%}
classdef Item < dj.Manual
    % No constructor: like the U19 tables, the schema comes from
    % djschemafixture.getSchema the first time the table needs it.
end
