namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Item.Attribute;
using Origo.Bifrost;

/// <summary>
/// Refuses generic <c>Data.Records.Set</c> against Item Attribute tables so callers use the
/// dedicated <c>Item.Attribute.*</c> message types. Reads via <c>Data.Records.Get</c> stay allowed.
/// </summary>
codeunit 10076846 "Item Attr. Data Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", 'OnAfterIsTableWriteRestrictedForDataRecords', '', false, false)]
    local procedure RestrictAttributeTablesFromWrite(TableNo: Integer; var IsRestricted: Boolean)
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if SetupMode.IsActive() then
            exit;
        if IsAttributeTable(TableNo) then
            IsRestricted := true;
    end;

    local procedure IsAttributeTable(TableNo: Integer): Boolean
    begin
        exit(TableNo in [
            Database::"Item Attribute",
            Database::"Item Attribute Value",
            Database::"Item Attr. Value Translation",
            Database::"Item Attribute Value Mapping"]);
    end;

    // Setup mode: a Foundation without core#2150 assigns a value before it calls Validate, so xRec already holds the
    // new value and a Business Central trigger that compares with xRec would skip its check. These subscribers give
    // xRec the stored value of that one field. A Validate where xRec differs from Rec keeps its xRec.

    [EventSubscriber(ObjectType::Table, Database::"Item Attribute", OnBeforeValidateEvent, Name, false, false)]
    local procedure KeepAttributeName(var Rec: Record "Item Attribute"; var xRec: Record "Item Attribute")
    var
        Stored: Record "Item Attribute";
    begin
        if Rec.IsTemporary() or (xRec.Name <> Rec.Name) then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.ID) then
            xRec.Name := Stored.Name;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Item Attribute", OnBeforeValidateEvent, Type, false, false)]
    local procedure KeepAttributeType(var Rec: Record "Item Attribute"; var xRec: Record "Item Attribute")
    var
        Stored: Record "Item Attribute";
    begin
        if Rec.IsTemporary() or (xRec.Type <> Rec.Type) then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.ID) then
            xRec.Type := Stored.Type;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Item Attribute", OnBeforeValidateEvent, "Unit of Measure", false, false)]
    local procedure KeepAttributeUnitofMeasure(var Rec: Record "Item Attribute"; var xRec: Record "Item Attribute")
    var
        Stored: Record "Item Attribute";
    begin
        if Rec.IsTemporary() or (xRec."Unit of Measure" <> Rec."Unit of Measure") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.ID) then
            xRec."Unit of Measure" := Stored."Unit of Measure";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Item Attribute Value", OnBeforeValidateEvent, Value, false, false)]
    local procedure KeepAttributeValueValue(var Rec: Record "Item Attribute Value"; var xRec: Record "Item Attribute Value")
    var
        Stored: Record "Item Attribute Value";
    begin
        if Rec.IsTemporary() or (xRec.Value <> Rec.Value) then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec."Attribute ID", Rec.ID) then
            xRec.Value := Stored.Value;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Item Attribute Value", OnBeforeValidateEvent, "Numeric Value", false, false)]
    local procedure KeepAttributeValueNumericValue(var Rec: Record "Item Attribute Value"; var xRec: Record "Item Attribute Value")
    var
        Stored: Record "Item Attribute Value";
    begin
        if Rec.IsTemporary() or (xRec."Numeric Value" <> Rec."Numeric Value") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec."Attribute ID", Rec.ID) then
            xRec."Numeric Value" := Stored."Numeric Value";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Item Attribute Value", OnBeforeValidateEvent, "Date Value", false, false)]
    local procedure KeepAttributeValueDateValue(var Rec: Record "Item Attribute Value"; var xRec: Record "Item Attribute Value")
    var
        Stored: Record "Item Attribute Value";
    begin
        if Rec.IsTemporary() or (xRec."Date Value" <> Rec."Date Value") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec."Attribute ID", Rec.ID) then
            xRec."Date Value" := Stored."Date Value";
    end;

    local procedure IsSetupModeActive(): Boolean
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        exit(SetupMode.IsActive());
    end;
}
