namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Manufacturing.StandardCost;
using Microsoft.Inventory.Journal;

/// <summary>Injects a native standard-cost failure after an earlier worksheet item was updated.</summary>
codeunit 96983 "Std. Cost Failure Test ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    var
        FailItemNo: Code[20];
        PlaceholderId: Guid;

    /// <summary>Names the second item whose native update must fail.</summary>
    procedure SetFailItem(ItemNo: Code[20])
    begin
        FailItemNo := ItemNo;
    end;

    /// <summary>Selects an optional placeholder whose deletion must precede the injected failure.</summary>
    procedure SetPlaceholder(SystemId: Guid)
    begin
        PlaceholderId := SystemId;
    end;

    [EventSubscriber(ObjectType::Report, Report::"Implement Standard Cost Change", OnBeforeUpdateItem, '', false, false)]
    local procedure FailSelectedItem(var StandardCostWorksheet: Record "Standard Cost Worksheet"; PostingDate: Date)
    var
        Line: Record "Item Journal Line";
        InjectedErr: Label 'Owned standard-cost rollback test failure.', Locked = true;
    begin
        if StandardCostWorksheet."No." = FailItemNo then begin
            if not IsNullGuid(PlaceholderId) then
                if Line.GetBySystemId(PlaceholderId) then
                    Error('Placeholder cleanup was not reached.');
            Error(InjectedErr);
        end;
    end;
}
