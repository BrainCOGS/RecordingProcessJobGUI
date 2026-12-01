classdef TestRecordingWithoutSurgery < matlab.unittest.TestCase
%TESTRECORDINGWITHOUTSURGERY Regression tests for issue #56
%
%   With "Add surgery & insertion device if missing ?" checked, a failed
%   surgery insert, or a surgery dialog closed without registering, still let
%   createRecording move the files to cup (ROBOCOPY /MOV, local copies deleted)
%   and register the recording without a surgery. The failed insert was not
%   reported to Slack either. Now registerSurgery reports it, and
%   createRecording asks the operator (confirmRecordingWithoutSurgery) before
%   any file is moved. No DB or GUI needed: the prompt is a stub.
%
%   See also: confirmRecordingWithoutSurgery, createRecording, addSurgeryData,
%             registerSurgery

    properties (Constant)
        Subject = 'jk8386_jknpx11'
        ProceedOption = 'Register without surgery'
    end

    methods (TestClassSetup)
        function addPaths(testCase)
            import matlab.unittest.fixtures.PathFixture
            testCase.applyFixture(PathFixture(TestRecordingWithoutSurgery.repoRoot()));
        end
    end

    methods (Test)

        % --- when to ask ----------------------------------------------------

        function registeredSurgeryDoesNotAsk(testCase)
            calls = containers.Map('KeyType', 'double', 'ValueType', 'any');
            proceed = confirmRecordingWithoutSurgery(testCase.Subject, 'registered', ...
                @(varargin) recordAndAnswer(calls, 'Cancel', varargin{:}));
            testCase.verifyTrue(proceed);
            testCase.verifyEqual(double(calls.Count), 0);
        end

        function failedSurgeryAsks(testCase)
            calls = containers.Map('KeyType', 'double', 'ValueType', 'any');
            confirmRecordingWithoutSurgery(testCase.Subject, 'failed', ...
                @(varargin) recordAndAnswer(calls, 'Cancel', varargin{:}));
            testCase.verifyEqual(double(calls.Count), 1);
            args = calls(1);
            msg = args{1};
            testCase.verifySubstring(msg, testCase.Subject);
            testCase.verifySubstring(msg, 'could not be registered');
            testCase.verifySubstring(msg, 'Slack');
        end

        function closedDialogAsks(testCase)
            calls = containers.Map('KeyType', 'double', 'ValueType', 'any');
            confirmRecordingWithoutSurgery(testCase.Subject, 'closed', ...
                @(varargin) recordAndAnswer(calls, 'Cancel', varargin{:}));
            testCase.verifyEqual(double(calls.Count), 1);
            args = calls(1);
            msg = args{1};
            testCase.verifySubstring(msg, testCase.Subject);
            testCase.verifySubstring(msg, 'dialog was closed');
        end

        function promptSaysNothingIsMovedYet(testCase)
            calls = containers.Map('KeyType', 'double', 'ValueType', 'any');
            confirmRecordingWithoutSurgery(testCase.Subject, 'closed', ...
                @(varargin) recordAndAnswer(calls, 'Cancel', varargin{:}));
            args = calls(1);
            msg = args{1};
            testCase.verifySubstring(msg, 'moved to cup');
            testCase.verifySubstring(msg, 'nothing is moved or registered');
        end

        function cancelIsTheSafeDefault(testCase)
            % Cancel is offered, and is what closing the prompt returns.
            calls = containers.Map('KeyType', 'double', 'ValueType', 'any');
            confirmRecordingWithoutSurgery(testCase.Subject, 'failed', ...
                @(varargin) recordAndAnswer(calls, 'Cancel', varargin{:}));
            args = calls(1);
            [options, cancel_option] = args{3:4};
            testCase.verifyEqual(options, {testCase.ProceedOption, 'Cancel'});
            testCase.verifyEqual(cancel_option, 'Cancel');
        end

        % --- the answer -----------------------------------------------------

        function cancelStopsBeforeTheMove(testCase)
            for outcome = {'failed', 'closed'}
                proceed = confirmRecordingWithoutSurgery(testCase.Subject, outcome{1}, ...
                    @(~, ~, ~, ~) 'Cancel');
                testCase.verifyFalse(proceed, outcome{1});
            end
        end

        function closingThePromptStops(testCase)
            % uiconfirm returns CancelOption when the prompt is closed.
            proceed = confirmRecordingWithoutSurgery(testCase.Subject, 'closed', ...
                @(~, ~, ~, cancel_option) cancel_option);
            testCase.verifyFalse(proceed);
        end

        function proceedRegistersWithoutSurgery(testCase)
            for outcome = {'failed', 'closed'}
                proceed = confirmRecordingWithoutSurgery(testCase.Subject, outcome{1}, ...
                    @(~, ~, options, ~) options{1});
                testCase.verifyTrue(proceed, outcome{1});
            end
        end

        function stringAnswerIsAccepted(testCase)
            proceed = confirmRecordingWithoutSurgery(testCase.Subject, 'closed', ...
                @(~, ~, ~, ~) string(testCase.ProceedOption));
            testCase.verifyTrue(proceed);
        end

        function unexpectedAnswerStops(testCase)
            answers = {'', [], {}, 'OK', 'register without surgery', ...
                {testCase.ProceedOption}, ["a" "b"]};
            for i = 1:numel(answers)
                answer = answers{i};
                proceed = confirmRecordingWithoutSurgery(testCase.Subject, 'closed', ...
                    @(~, ~, ~, ~) answer);
                testCase.verifyFalse(proceed, sprintf('answer %d', i));
            end
        end

        % --- inputs ---------------------------------------------------------

        function stringInputsAreAccepted(testCase)
            proceed = confirmRecordingWithoutSurgery(string(testCase.Subject), "registered", ...
                @(~, ~, ~, ~) error('should not ask'));
            testCase.verifyTrue(proceed);
            calls = containers.Map('KeyType', 'double', 'ValueType', 'any');
            confirmRecordingWithoutSurgery(string(testCase.Subject), "closed", ...
                @(varargin) recordAndAnswer(calls, 'Cancel', varargin{:}));
            args = calls(1);
            testCase.verifySubstring(args{1}, testCase.Subject);
        end

        function unknownOutcomeIsAnError(testCase)
            % Fails safe: createRecording's preparation catch stops before the move.
            for outcome = {'', 'cancelled', 'Registered'}
                testCase.verifyError(@() confirmRecordingWithoutSurgery( ...
                    testCase.Subject, outcome{1}, @(~, ~, ~, ~) 'Cancel'), ...
                    'confirmRecordingWithoutSurgery:UnknownOutcome');
            end
        end

        % --- wiring in the GUI ------------------------------------------------

        function createRecordingAsksBeforeMovingFiles(testCase)
            code = TestRecordingWithoutSurgery.codeOf('createRecording.m');
            ask = regexp(code, 'confirmRecordingWithoutSurgery\(', 'once');
            move = regexp(code, 'copyRecording\(', 'once');
            testCase.assertNotEmpty(ask, 'createRecording never asks');
            testCase.assertNotEmpty(move);
            testCase.verifyLessThan(ask, move);
            testCase.verifySubstring(code, '= addSurgeryData(');
        end

        function failedSurgeryInsertIsReportedToSlack(testCase)
            code = TestRecordingWithoutSurgery.codeOf('registerSurgery.m');
            catch_at = regexp(code, '\ncatch\s', 'once');
            testCase.assertNotEmpty(catch_at);
            catch_block = code(catch_at:end);
            testCase.verifySubstring(catch_block, 'notifySlackJobFailure(');
            testCase.verifySubstring(catch_block, 'outcome = ''failed''');
        end

        function surgeryDialogStartsAsClosed(testCase)
            % Cancel and the window's close button set nothing themselves.
            code = TestRecordingWithoutSurgery.codeOf('createComponentsSurgeryFigure.m');
            testCase.verifySubstring(code, 'app.AllSurgeryStuff.outcome = ''closed''');
        end

    end

    methods (Static)
        function root = repoRoot()
            root = fileparts(fileparts(mfilename('fullpath')));
        end

        function code = codeOf(method_file)
            % The method's source without comment lines.
            lines = readlines(fullfile(TestRecordingWithoutSurgery.repoRoot(), ...
                '@RecordingProcessJobGUI', method_file));
            lines = lines(~startsWith(strtrim(lines), '%'));
            code = char(strjoin(lines, newline));
        end
    end
end


function answer = recordAndAnswer(calls, answer, varargin)
% Stand-in for uiconfirm: remembers its arguments, then answers.
calls(double(calls.Count) + 1) = varargin; %#ok<NASGU> containers.Map is a handle
end
