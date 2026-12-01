
function closeSurgeryFigure(app, event)
%CLOSESURGERYFIGURE Dismiss the surgery dialog without writing anything
%
%   ButtonPushed callback for the Cancel button of the surgery sub-figure. Just
%   closes app.AllSurgeryStuff.surgeryFigure; nothing is inserted, and whatever was
%   collected in app.AllSurgeryStuff (devicesStruct, numDevices) is discarded with
%   the figure - contrast registerSurgery, which inserts first and then closes.
%
%   Closing the figure is what releases the uiwait that addSurgeryData is blocked
%   on, so this is how the user returns control to createRecording. The dialog's
%   outcome stays 'closed', so createRecording asks (confirmRecordingWithoutSurgery)
%   whether to register the recording without a surgery before any file is moved.
%
%   Inputs:
%       app (RecordingProcessJobGUI) - The GUI application object
%       event                        - ButtonPushed event; unused
%
%   Outputs:
%       None - Closes app.AllSurgeryStuff.surgeryFigure and releases the uiwait in
%              addSurgeryData
%
%   See also: addSurgeryData, registerSurgery, createComponentsSurgeryFigure
close(app.AllSurgeryStuff.surgeryFigure)

end


