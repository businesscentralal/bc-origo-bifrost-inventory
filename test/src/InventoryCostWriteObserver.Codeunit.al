namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Transfer;
using Microsoft.Assembly.Document;
using Microsoft.Assembly.History;
using Microsoft.Assembly.Posting;

/// <summary>Observes actual Item validation and injects one native subscriber failure only for an explicitly selected owned test item.</summary>
codeunit 96938 "Inventory Cost Write Observer"
{
    EventSubscriberInstance = Manual;

    var
        TargetShipmentNo: Code[20];
        TargetAssemblyNo: Code[20];
        TargetAssemblyOrderNo: Code[20];
        TargetFinalizedOrderNo: Code[20];
        CommitBeforeFailure: Boolean;
        UndoLineCount: Integer;
        TargetItemNo: Code[20];
        FailValidation: Boolean;
        UnitCostCount: Integer;
        DirectCostCount: Integer;

    /// <summary>Injects a posting failure after native output writes for the selected owned assembly order.</summary>
    procedure SetAssemblyPostFailure(OrderNo: Code[20])
    begin
        TargetAssemblyOrderNo := OrderNo;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Assembly-Post", OnAfterPostedAssemblyHeaderModify, '', false, false)]
    local procedure FailAfterAssemblyOutput(var PostedAssemblyHeader: Record "Posted Assembly Header"; AssemblyHeader: Record "Assembly Header"; ItemLedgEntryNo: Integer)
    begin
        if (TargetAssemblyOrderNo <> '') and (AssemblyHeader."No." = TargetAssemblyOrderNo) then
            Error('Owned assembly posting failure after output.');
    end;

    /// <summary>Injects a failure at the end of native posting, after the entries are written and the finished order is deleted.</summary>
    /// <param name="OrderNo">Owned assembly order.</param>
    /// <param name="TryCommit">Commits first, like a subscriber in another app can do.</param>
    procedure SetAssemblyFinalizeFailure(OrderNo: Code[20]; TryCommit: Boolean)
    begin
        TargetFinalizedOrderNo := OrderNo;
        CommitBeforeFailure := TryCommit;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Assembly-Post", OnAfterFinalizePost, '', false, false)]
    local procedure FailAfterAssemblyFinalize(var AssemblyHeader: Record "Assembly Header")
    begin
        if (TargetFinalizedOrderNo = '') or (AssemblyHeader."No." <> TargetFinalizedOrderNo) then
            exit;
        if CommitBeforeFailure then
            Commit();
        Error('Owned assembly posting failure at the end.');
    end;

    /// <summary>Injects an undo failure after native writes in one explicitly owned posted document.</summary>
    procedure SetUndoFailure(ShipmentNo: Code[20]; AssemblyNo: Code[20])
    begin
        TargetShipmentNo := ShipmentNo;
        TargetAssemblyNo := AssemblyNo;
        UndoLineCount := 0;
    end;

    /// <summary>Counts actual native undo line callbacks before failure.</summary>
    procedure UndoCallbacks(): Integer
    begin
        exit(UndoLineCount);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Undo Transfer Shipment", OnBeforeModifyTransShptLine, '', false, false)]
    local procedure FailSecondUndoLine(var TransferShipmentLine: Record "Transfer Shipment Line")
    begin
        if (TargetShipmentNo = '') or (TransferShipmentLine."Document No." <> TargetShipmentNo) then
            exit;
        UndoLineCount += 1;
        if UndoLineCount = 2 then
            Error('Owned second undo line failure.');
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Assembly-Post", OnAfterUndoPost, '', false, false)]
    local procedure FailAfterAssemblyUndo(var PostedAssemblyHeader: Record "Posted Assembly Header"; SuppressCommit: Boolean)
    begin
        if (TargetAssemblyNo <> '') and (PostedAssemblyHeader."No." = TargetAssemblyNo) then
            Error('Owned assembly undo failure.');
    end;

    /// <summary>Scopes observation and optional failure to the self-created test item.</summary>
    procedure SetItem(ItemNo: Code[20]; Fail: Boolean)
    begin
        TargetItemNo := ItemNo;
        FailValidation := Fail;
    end;

    /// <summary>Returns real Unit Cost validation callbacks.</summary>
    procedure UnitCostValidations(): Integer
    begin
        exit(UnitCostCount);
    end;

    /// <summary>Returns real Last Direct Cost validation callbacks.</summary>
    procedure DirectCostValidations(): Integer
    begin
        exit(DirectCostCount);
    end;

    [EventSubscriber(ObjectType::Table, Database::Item, OnAfterValidateEvent, 'Unit Cost', false, false)]
    local procedure ObserveUnitCost(var Rec: Record Item; var xRec: Record Item; CurrFieldNo: Integer)
    begin
        if Rec."No." = TargetItemNo then
            UnitCostCount += 1;
    end;

    [EventSubscriber(ObjectType::Table, Database::Item, OnAfterValidateEvent, 'Last Direct Cost', false, false)]
    local procedure ObserveDirectCost(var Rec: Record Item; var xRec: Record Item; CurrFieldNo: Integer)
    begin
        if Rec."No." <> TargetItemNo then
            exit;
        DirectCostCount += 1;
        if FailValidation then begin
            Rec.Description := 'Owned test subscriber change';
            Rec.Modify(false);
            Error('Owned native cost validation failure.');
        end;
    end;
}
