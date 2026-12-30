namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Foundation.AuditCodes;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Attribute;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Tracking;
using Microsoft.Pricing.PriceList;
using Microsoft.Purchases.Document;
using Microsoft.Sales.Document;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.Diagnostics;
using System.Environment;
using System.Reflection;
using System.TestLibraries.Utilities;

/// <summary>
/// #389: Foundation raises the guard events for every generic write. Business Central runs the subscribers with the
/// rights of the caller, so a guard the caller cannot execute fails writes to tables this app has nothing to do with.
/// </summary>
codeunit 97930 "Inv Guard Execute Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Transfer Order Test Helper";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ItemNoTok: Label 'ZZ389-ITEM', Locked = true;
        ReasonCodeTok: Label 'ZZ389', Locked = true;
        UserSetTok: Label 'Inv Guard User Test', Locked = true;

    [Test]
    procedure UnrelatedTable_IsWritten_WithoutAppPermissions_1033()
    begin
        // [SCENARIO #389] A caller without a permission set of this app changes an unrelated table, English.
        VerifyUnrelatedWrite(1033);
    end;

    [Test]
    procedure UnrelatedTable_IsWritten_WithoutAppPermissions_1039()
    begin
        // [SCENARIO #389] The same in Icelandic.
        VerifyUnrelatedWrite(1039);
    end;

    [Test]
    procedure GuardedTables_AreRefused_WithoutAppPermissions_1033()
    begin
        // [SCENARIO #389] Every guarded table is still refused for that caller, English.
        VerifyGuardedTables(1033);
    end;

    [Test]
    procedure GuardedTables_AreRefused_WithoutAppPermissions_1039()
    begin
        // [SCENARIO #389] The same in Icelandic.
        VerifyGuardedTables(1039);
    end;

    [Test]
    procedure GuardedItemFields_AreRefused_WithoutAppPermissions_1033()
    begin
        // [SCENARIO #389] The cost and price fields of Item are still refused for that caller, English.
        VerifyGuardedItemFields(1033);
    end;

    [Test]
    procedure GuardedItemFields_AreRefused_WithoutAppPermissions_1039()
    begin
        // [SCENARIO #389] The same in Icelandic.
        VerifyGuardedItemFields(1039);
    end;

    [Test]
    procedure EveryAutomaticSubscriber_HasInherentExecute()
    var
        CodeunitMetadata: Record "CodeUnit Metadata";
        EventSubscription: Record "Event Subscription";
        AppInfo: ModuleInfo;
        Checked: List of [Integer];
        Missing: TextBuilder;
    begin
        // [SCENARIO #389] A codeunit of this app with an automatic subscriber on Message Argument ori has both properties.
        NavApp.GetModuleInfo('02701c94-c962-4825-92c7-ef9f70311a2b', AppInfo);
        EventSubscription.SetRange("Publisher Object Type", EventSubscription."Publisher Object Type"::Table);
        EventSubscription.SetRange("Publisher Object ID", Database::"Message Argument ori");
        EventSubscription.FindSet();
        repeat
            if IsAutomatic(EventSubscription) and not Checked.Contains(EventSubscription."Subscriber Codeunit ID") then
                if CodeunitMetadata.Get(EventSubscription."Subscriber Codeunit ID") then
                    if CodeunitMetadata."App ID" = AppInfo.Id() then begin
                        Checked.Add(CodeunitMetadata.ID);
                        if not (HasExecute(CodeunitMetadata.InherentPermissions) and HasExecute(CodeunitMetadata.InherentEntitlements)) then
                            Missing.Append(StrSubstNo('%1 %2; ', CodeunitMetadata.ID, CodeunitMetadata.Name));
                    end;
        until EventSubscription.Next() = 0;

        // The known guards prove that the search finds the subscribers. A new guard is found without a change here.
        AssertFound(Checked, Codeunit::"Inventory Cost Data Guard ori");
        AssertFound(Checked, Codeunit::"Inventory Setup Restrict ori");
        AssertFound(Checked, Codeunit::"Item Attr. Data Restrict ori");
        AssertFound(Checked, Codeunit::"Item Category Restrict ori");
        AssertFound(Checked, Codeunit::"Item Charge Restrict ori");
        AssertFound(Checked, Codeunit::"Item Ref. Restrict ori");
        AssertFound(Checked, Codeunit::"Item Variant Restrict ori");
        AssertFound(Checked, Codeunit::"Price List Restrict ori");
        AssertFound(Checked, Codeunit::"Reservation WriteGuard ori");
        AssertFound(Checked, Codeunit::"SKU Restrict ori");
        AssertFound(Checked, Codeunit::"Tracking Data Restrict ori");
        Assert.AreEqual('', Missing.ToText(), 'InherentPermissions = X and InherentEntitlements = X are missing on:');
    end;

    local procedure VerifyUnrelatedWrite(LanguageId: Integer)
    var
        ReasonCode: Record "Reason Code";
        PrimaryKey: JsonObject;
        FieldValues: JsonObject;
        Response: JsonObject;
        NewDescription: Text;
    begin
        // [GIVEN] A reason code and a caller who may write that table.
        CoverReasonCodeByChangeLog();
        if ReasonCode.Get(ReasonCodeTok) then
            ReasonCode.Delete();
        ReasonCode.Init();
        ReasonCode.Code := ReasonCodeTok;
        ReasonCode.Insert();
        NewDescription := 'Changed ' + Format(LanguageId);
        PrimaryKey.Add('Code', ReasonCodeTok);
        FieldValues.Add('Description', NewDescription);

        // [WHEN] The caller changes it with Data.Records.Set.
        StartCaller();
        SetRecord(Database::"Reason Code", PrimaryKey, FieldValues, LanguageId, Response);
        StopCaller();

        // [THEN] The call succeeds and the change is saved.
        Assert.AreEqual('Success', GetText(Response, 'status'), Format(Response));
        ReasonCode.Get(ReasonCodeTok);
        Assert.AreEqual(NewDescription, ReasonCode.Description, 'The new description is saved.');
        ReasonCode.Delete();
    end;

    [Test]
    procedure Scenario423_AC02_TrackingRefusalsWithDomainOff_1033()
    begin
        // [SCENARIO #423] Both tracking tables name the tracking types while Item Tracking is off, English.
        VerifyTrackingHintsWithDomainOff(1033);
    end;

    [Test]
    procedure Scenario423_AC02_TrackingRefusalsWithDomainOff_1039()
    begin
        // [SCENARIO #423] The same in Icelandic.
        VerifyTrackingHintsWithDomainOff(1039);
    end;

    local procedure VerifyTrackingHintsWithDomainOff(LanguageId: Integer)
    var
        Setup: Record "Inventory Setup ori";
    begin
        Setup.InsertIfNotExists();
        Setup.Get();
        Setup."Item Tracking" := false;
        Setup.Modify(false);
        StartCaller();
        VerifyTableRefused(Database::"Reservation Entry", 'Inventory.Tracking.Assign / Inventory.Tracking.Delete', LanguageId);
        VerifyTableRefused(Database::"Reservation Entry", 'Inventory.Reservation.Create / Inventory.Reservation.Cancel', LanguageId);
        VerifyTableRefused(Database::"Tracking Specification", 'Inventory.Tracking.Assign / Inventory.Tracking.Delete', LanguageId);
        StopCaller();
    end;

    local procedure VerifyGuardedTables(LanguageId: Integer)
    begin
        StartCaller();
        VerifyTableRefused(Database::"Inventory Setup ori", '', LanguageId);
        VerifyTableRefused(Database::"Item Attr. Value Translation", '', LanguageId);
        VerifyTableRefused(Database::"Item Attribute", '', LanguageId);
        VerifyTableRefused(Database::"Item Attribute Value", '', LanguageId);
        VerifyTableRefused(Database::"Item Attribute Value Mapping", 'Inventory.Attribute.Create / Inventory.Attribute.Update / Inventory.ItemCategory.Set', LanguageId);
        VerifyTableRefused(Database::"Item Category", 'Inventory.ItemCategory.Get / Inventory.ItemCategory.Set', LanguageId);
        VerifyTableRefused(Database::"Item Charge Assignment (Purch)", 'Inventory.ItemCharge.Assign / Inventory.ItemCharge.Get', LanguageId);
        VerifyTableRefused(Database::"Item Charge Assignment (Sales)", 'Inventory.ItemCharge.Assign / Inventory.ItemCharge.Get', LanguageId);
        VerifyTableRefused(Database::"Item Reference", 'Inventory.ItemReference.Set', LanguageId);
        VerifyTableRefused(Database::"Item Variant", 'Inventory.ItemVariant.Get / Inventory.ItemVariant.Create', LanguageId);
        VerifyTableRefused(Database::"Price List Header", 'Price.List.Set / Price.List.Activate', LanguageId);
        VerifyTableRefused(Database::"Price List Line", 'Price.List.Set / Price.List.Activate', LanguageId);
        VerifyTableRefused(Database::"Reservation Entry", 'Inventory.Reservation.Create / Inventory.Reservation.Cancel', LanguageId);
        VerifyTableRefused(Database::"Reservation Entry", 'Inventory.Tracking.Assign / Inventory.Tracking.Delete', LanguageId);
        VerifyTableRefused(Database::"Stockkeeping Unit", 'Inventory.SKU.Create / Inventory.SKU.Get', LanguageId);
        VerifyTableRefused(Database::"Tracking Specification", 'Inventory.Tracking.Assign / Inventory.Tracking.Delete', LanguageId);
        StopCaller();
    end;

    local procedure VerifyTableRefused(TableId: Integer; Hint: Text; LanguageId: Integer)
    var
        PrimaryKey: JsonObject;
        FieldValues: JsonObject;
        Response: JsonObject;
    begin
        SetRecord(TableId, PrimaryKey, FieldValues, LanguageId, Response);
        Assert.AreEqual('Error', GetText(Response, 'status'), Format(Response));
        // The refusal of a guard names the table number. A missing execute right names the codeunit.
        Assert.IsTrue(GetText(Response, 'error').Contains(Format(TableId, 0, 9)), Format(Response));
        Assert.IsTrue(Format(Response).Contains(Hint), Format(Response));
    end;

    local procedure VerifyGuardedItemFields(LanguageId: Integer)
    var
        Item: Record Item;
    begin
        if Item.Get(ItemNoTok) then
            Item.Delete();
        Item.Init();
        Item."No." := ItemNoTok;
        Item.Insert();

        StartCaller();
        VerifyFieldRefused('UnitCost', 'Inventory.Cost.Update; Inventory.Revaluation.Post', LanguageId);
        VerifyFieldRefused('StandardCost', 'Inventory.Cost.Update; Inventory.Revaluation.Post', LanguageId);
        VerifyFieldRefused('LastDirectCost', 'Inventory.Cost.Update; Inventory.Revaluation.Post', LanguageId);
        VerifyFieldRefused('UnitPrice', 'Inventory.Price.Update', LanguageId);
        StopCaller();

        Item.Get(ItemNoTok);
        Assert.AreEqual(0, Item."Unit Cost" + Item."Standard Cost" + Item."Last Direct Cost" + Item."Unit Price", 'No cost or price is saved.');
        Item.Delete();
    end;

    local procedure VerifyFieldRefused(FieldKey: Text; Hint: Text; LanguageId: Integer)
    var
        PrimaryKey: JsonObject;
        FieldValues: JsonObject;
        Response: JsonObject;
    begin
        PrimaryKey.Add('No_', ItemNoTok);
        FieldValues.Add(FieldKey, 5);
        SetRecord(Database::Item, PrimaryKey, FieldValues, LanguageId, Response);
        Assert.AreEqual('Error', GetText(Response, 'status'), Format(Response));
        // #434: the next step is the message type names alone, without words to translate.
        Assert.AreEqual(Hint, GetText(Response, 'nextStep'), Format(Response));
    end;

    local procedure SetRecord(TableId: Integer; PrimaryKey: JsonObject; FieldValues: JsonObject; LanguageId: Integer; var Response: JsonObject)
    var
        Request: JsonObject;
        RecordObject: JsonObject;
        RecordArray: JsonArray;
    begin
        RecordObject.Add('primaryKey', PrimaryKey);
        RecordObject.Add('fields', FieldValues);
        RecordArray.Add(RecordObject);
        Request.Add('data', RecordArray);
        Helper.ProcessMessage("Message Type ori"::"Data.Records.Set", Format(TableId, 0, 9), Request, LanguageId, Response);
    end;

    local procedure StartCaller()
    begin
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet(UserSetTok);
        // The rights the test runner itself needs, without any object of this app.
        LowerPermissions.AddPermissionSet('Test Runner - Exec');
    end;

    local procedure StopCaller()
    begin
        LowerPermissions.StopLoggingNAVPermissions();
    end;

    /// <summary>The change log write guard of Foundation stays on. It lets a table through that the change log covers.</summary>
    local procedure CoverReasonCodeByChangeLog()
    var
        ChangeLogSetup: Record "Change Log Setup";
        ChangeLogSetupTable: Record "Change Log Setup (Table)";
    begin
        if not ChangeLogSetup.Get() then
            ChangeLogSetup.Insert();
        ChangeLogSetup."Change Log Activated" := true;
        ChangeLogSetup.Modify();
        if ChangeLogSetupTable.Get(Database::"Reason Code") then
            ChangeLogSetupTable.Delete();
        ChangeLogSetupTable.Init();
        ChangeLogSetupTable."Table No." := Database::"Reason Code";
        ChangeLogSetupTable."Log Insertion" := ChangeLogSetupTable."Log Insertion"::"All Fields";
        ChangeLogSetupTable."Log Modification" := ChangeLogSetupTable."Log Modification"::"All Fields";
        ChangeLogSetupTable.Insert();
    end;

    local procedure IsAutomatic(EventSubscription: Record "Event Subscription"): Boolean
    begin
        exit(not EventSubscription."Subscriber Instance".Contains('Manual'));
    end;

    local procedure HasExecute(PermissionText: Text): Boolean
    begin
        exit(PermissionText.ToUpper().Contains('X'));
    end;

    local procedure AssertFound(Checked: List of [Integer]; CodeunitId: Integer)
    begin
        Assert.IsTrue(Checked.Contains(CodeunitId), 'The search must find codeunit ' + Format(CodeunitId));
    end;

    local procedure GetText(Response: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(KeyName, Token) then
            exit(Token.AsValue().AsText());
    end;
}
