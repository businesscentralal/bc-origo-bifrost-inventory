namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Attribute;
using Origo.Bifrost;

/// <summary>
/// Refuses generic Data.Records.Set against item categories and their attribute mappings, and names the
/// dedicated types in the refusal. Callers use Inventory.ItemCategory.Get and Inventory.ItemCategory.Set.
/// Reads stay allowed.
/// </summary>
codeunit 10076847 "Item Category Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        ItemCategoryWriteHintTxt: Label 'Inventory.ItemCategory.Get / Inventory.ItemCategory.Set', Locked = true;
        MappingWriteHintTxt: Label 'Inventory.Attribute.Create / Inventory.Attribute.Update / Inventory.ItemCategory.Set', Locked = true;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsTableWriteRestrictedForDataRecords, '', false, false)]
    local procedure RestrictItemCategory(TableNo: Integer; var IsRestricted: Boolean)
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if SetupMode.IsActive() then
            exit;
        if TableNo in [Database::"Item Category", Database::"Item Attribute Value Mapping"] then
            IsRestricted := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnGetDedicatedMessageTypeHintForWrite, '', false, false)]
    local procedure HintItemCategoryWrite(TableNo: Integer; var Hint: Text)
    begin
        if Hint <> '' then
            exit;
        case TableNo of
            Database::"Item Category":
                Hint := ItemCategoryWriteHintTxt;
            Database::"Item Attribute Value Mapping":
                Hint := MappingWriteHintTxt;
        end;
    end;

    // Setup mode: a Foundation without core#2150 assigns a value before it calls Validate, so xRec already holds the
    // new value and a Business Central trigger that compares with xRec would skip its check. These subscribers give
    // xRec the stored value of that one field. A Validate where xRec differs from Rec keeps its xRec.

    [EventSubscriber(ObjectType::Table, Database::"Item Category", OnBeforeValidateEvent, "Parent Category", false, false)]
    local procedure KeepCategoryParentCategory(var Rec: Record "Item Category"; var xRec: Record "Item Category")
    var
        Stored: Record "Item Category";
    begin
        if Rec.IsTemporary() or (xRec."Parent Category" <> Rec."Parent Category") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.Code) then
            xRec."Parent Category" := Stored."Parent Category";
    end;

    local procedure IsSetupModeActive(): Boolean
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        exit(SetupMode.IsActive());
    end;
}
