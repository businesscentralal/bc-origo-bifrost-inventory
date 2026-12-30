namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Location;
using Origo.Bifrost;

/// <summary>
/// Refuses generic Data.Records.Set against stockkeeping units and names the dedicated types in the refusal.
/// Callers use Inventory.SKU.Create and Inventory.SKU.Get. Reads stay allowed.
/// </summary>
codeunit 10076999 "SKU Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        SKUWriteHintTxt: Label 'Inventory.SKU.Create / Inventory.SKU.Get', Locked = true;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsTableWriteRestrictedForDataRecords, '', false, false)]
    local procedure RestrictStockkeepingUnit(TableNo: Integer; var IsRestricted: Boolean)
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if SetupMode.IsActive() then
            exit;
        if TableNo = Database::"Stockkeeping Unit" then
            IsRestricted := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnGetDedicatedMessageTypeHintForWrite, '', false, false)]
    local procedure HintStockkeepingUnitWrite(TableNo: Integer; var Hint: Text)
    begin
        if Hint <> '' then
            exit;
        if TableNo = Database::"Stockkeeping Unit" then
            Hint := SKUWriteHintTxt;
    end;

    // Setup mode: a Foundation without core#2150 assigns a value before it calls Validate, so xRec already holds the
    // new value and a Business Central trigger that compares with xRec would skip its check. These subscribers give
    // xRec the stored value of that one field. A Validate where xRec differs from Rec keeps its xRec.

    [EventSubscriber(ObjectType::Table, Database::"Stockkeeping Unit", OnBeforeValidateEvent, "Vendor No.", false, false)]
    local procedure KeepSKUVendorNo(var Rec: Record "Stockkeeping Unit"; var xRec: Record "Stockkeeping Unit")
    var
        Stored: Record "Stockkeeping Unit";
    begin
        if Rec.IsTemporary() or (xRec."Vendor No." <> Rec."Vendor No.") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec."Location Code", Rec."Item No.", Rec."Variant Code") then
            xRec."Vendor No." := Stored."Vendor No.";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Stockkeeping Unit", OnBeforeValidateEvent, "Phys Invt Counting Period Code", false, false)]
    local procedure KeepSKUPhysInvtCountingPeriodCode(var Rec: Record "Stockkeeping Unit"; var xRec: Record "Stockkeeping Unit")
    var
        Stored: Record "Stockkeeping Unit";
    begin
        if Rec.IsTemporary() or (xRec."Phys Invt Counting Period Code" <> Rec."Phys Invt Counting Period Code") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec."Location Code", Rec."Item No.", Rec."Variant Code") then
            xRec."Phys Invt Counting Period Code" := Stored."Phys Invt Counting Period Code";
    end;

    local procedure IsSetupModeActive(): Boolean
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        exit(SetupMode.IsActive());
    end;
}
