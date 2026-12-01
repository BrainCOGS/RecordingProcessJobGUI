classdef TestTableConn < matlab.unittest.TestCase
%TESTTABLECONN Regression tests for tableConn
%
%   Registering a recording with "Add surgery & insertion device if missing ?"
%   checked died with
%       Output argument "connObj" (and possibly others) not assigned a value in
%       the execution with "dj.conn" function.
%       Error in RecordingProcessJobGUI/registerSurgery (line 71)
%       Error in RecordingProcessJobGUI/createRecording (line 191)
%   connect_tech hands its credentials straight to dj.conn and never stores
%   them in dj.config. Once the dj.conn that MATLAB resolves holds no saved
%   connection (a second DataJoint copy on the path, or its persistent
%   cleared), dj.conn() has nothing to log in with, and the vendored copy
%   returns without assigning its output. The tables kept working, since each
%   schema holds its own connection. The GUI now takes the connection from the
%   table it writes to.
%
%   See also: tableConn, createRecording, registerSurgery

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
        function forgetSavedConnection(~)
            % What the rig hit: dj.conn holds no connection of its own.
            clear conn
        end
    end

    methods (Test)

        % --- the reported crash -------------------------------------------

        function djConnCannotReconnectOnItsOwn(testCase)
            % connect_tech leaves dj.config without a user, so dj.conn() with
            % no saved connection fails exactly as reported.
            import matlab.unittest.constraints.Throws
            testCase.assumeEmpty(dj.config('databaseUser'));
            % conn = dj.conn(), as the GUI called it, asks for one output.
            testCase.verifyThat(@() dj.conn(), ...
                Throws('MATLAB:unassignedOutputs', 'WhenNargoutIs', 1));
        end

        function connectionComesFromTheTablesSchema(testCase)
            conn = tableConn(djconnfixture.Thing);
            testCase.verifyClass(conn, 'dj.Connection');
            testCase.verifySameHandle(conn, djconnfixture.offlineSchema().conn);
        end

        function sameConnectionForEveryTableOfASchema(testCase)
            % A transaction must be on the connection the inserts go through.
            testCase.verifySameHandle( ...
                tableConn(djconnfixture.Thing), tableConn(djconnfixture.Thing));
        end

        function nonTableIsRejected(testCase)
            testCase.verifyError(@() tableConn([]), 'tableConn:NotATable');
            testCase.verifyError(@() tableConn('djconnfixture.Thing'), 'tableConn:NotATable');
            testCase.verifyError(@() tableConn(struct('schema', 1)), 'tableConn:NotATable');
        end

    end
end
