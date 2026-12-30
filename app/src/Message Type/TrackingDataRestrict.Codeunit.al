namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Tracking;
using Origo.Bifrost;

codeunit 10076920 "Tracking Data Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsTableWriteRestrictedForDataRecords, '', false, false)]
    local procedure RestrictTrackingTables(TableNo: Integer; var IsRestricted: Boolean)
    begin
        if TableNo in [Database::"Tracking Specification", Database::"Reservation Entry"] then
            IsRestricted := true;
    end;

    // Reservation Entry has its hint in "Reservation WriteGuard ori"; one subscriber owns each table.
    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnGetDedicatedMessageTypeHintForWrite, '', false, false)]
    local procedure HintTrackingWrite(TableNo: Integer; var Hint: Text)
    var
        WriteHintLbl: Label 'Inventory.Tracking.Assign / Inventory.Tracking.Delete for lots, serial numbers and expiration dates', Comment = 'is-IS=Inventory.Tracking.Assign / Inventory.Tracking.Delete fyrir lotur, raðnúmer og fyrningardagsetningar';
    begin
        if (TableNo = Database::"Tracking Specification") and (Hint = '') then
            Hint := WriteHintLbl;
    end;
}
