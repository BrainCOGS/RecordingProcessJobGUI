classdef TestLoadSchemas < matlab.unittest.TestCase
%TESTLOADSCHEMAS Regression tests for loadSchemas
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
        Login   % the connection connect_tech leaves in dj.conn
    end

    methods (TestClassSetup)
        function addPaths(testCase)
            import matlab.unittest.fixtures.PathFixture
            root = fileparts(fileparts(mfilename('fullpath')));
            testCase.applyFixture(PathFixture(root));
            testCase.applyFixture(PathFixture(fullfile(root, 'modDataJoint')));
            testCase.applyFixture(PathFixture(fullfile(root, 'tests', 'fixtures')));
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

    end
end
