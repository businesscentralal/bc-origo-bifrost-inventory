namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Inventory.Counting.Journal;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Tracking;
using Microsoft.Inventory.Setup;
using Origo.Bifrost;
using System.TestLibraries.Utilities;


/// <summary>#301 permissions: a batch that holds only BC's blank post-posting placeholder line is empty for Inventory.CycleCount.Calculate and Inventory.PhysInventory.Calculate; every other line keeps the refusal.</summary>
codeunit 97904 "Inv Placeholder Perm Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        InventoryTestLibrary: Codeunit "Inventory Test Library ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";

    [Test]
    procedure Scenario_AC20_CycleNoRes()
    begin
        Denied("Message Type ori"::"Inventory.CycleCount.Calculate", 'Inv Ph No Res Test', 'Reservation Entry');
    end;

    [Test]
    procedure Scenario_AC21_PhysNoRes()
    begin
        Denied("Message Type ori"::"Inventory.PhysInventory.Calculate", 'Inv Ph No Res Test', 'Reservation Entry');
    end;

    [Test]
    procedure Scenario_AC23_CycleNoSpec()
    begin
        Denied("Message Type ori"::"Inventory.CycleCount.Calculate", 'Inv Ph No Spec Test', 'Tracking Specification');
    end;

    [Test]
    procedure Scenario_AC24_PhysNoSpec()
    begin
        Denied("Message Type ori"::"Inventory.PhysInventory.Calculate", 'Inv Ph No Spec Test', 'Tracking Specification');
    end;

    local procedure Denied(MessageType: Enum "Message Type ori"; SetName: Text; TableName: Text)
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Response: JsonObject;
        OldId: Guid;
    begin
        CreateCountedStock(Item, WorkDate());
        CreatePhysicalBatch(Batch);
        OldId := InsertPlaceholder(Batch);
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet(SetName);
        Run(MessageType, Request(Batch, Item."No."), Response, 1033);
        Assert.AreEqual('Error', GetText(Response, 'status'), Format(Response));
        Assert.AreEqual('PermissionDenied', GetText(Response, 'code'), Format(Response));
        Assert.IsTrue(StrPos(GetText(Response, 'error'), TableName) > 0, 'The message names ' + TableName + ': ' + GetText(Response, 'error'));
        FilterBatch(Batch, Line);
        Assert.AreEqual(1, Line.Count(), 'Nothing was written or deleted.');
        Line.SetRange(SystemId, OldId);
        Assert.AreEqual(1, Line.Count(), 'The placeholder is kept.');
    end;

    local procedure InsertPlaceholder(Batch: Record "Item Journal Batch"): Guid
    var
        Line: Record "Item Journal Line";
    begin
        Line.Init();
        Line."Journal Template Name" := Batch."Journal Template Name";
        Line."Journal Batch Name" := Batch.Name;
        Line."Line No." := 10000;
        Line."Document No." := 'PH1';
        Line.Insert();
        exit(Line.SystemId);
    end;

    local procedure Request(Batch: Record "Item Journal Batch"; ItemNo: Code[20]) Req: JsonObject
    begin
        Req.Add('templateName', Batch."Journal Template Name");
        Req.Add('batchName', Batch.Name);
        Req.Add('postingDate', Format(WorkDate(), 0, 9));
        Req.Add('documentNo', 'PH301');
        Req.Add('itemNo', ItemNo);
    end;

    local procedure Run(MessageType: Enum "Message Type ori"; Req: JsonObject; var Response: JsonObject; LanguageId: Integer)
    var
        Helper: Codeunit "Assembly Order Test Helper";
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Helper.ProcessMessage(MessageType, Req, Response);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure GetText(Response: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if not Response.Get(Name, Token) then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    local procedure GetInteger(Response: JsonObject; Name: Text): Integer
    var
        Token: JsonToken;
    begin
        Response.Get(Name, Token);
        exit(Token.AsValue().AsInteger());
    end;

    local procedure FilterBatch(Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line")
    begin
        Line.Reset();
        Line.SetRange("Journal Template Name", Batch."Journal Template Name");
        Line.SetRange("Journal Batch Name", Batch.Name);
    end;

    local procedure CreatePhysicalBatch(var Batch: Record "Item Journal Batch")
    var
        JournalTemplate: Record "Item Journal Template";
    begin
        InventoryTestLibrary.EnablePhysicalInventory();
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, "Item Journal Template Type"::"Phys. Inventory");
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
    end;

    local procedure CreateCountedStock(var Item: Record Item; NextStart: Date)
    begin
        CreateStock(Item);
        Item.Get(Item."No.");
        Item."Phys Invt Counting Period Code" := CreateCountingPeriod();
        Item."Next Counting Start Date" := NextStart;
        Item."Next Counting End Date" := CalcDate('<+14D>', NextStart);
        Item.Modify();
    end;

    local procedure CreateCountingPeriod(): Code[10]
    var
        CountingPeriod: Record "Phys. Invt. Counting Period";
    begin
        CountingPeriod.Init();
        CountingPeriod.Code := CopyStr('CY' + Format(CreateGuid(), 0, 4), 1, 10);
        CountingPeriod.Description := 'Cycle count test';
        CountingPeriod."Count Frequency per Year" := 4;
        CountingPeriod.Insert();
        exit(CountingPeriod.Code);
    end;
    local procedure CreateStock(var Item: Record Item)
    var
        GLSetup: Record "General Ledger Setup";
        InventorySetup: Record "Inventory Setup";
        JournalTemplate: Record "Item Journal Template";
        JournalBatch: Record "Item Journal Batch";
        JournalLine: Record "Item Journal Line";
    begin
        InventoryTestLibrary.PrepareLibraryGLAccountNumbers();
        GLSetup.Get();
        GLSetup."Journal Templ. Name Mandatory" := false;
        GLSetup."Allow Posting From" := 0D;
        GLSetup."Allow Posting To" := 0D;
        GLSetup.Modify();
        InventorySetup.Get();
        InventorySetup."Automatic Cost Posting" := false;
        InventorySetup."Automatic Cost Adjustment" := InventorySetup."Automatic Cost Adjustment"::Never;
        InventorySetup.Modify();
        LibraryInventory.CreateItem(Item);
        LibraryInventory.CreateItemJournalTemplate(JournalTemplate);
        LibraryInventory.CreateItemJournalBatch(JournalBatch, JournalTemplate.Name);
        LibraryInventory.CreateItemJournalLine(JournalLine, JournalTemplate.Name, JournalBatch.Name, JournalLine."Entry Type"::"Positive Adjmt.", Item."No.", 10);
        JournalLine.Validate("Posting Date", WorkDate());
        JournalLine.Validate("Unit Amount", 12);
        JournalLine.Modify(true);
        LibraryInventory.PostItemJournalLine(JournalTemplate.Name, JournalBatch.Name);
    end;
}
