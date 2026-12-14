classdef TestBuildRobocopyCommand < matlab.unittest.TestCase
%TESTBUILDROBOCOPYCOMMAND Tests for buildRobocopyCommand
%
%   The Add Recording tab lets the operator choose whether local files are
%   deleted after they are copied to cup. Only the delete choice may add /MOV.
%
%   See also: buildRobocopyCommand, copyRecording

    methods (Test)

        function deleteLocalMovesFiles(testCase)
            command = buildRobocopyCommand('C:\SGL_DATA\rec_g0', '\\cup\braininit\rec_g0', true);
            testCase.verifyEqual(command, ...
                'ROBOCOPY "C:\SGL_DATA\rec_g0" "\\cup\braininit\rec_g0" /E /MOV /IS /IT');
        end

        function keepLocalOnlyCopies(testCase)
            command = buildRobocopyCommand('C:\SGL_DATA\rec_g0', '\\cup\braininit\rec_g0', false);
            testCase.verifyEqual(command, ...
                'ROBOCOPY "C:\SGL_DATA\rec_g0" "\\cup\braininit\rec_g0" /E /IS /IT');
            testCase.verifyEmpty(strfind(command, '/MOV'));
            testCase.verifyEmpty(strfind(command, '/MOVE'));
        end

        function pathsWithSpacesStayQuoted(testCase)
            command = buildRobocopyCommand('C:\My Data\rec g0', 'Z:\Raw data\rec g0', false);
            testCase.verifySubstring(command, '"C:\My Data\rec g0" "Z:\Raw data\rec g0"');
        end

        function checkboxLogicalIsAccepted(testCase)
            % uicheckbox.Value is a logical; 0/1 doubles must behave the same.
            testCase.verifyEqual(buildRobocopyCommand('a', 'b', 1), buildRobocopyCommand('a', 'b', true));
            testCase.verifyEqual(buildRobocopyCommand('a', 'b', 0), buildRobocopyCommand('a', 'b', false));
        end

    end
end
