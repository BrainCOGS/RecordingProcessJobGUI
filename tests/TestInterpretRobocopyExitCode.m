classdef TestInterpretRobocopyExitCode < matlab.unittest.TestCase
%TESTINTERPRETROBOCOPYEXITCODE Tests for interpretRobocopyExitCode
%
%   copyRecording used to treat every ROBOCOPY exit code but 1 and 3 as
%   "the move to cup failed", including 0 (an empty local directory, nothing
%   to copy). Only a complete copy may be registered, and a refusal must say why.
%
%   See also: interpretRobocopyExitCode, copyRecording, createRecording

    methods (Test)

        % --- copied ----------------------------------------------------------

        function filesCopiedIsSuccess(testCase)
            [copied, message] = interpretRobocopyExitCode(1);
            testCase.verifyTrue(copied);
            testCase.verifyEmpty(message);
        end

        function extraFilesOnCupIsSuccess(testCase)
            [copied, message] = interpretRobocopyExitCode(3);
            testCase.verifyTrue(copied);
            testCase.verifyEmpty(message);
        end

        % --- nothing copied ----------------------------------------------------

        function nothingCopiedSaysLocalDirectoryHasNoFiles(testCase)
            for code = [0 2]
                [copied, message] = interpretRobocopyExitCode(code);
                testCase.verifyFalse(copied);
                testCase.verifySubstring(message, 'No files were copied');
                testCase.verifySubstring(message, 'local directory has no files');
            end
        end

        % --- mismatches --------------------------------------------------------

        function mismatchesAreRefused(testCase)
            for code = 4:7
                [copied, message] = interpretRobocopyExitCode(code);
                testCase.verifyFalse(copied);
                testCase.verifySubstring(message, 'mismatched');
                testCase.verifySubstring(message, sprintf('exit code %d', code));
            end
        end

        % --- failures ----------------------------------------------------------

        function someCopiesFailedIsFailure(testCase)
            for code = 8:15
                [copied, message] = interpretRobocopyExitCode(code);
                testCase.verifyFalse(copied);
                testCase.verifySubstring(message, 'could not be copied');
            end
        end

        function fatalErrorIsFailure(testCase)
            for code = [16 17 19 24 31]
                [copied, message] = interpretRobocopyExitCode(code);
                testCase.verifyFalse(copied);
                testCase.verifySubstring(message, 'fatal');
            end
        end

        function invalidExitCodeIsFailure(testCase)
            % e.g. system() could not start ROBOCOPY
            for code = {-1, 1.5, NaN, [], [1 3], '1'}
                [copied, message] = interpretRobocopyExitCode(code{1});
                testCase.verifyFalse(copied);
                testCase.verifySubstring(message, 'did not run');
            end
        end

        function failureMessagesNeverSayMove(testCase)
            % createRecording says copy or move, according to the checkbox.
            for code = [0 2 4 8 16 -1]
                [~, message] = interpretRobocopyExitCode(code);
                testCase.verifyEmpty(strfind(lower(message), 'move'));
            end
        end

    end

end
