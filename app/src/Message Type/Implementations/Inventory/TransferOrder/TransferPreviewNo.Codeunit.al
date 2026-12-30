namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Transfer;

/// <summary>
/// Gives the posted transfer shipment and receipt a placeholder number during a posting preview, so
/// no number is drawn from the number series. A series with Implementation = Sequence does not give
/// a number back on rollback. Bind this manual subscriber only around Gen. Jnl.-Post Preview.
/// </summary>
codeunit 10076968 "Transfer Preview No. ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    var
        PreviewNoTok: Label '***', Locked = true;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"TransferOrder-Post Shipment", OnBeforeGenNextNo, '', false, false)]
    local procedure SetShipmentPlaceholder(var TransferShipmentHeader: Record "Transfer Shipment Header")
    begin
        if TransferShipmentHeader."No." = '' then
            TransferShipmentHeader."No." := PreviewNoTok;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"TransferOrder-Post Receipt", OnInsertTransRcptHeaderOnBeforeGetNextNo, '', false, false)]
    local procedure SetReceiptPlaceholder(var TransRcptHeader: Record "Transfer Receipt Header")
    begin
        if TransRcptHeader."No." = '' then
            TransRcptHeader."No." := PreviewNoTok;
    end;
}
