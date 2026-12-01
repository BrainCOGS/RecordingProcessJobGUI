classdef TestCancelOpenTransaction < matlab.unittest.TestCase
%TESTCANCELOPENTRANSACTION Regression tests for cancelOpenTransaction (#55)
%
%   The write callbacks rolled back with conn.cancelTransaction as the first
%   line of their catch block. When that ROLLBACK threw (connection dropped,
%   reconnect failed), the rest of the catch never ran: no error dialog, no
%   Slack report, the button stayed disabled and the GUI "Busy", and
%   registerSurgery left the surgery dialog open, so createRecording stayed
%   blocked in uiwait. cancelOpenTransaction never throws, and keeps the
%   original error as the one reported.
%
%   See also: cancelOpenTransaction, djconnfixture.FakeConnection

    properties (Constant)
        CALLBACKS = {'registerSurgery', 'createRecording', 'CreateNewJob', ...
            'RerunJob', 'RegisterPreParamList'}
    end

    properties
        root
    end

    methods (TestClassSetup)
        function addPaths(testCase)
            import matlab.unittest.fixtures.PathFixture
            testCase.root = fileparts(fileparts(mfilename('fullpath')));
            testCase.applyFixture(PathFixture(testCase.root));
            testCase.applyFixture(PathFixture(fullfile(testCase.root, 'modDataJoint')));
            testCase.applyFixture(PathFixture(fullfile(testCase.root, 'tests', 'fixtures')));
        end
    end

    methods (Test)

        % --- the reported bug ---------------------------------------------

        function failingRollbackDoesNotSkipTheRestOfTheCatch(testCase)
            % The pattern of every write callback's catch block.
            conn = djconnfixture.FakeConnection(true, rollbackFailure());
            handled = false;
            try
                error('recording:InsertFailed', 'Duplicate entry');
            catch err
                err = cancelOpenTransaction(conn, err);
                handled = true;   % stands for dialog, Slack, Enable, Busy
            end
            testCase.verifyTrue(handled);
            testCase.verifyEqual(conn.cancelCalls, 1);
            testCase.verifyFalse(conn.inTransaction);
            testCase.verifyEqual(err.identifier, 'recording:InsertFailed');
        end

        function failingRollbackIsMentionedAfterTheOriginalError(testCase)
            conn = djconnfixture.FakeConnection(true, rollbackFailure());
            err = cancelOpenTransaction(conn, ...
                MException('recording:InsertFailed', 'Duplicate entry'));
            testCase.verifyEqual(err.message, ...
                'Duplicate entry (rollback also failed: Lost connection to MySQL server)');
        end

        function failingRollbackKeepsBothErrorsAsCauses(testCase)
            original = caught('recording:InsertFailed', 'Duplicate entry');
            conn = djconnfixture.FakeConnection(true, rollbackFailure());
            err = cancelOpenTransaction(conn, original);
            testCase.verifyNumElements(err.cause, 2);
            testCase.verifyEqual(err.cause{1}, original);
            testCase.verifyNotEmpty(err.cause{1}.stack);
            testCase.verifyEqual(err.cause{2}.identifier, 'MySQL:Error');
        end

        function failingRollbackOfAnErrorWithoutIdentifier(testCase)
            conn = djconnfixture.FakeConnection(true, rollbackFailure());
            err = cancelOpenTransaction(conn, caught('', 'Duplicate entry'));
            testCase.verifyEmpty(err.identifier);
            testCase.verifyEqual(err.message, ...
                'Duplicate entry (rollback also failed: Lost connection to MySQL server)');
        end

        function messagesWithPercentSignsAreKeptAsIs(testCase)
            % '%s', so MException takes the messages literally, as caught
            conn = djconnfixture.FakeConnection(true, ...
                MException('MySQL:Error', '%s', 'near ''%s'' at 100%'));
            err = cancelOpenTransaction(conn, MException('a:b', '%s', 'value 50% %d'));
            testCase.verifyEqual(err.message, ...
                'value 50% %d (rollback also failed: near ''%s'' at 100%)');
        end

        % --- unchanged behaviour ------------------------------------------

        function openTransactionIsRolledBack(testCase)
            original = MException('recording:InsertFailed', 'Duplicate entry');
            conn = djconnfixture.FakeConnection(true);
            err = cancelOpenTransaction(conn, original);
            testCase.verifyEqual(conn.cancelCalls, 1);
            testCase.verifyFalse(conn.inTransaction);
            testCase.verifyEqual(err, original);
        end

        function noTransactionIsLeftAlone(testCase)
            % e.g. the error came from startTransaction or after the commit
            original = MException('recording:InsertFailed', 'Duplicate entry');
            conn = djconnfixture.FakeConnection(false, rollbackFailure());
            err = cancelOpenTransaction(conn, original);
            testCase.verifyEqual(conn.cancelCalls, 0);
            testCase.verifyEqual(err, original);
        end

        function realConnectionWithoutTransactionSendsNoQuery(testCase)
            % The offline connection would fail any query it sent.
            conn = djconnfixture.offlineSchema().conn;
            original = MException('recording:InsertFailed', 'Duplicate entry');
            err = cancelOpenTransaction(conn, original);
            testCase.verifyEqual(err, original);
            testCase.verifyFalse(conn.inTransaction);
        end

        % --- every write callback uses it ---------------------------------

        function noCallbackCancelsDirectly(testCase)
            for i = 1:numel(testCase.CALLBACKS)
                src = callbackSource(testCase, testCase.CALLBACKS{i});
                testCase.verifyEmpty(regexp(src, '\.cancelTransaction\>', 'once'), ...
                    sprintf('%s still calls cancelTransaction outside cancelOpenTransaction', ...
                    testCase.CALLBACKS{i}));
                testCase.verifyNotEmpty( ...
                    regexp(src, 'err\s*=\s*cancelOpenTransaction\(conn,\s*err\)', 'once'), ...
                    sprintf('%s does not roll back through cancelOpenTransaction', ...
                    testCase.CALLBACKS{i}));
            end
        end

    end
end


function err = rollbackFailure()
err = MException('MySQL:Error', 'Lost connection to MySQL server');
end


function err = caught(identifier, message)
% An MException as a catch block receives it, with a stack.
try
    if isempty(identifier)
        error(message);
    else
        error(identifier, message);
    end
catch err
end
end


function src = callbackSource(testCase, name)
src = fileread(fullfile(testCase.root, '@RecordingProcessJobGUI', [name '.m']));
% Ignore comments, which may name cancelTransaction.
src = regexprep(src, '%[^\n]*', '');
end
