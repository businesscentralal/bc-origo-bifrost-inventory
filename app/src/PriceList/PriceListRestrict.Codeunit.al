namespace Origo.Bifrost.Inventory;

using Microsoft.Pricing.PriceList;
using Origo.Bifrost;

/// <summary>Routes generic price-list writes through validated maintenance and activation.</summary>
codeunit 10076984 "Price List Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;
    SingleInstance = true;

    var
        StatusChangeRequested: Boolean;
        StatusNotChangedErr: Label 'Price list %1 keeps the status %2, because Business Central did not confirm the change. Check the price list for duplicate lines, then change the status again.', Comment = '%1 = price list code, %2 = current status, is-IS=Verðlisti %1 heldur stöðunni %2 því Business Central staðfesti ekki breytinguna. Athugaðu hvort línur verðlistans séu tvíteknar og breyttu stöðunni síðan aftur.';

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsTableWriteRestrictedForDataRecords, '', false, false)]
    local procedure RestrictPriceLists(TableNo: Integer; var IsRestricted: Boolean)
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if SetupMode.IsActive() then
            exit;
        if TableNo in [Database::"Price List Header", Database::"Price List Line"] then
            IsRestricted := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnGetDedicatedMessageTypeHintForWrite, '', false, false)]
    local procedure HintPriceLists(TableNo: Integer; var Hint: Text)
    begin
        if TableNo in [Database::"Price List Header", Database::"Price List Line"] then
            Hint := 'Price.List.Set / Price.List.Activate';
    end;

    // Setup mode: a Foundation without core#2150 assigns a value before it calls Validate, so xRec already holds the
    // new value and a Business Central trigger that compares with xRec would skip its check. These subscribers give
    // xRec the stored value of that one field. A Validate where xRec differs from Rec keeps its xRec.

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "Source Type", false, false)]
    local procedure KeepHeaderSourceType(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."Source Type" <> Rec."Source Type") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.Code) then
            xRec."Source Type" := Stored."Source Type";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "Currency Code", false, false)]
    local procedure KeepHeaderCurrencyCode(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."Currency Code" <> Rec."Currency Code") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.Code) then
            xRec."Currency Code" := Stored."Currency Code";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "Starting Date", false, false)]
    local procedure KeepHeaderStartingDate(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."Starting Date" <> Rec."Starting Date") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.Code) then
            xRec."Starting Date" := Stored."Starting Date";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "Ending Date", false, false)]
    local procedure KeepHeaderEndingDate(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."Ending Date" <> Rec."Ending Date") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.Code) then
            xRec."Ending Date" := Stored."Ending Date";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "Price Includes VAT", false, false)]
    local procedure KeepHeaderPriceIncludesVAT(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."Price Includes VAT" <> Rec."Price Includes VAT") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.Code) then
            xRec."Price Includes VAT" := Stored."Price Includes VAT";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "VAT Bus. Posting Gr. (Price)", false, false)]
    local procedure KeepHeaderVATBusPostingGrPrice(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."VAT Bus. Posting Gr. (Price)" <> Rec."VAT Bus. Posting Gr. (Price)") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.Code) then
            xRec."VAT Bus. Posting Gr. (Price)" := Stored."VAT Bus. Posting Gr. (Price)";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "Allow Updating Defaults", false, false)]
    local procedure KeepHeaderAllowUpdatingDefaults(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."Allow Updating Defaults" <> Rec."Allow Updating Defaults") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec.Code) then
            xRec."Allow Updating Defaults" := Stored."Allow Updating Defaults";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "Parent Source No.", false, false)]
    local procedure KeepHeaderParentSourceNo(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."Parent Source No." <> Rec."Parent Source No.") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if not Stored.Get(Rec.Code) then
            exit;
        if Stored."Source Type" <> Rec."Source Type" then
            Clear(xRec."Parent Source No.")
        else
            xRec."Parent Source No." := Stored."Parent Source No.";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "Source No.", false, false)]
    local procedure KeepHeaderSourceNo(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."Source No." <> Rec."Source No.") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if not Stored.Get(Rec.Code) then
            exit;
        if (Stored."Source Type" <> Rec."Source Type") or (Stored."Parent Source No." <> Rec."Parent Source No.") then
            Clear(xRec."Source No.")
        else
            xRec."Source No." := Stored."Source No.";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, "Source ID", false, false)]
    local procedure KeepHeaderSourceID(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        if Rec.IsTemporary() or (xRec."Source ID" <> Rec."Source ID") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if not Stored.Get(Rec.Code) then
            exit;
        if (Stored."Source Type" <> Rec."Source Type") or (Stored."Parent Source No." <> Rec."Parent Source No.") then
            Clear(xRec."Source ID")
        else
            xRec."Source ID" := Stored."Source ID";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnBeforeValidateEvent, Status, false, false)]
    local procedure KeepHeaderStatus(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    var
        Stored: Record "Price List Header";
    begin
        StatusChangeRequested := false;
        if Rec.IsTemporary() then
            exit;
        if not IsSetupModeActive() then
            exit;
        // xRec is corrected only when it equals Rec. The requested change is remembered in both cases, because
        // Business Central can decline it in both.
        if xRec.Status = Rec.Status then
            if Stored.Get(Rec.Code) then
                xRec.Status := Stored.Status;
        StatusChangeRequested := xRec.Status <> Rec.Status;
    end;

    // Business Central puts the old status back without an error when its question is answered No.
    // A write that asked for another status must then be refused, not answered as a success.
    [EventSubscriber(ObjectType::Table, Database::"Price List Header", OnAfterValidateEvent, Status, false, false)]
    local procedure RefuseDeclinedStatus(var Rec: Record "Price List Header"; var xRec: Record "Price List Header")
    begin
        if not StatusChangeRequested then
            exit;
        StatusChangeRequested := false;
        if Rec.Status = xRec.Status then
            Error(StatusNotChangedErr, Rec.Code, Rec.Status);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Line", OnBeforeValidateEvent, "Currency Code", false, false)]
    local procedure KeepLineCurrencyCode(var Rec: Record "Price List Line"; var xRec: Record "Price List Line")
    var
        Stored: Record "Price List Line";
    begin
        if Rec.IsTemporary() or (xRec."Currency Code" <> Rec."Currency Code") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec."Price List Code", Rec."Line No.") then
            xRec."Currency Code" := Stored."Currency Code";
    end;

    [EventSubscriber(ObjectType::Table, Database::"Price List Line", OnBeforeValidateEvent, "Amount Type", false, false)]
    local procedure KeepLineAmountType(var Rec: Record "Price List Line"; var xRec: Record "Price List Line")
    var
        Stored: Record "Price List Line";
    begin
        if Rec.IsTemporary() or (xRec."Amount Type" <> Rec."Amount Type") then
            exit;
        if not IsSetupModeActive() then
            exit;
        if Stored.Get(Rec."Price List Code", Rec."Line No.") then
            xRec."Amount Type" := Stored."Amount Type";
    end;

    local procedure IsSetupModeActive(): Boolean
    var
        SetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        exit(SetupMode.IsActive());
    end;
}
