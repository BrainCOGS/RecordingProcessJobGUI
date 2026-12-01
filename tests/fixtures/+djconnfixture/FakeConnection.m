classdef FakeConnection < handle
%FAKECONNECTION Stand-in dj.Connection for TestCancelOpenTransaction
%
%   Has the inTransaction flag and cancelTransaction of a dj.Connection, and
%   never touches a server. With rollbackError set, cancelTransaction throws
%   it, the way dj.Connection/cancelTransaction does when its ROLLBACK query
%   fails on a dropped connection.
%
%   See also: TestCancelOpenTransaction, cancelOpenTransaction

    properties
        inTransaction = false
        rollbackError = []   % MException that cancelTransaction throws, or []
        cancelCalls = 0
    end

    methods
        function self = FakeConnection(inTransaction, rollbackError)
            if nargin >= 1
                self.inTransaction = inTransaction;
            end
            if nargin >= 2
                self.rollbackError = rollbackError;
            end
        end

        function cancelTransaction(self)
            % Same order as dj.Connection: the flag drops before ROLLBACK runs.
            self.cancelCalls = self.cancelCalls + 1;
            self.inTransaction = false;
            if ~isempty(self.rollbackError)
                throw(self.rollbackError);
            end
        end
    end
end
