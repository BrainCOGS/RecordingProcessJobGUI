classdef TestLoadSchemas < matlab.unittest.TestCase
%TESTLOADSCHEMAS Regression tests for loadSchemas and its call in configParams
%
%   tableConn(<table>) returns table.schema.conn, but the first time a schema
%   package is used, its U19-pipeline-matlab getSchema builds
%   dj.Schema(dj.conn, ...). If dj.conn has lost the connect_tech login by
%   then (#50), that first use fails with
%       Output argument "connObj" (and possibly others) not assigned a value
%       in the execution with "dj.conn" function.
%   configParams now builds every schema the GUI uses right after connect_tech
%   (#54).
%
%   The fixture package djschemafixture stands in for a U19 schema package.
%   Its getSchema asks djschemafixture.loginConn, which behaves like the
%   vendored dj.conn, and builds a djschemafixture.OfflineSchema, so no
%   database is needed.
%
%   See also: loadSchemas, tableConn, configParams, TestTableConn

    properties
        Root    % repo root
        Login   % the connection connect_tech leaves in dj.conn
    end

    methods (TestClassSetup)
        function addPaths(testCase)
            import matlab.unittest.fixtures.PathFixture
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            testCase.applyFixture(PathFixture(testCase.Root));
            testCase.applyFixture(PathFixture(fullfile(testCase.Root, 'modDataJoint')));
            testCase.applyFixture(PathFixture(fullfile(testCase.Root, 'tests', 'fixtures')));
        end
    end

    methods (TestMethodSetup)
        function newSessionAfterLogin(testCase)
            % No schema built yet, and connect_tech has just logged in.
            % 'clear djschemafixture.getSchema' leaves its persistent alone.
            clear getSchema
            testCase.Login = dj.Connection('offline.invalid:3306', 'nobody', '', '', 'none');
            djschemafixture.loginConn('set', testCase.Login);
            testCase.addTeardown(@() djschemafixture.loginConn('forget'));
            testCase.addTeardown(@() clear('getSchema'));
        end
    end

    methods (Test)

        % --- the reported failure -----------------------------------------

        function firstUseAfterTheLoginIsLostFails(testCase)
            % #54: tableConn cannot help when the schema is not built yet.
            import matlab.unittest.constraints.Throws
            djschemafixture.loginConn('forget');
            testCase.verifyThat(@() tableConn(djschemafixture.Item), ...
                Throws('MATLAB:unassignedOutputs'));
        end

        function loadedSchemaKeepsTheLogin(testCase)
            loadSchemas({'djschemafixture'});
            djschemafixture.loginConn('forget');
            testCase.verifySameHandle(tableConn(djschemafixture.Item), testCase.Login);
        end

        function acceptsOnePackageName(testCase)
            loadSchemas("djschemafixture");
            djschemafixture.loginConn('forget');
            testCase.verifySameHandle(tableConn(djschemafixture.Item), testCase.Login);
        end

        function unknownPackageFails(testCase)
            testCase.verifyError(@() loadSchemas({'no_such_schema_package'}), ...
                'MATLAB:UndefinedFunction');
        end

        % --- the GUI loads every schema right after the login -------------

        function configParamsLoadsSchemasRightAfterLogin(testCase)
            code = testCase.configParamsCode();
            after = regexp(code, 'connect_tech\(\);\s*(\w+)\(', 'tokens', 'once');
            testCase.assertNotEmpty(after, 'configParams no longer calls connect_tech();');
            testCase.verifyEqual(after{1}, 'loadSchemas', ...
                'loadSchemas must be the next call after connect_tech in configParams');
        end

        function everySchemaTheGuiUsesIsLoaded(testCase)
            loaded = testCase.loadedPackages();
            used = testCase.usedPackages();
            testCase.assertNotEmpty(used);
            missing = setdiff(used, loaded);
            testCase.verifyEmpty(missing, sprintf( ...
                'Add to the loadSchemas list in configParams: %s', strjoin(missing, ', ')));
        end

    end

    methods (Access = private)

        function code = configParamsCode(testCase)
            code = TestLoadSchemas.codeOf( ...
                fullfile(testCase.Root, '@RecordingProcessJobGUI', 'configParams.m'));
        end

        function packages = loadedPackages(testCase)
            call = regexp(testCase.configParamsCode(), ...
                'loadSchemas\(\{(.*?)\}\)', 'tokens', 'once');
            testCase.assertNotEmpty(call, 'configParams does not call loadSchemas({...})');
            packages = regexp(call{1}, '''(\w+)''', 'tokens');
            packages = unique(cellfun(@(c) c{1}, packages, 'UniformOutput', false));
        end

        function packages = usedPackages(testCase)
            % Every package.ClassName in the GUI code. A struct variable
            % written the same way (key.Field) is also used on its own
            % somewhere in its file, so a name used bare is skipped.
            files = [dir(fullfile(testCase.Root, '@RecordingProcessJobGUI', '*.m')); ...
                     dir(fullfile(testCase.Root, '*.m'))];
            packages = {};
            for f = files'
                code = TestLoadSchemas.codeOf(fullfile(f.folder, f.name));
                names = regexp(code, '(?<![\w.])([a-z]\w*)\.[A-Z]\w*', 'tokens');
                names = unique(cellfun(@(c) c{1}, names, 'UniformOutput', false));
                for k = 1:numel(names)
                    bare = ['(?<![\w.])' names{k} '(?!\w)(?!\s*\.)'];
                    if isempty(regexp(code, bare, 'once'))
                        packages{end+1} = names{k}; %#ok<AGROW>
                    end
                end
            end
            packages = setdiff(unique(packages), {'app', 'event', 'dj', 'matlab'});
        end

    end

    methods (Static, Access = private)

        function code = codeOf(path)
            % File text without comment lines or %{ %} blocks.
            code = fileread(path);
            % In MATLAB regexp '.' also matches newlines.
            code = regexprep(code, '^[ \t]*%\{.*?^[ \t]*%\}', '', 'lineanchors');
            code = regexprep(code, '^[ \t]*%[^\r\n]*', '', 'lineanchors');
        end

    end
end
