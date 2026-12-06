namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Counting.Journal;
using Microsoft.Inventory.Journal;

/// <summary>Injects a native calculation failure only after the selected placeholder has been removed.</summary>
codeunit 97905 "Inv Calc Failure Test ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    var
        PlaceholderId: Guid;
        Reached: Boolean;

    /// <summary>Selects the placeholder whose absence proves the failure occurs after cleanup.</summary>
    procedure SetPlaceholder(SystemId: Guid)
    begin
        PlaceholderId := SystemId;
    end;

    /// <summary>Reports whether the native line-generation callback was reached.</summary>
    procedure WasReached(): Boolean
    begin
        exit(Reached);
    end;

    [EventSubscriber(ObjectType::Report, Report::"Calculate Inventory", OnInsertItemJnlLineOnBeforeValidateItemNo, '', false, false)]
    local procedure FailDuringGeneration(var ItemJournalLine: Record "Item Journal Line")
    var
        Placeholder: Record "Item Journal Line";
    begin
        if Placeholder.GetBySystemId(PlaceholderId) then
            Error('Placeholder cleanup was not reached.');
        Reached := true;
        Error('Owned calculation failure after placeholder cleanup.');
    end;
}
