namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Inventory.Counting.Journal;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Tracking;
using Microsoft.Inventory.Setup;
using Microsoft.Manufacturing.StandardCost;
using Origo.Bifrost.Inventory;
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

    [Test]
    procedure Scenario_AC22_CostNoRes()
    begin
        // Story 301, AC22 | Time: WorkDate | Risk: effective native permissions.
        Denied("Message Type ori"::"Inventory.StandardCost.Implement", 'Inv Ph No Res Test', 'Reservation Entry');
    end;

    [Test]
    procedure Scenario_AC25_CostNoSpec()
    begin
        // Story 301, AC25 | Time: WorkDate | Risk: effective native permissions.
        Denied("Message Type ori"::"Inventory.StandardCost.Implement", 'Inv Ph No Spec Test', 'Tracking Specification');
    end;

    [Test]
    procedure Scenario_AC26_CycleNoDel()
    begin
        // Story 301, AC26 | Time: WorkDate | Risk: effective native permissions.
        Denied("Message Type ori"::"Inventory.CycleCount.Calculate", 'Inv Ph No Del Test', 'Item Journal Line');
    end;

    [Test]
    procedure Scenario_AC27_PhysNoDel()
    begin
        // Story 301, AC27 | Time: WorkDate | Risk: effective native permissions.
        Denied("Message Type ori"::"Inventory.PhysInventory.Calculate", 'Inv Ph No Del Test', 'Item Journal Line');
    end;

    [Test]
    procedure Scenario_AC28_CostNoDel()
    begin
        // Story 301, AC28 | Time: WorkDate | Risk: effective native permissions.
        Denied("Message Type ori"::"Inventory.StandardCost.Implement", 'Inv Ph No Del Test', 'Item Journal Line');
    end;

    [Test]
    procedure Scenario_AC29a_CycleEmpty()
    begin
        // Story 301, AC29a | Time: WorkDate | Risk: empty-batch permission boundary.
        EmptyBatch("Message Type ori"::"Inventory.CycleCount.Calculate", false);
    end;

    [Test]
    procedure Scenario_AC29b_CycleEmpty()
    begin
        // Story 301, AC29b | Time: WorkDate | Risk: empty-batch permission boundary.
        EmptyBatch("Message Type ori"::"Inventory.CycleCount.Calculate", true);
    end;

    [Test]
    procedure Scenario_AC29a_PhysEmpty()
    begin
        // Story 301, AC29a | Time: WorkDate | Risk: empty-batch permission boundary.
        EmptyBatch("Message Type ori"::"Inventory.PhysInventory.Calculate", false);
    end;

    [Test]
    procedure Scenario_AC29b_PhysEmpty()
    begin
        // Story 301, AC29b | Time: WorkDate | Risk: empty-batch permission boundary.
        EmptyBatch("Message Type ori"::"Inventory.PhysInventory.Calculate", true);
    end;

    [Test]
    procedure Scenario_AC29a_CostEmpty()
    begin
        // Story 301, AC29a | Time: WorkDate | Risk: empty-batch permission boundary.
        EmptyBatch("Message Type ori"::"Inventory.StandardCost.Implement", false);
    end;

    [Test]
    procedure Scenario_AC29b_CostEmpty()
    begin
        // Story 301, AC29b | Time: WorkDate | Risk: empty-batch permission boundary.
        EmptyBatch("Message Type ori"::"Inventory.StandardCost.Implement", true);
    end;

    local procedure Denied(MessageType: Enum "Message Type ori"; SetName: Code[20]; TableName: Text)
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Reservation: Record "Reservation Entry";
        Specification: Record "Tracking Specification";
        Response: JsonObject;
        Req: JsonObject;
        Before: Text;
        ExpectedName: Text;
        SavedLanguage: Integer;
        LanguageId: Integer;
    begin
        Prepare(MessageType, Item, Batch, Req);
        InsertPlaceholder(Batch);
        Before := Snapshot(Batch);
        for LanguageId := 1 to 2 do begin
            Lower(SetName);
            AssertProbes(SetName);
            Run(MessageType, Req, Response, 1033 + (LanguageId - 1) * 6);
            Assert.AreEqual('Error', GetText(Response, 'status'), Format(Response));
            Assert.AreEqual('PermissionDenied', GetText(Response, 'code'), Format(Response));
            SavedLanguage := GlobalLanguage();
            GlobalLanguage(1033 + (LanguageId - 1) * 6);
            case TableName of
                'Item Journal Line':
                    ExpectedName := Line.TableCaption();
                'Reservation Entry':
                    ExpectedName := Reservation.TableCaption();
                'Tracking Specification':
                    ExpectedName := Specification.TableCaption();
            end;
            GlobalLanguage(SavedLanguage);
            Assert.IsTrue(StrPos(GetText(Response, 'error'), ExpectedName) > 0, Format(Response));
            LowerPermissions.SetOutsideO365Scope();
            Assert.AreEqual(Before, Snapshot(Batch), 'Complete journal snapshot is unchanged.');
        end;
        FilterBatch(Batch, Line);
        Assert.AreEqual(1, Line.Count(), 'The placeholder remains the only row.');
    end;

    local procedure EmptyBatch(MessageType: Enum "Message Type ori"; AllowWrite: Boolean)
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Req: JsonObject;
        Response: JsonObject;
        SetName: Code[20];
        Before: Text;
    begin
        Prepare(MessageType, Item, Batch, Req);
        Before := Snapshot(Batch);
        SetName := 'Inv Ph No Three Test';
        if AllowWrite then
            SetName := 'Inv Ph No Reads Test';
        Lower(SetName);
        AssertProbes(SetName);
        Run(MessageType, Req, Response, 1033);
        LowerPermissions.SetOutsideO365Scope();
        if AllowWrite then
            Assert.AreEqual('Success', GetText(Response, 'status'), Format(Response))
        else begin
            Assert.AreEqual('PermissionDenied', GetText(Response, 'code'), Format(Response));
            Assert.IsTrue(StrPos(GetText(Response, 'error'), 'Item Journal Line') > 0, Format(Response));
            Assert.AreEqual(Before, Snapshot(Batch), 'The empty journal remains unchanged.');
        end;
    end;

    local procedure Lower(SetName: Code[20])
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet(SetName);
        if SetName = 'Inv Ph No Reads Test' then
            // Native journal subscribers read this installed Microsoft module; it grants neither tracking table.
            LowerPermissions.AddPermissionSet('Sustainability Read');
    end;

    local procedure AssertProbes(SetName: Code[20])
    var
        Line: Record "Item Journal Line";
        Reservation: Record "Reservation Entry";
        Specification: Record "Tracking Specification";
        Worksheet: Record "Standard Cost Worksheet";
        Item: Record Item;
    begin
        Assert.IsTrue(Line.ReadPermission(), 'Journal read is effective.');
        Assert.AreEqual(not (SetName in ['Inv Ph No Del Test', 'Inv Ph No Three Test']), Line.WritePermission(), 'Effective journal write probe.');
        Assert.AreEqual(SetName in ['Inv Ph No Spec Test', 'Inv Ph No Del Test'], Reservation.ReadPermission(), 'Effective Reservation Entry read probe.');
        Assert.AreEqual(SetName in ['Inv Ph No Res Test', 'Inv Ph No Del Test'], Specification.ReadPermission(), 'Effective Tracking Specification read probe.');
        Assert.IsTrue(Worksheet.ReadPermission() and Worksheet.WritePermission(), 'Worksheet rights retained.');
        Assert.IsTrue(Item.ReadPermission() and Item.WritePermission(), 'Item rights retained.');
    end;

    local procedure Prepare(MessageType: Enum "Message Type ori"; var Item: Record Item; var Batch: Record "Item Journal Batch"; var Req: JsonObject)
    var
        JournalTemplate: Record "Item Journal Template";
        WorksheetName: Record "Standard Cost Worksheet Name";
        Helper: Codeunit "Assembly Order Test Helper";
        SuggestReq: JsonObject;
        Response: JsonObject;
    begin
        if MessageType <> "Message Type ori"::"Inventory.StandardCost.Implement" then begin
            CreateCountedStock(Item, WorkDate());
            CreatePhysicalBatch(Batch);
            Req := Request(Batch, Item."No.");
            exit;
        end;
        InventoryTestLibrary.EnableCosting();
        LibraryInventory.CreateItem(Item);
        Item.Validate("Costing Method", Item."Costing Method"::Standard);
        Item.Validate("Standard Cost", 12);
        Item.Modify(true);
        WorksheetName.Name := CopyStr('X' + Format(CreateGuid(), 0, 4), 1, 10);
        WorksheetName.Insert(true);
        SuggestReq.Add('worksheetName', WorksheetName.Name);
        SuggestReq.Add('itemFilter', Item."No.");
        SuggestReq.Add('adjustmentFactor', 1.25);
        Commit();
        Helper.ProcessMessage("Message Type ori"::"Inventory.StandardCost.Suggest", SuggestReq, Response);
        Assert.AreEqual('Success', GetText(Response, 'status'), Format(Response));
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, JournalTemplate.Type::Revaluation);
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
        Req.Add('worksheetName', WorksheetName.Name);
        Req.Add('journalTemplateName', Batch."Journal Template Name");
        Req.Add('journalBatchName', Batch.Name);
        Req.Add('postingDate', Format(WorkDate(), 0, 9));
        Req.Add('documentNo', 'XPH301');
    end;

    local procedure Snapshot(Batch: Record "Item Journal Batch") Result: Text
    var
        Line: Record "Item Journal Line";
        Ref: RecordRef;
        Field: FieldRef;
        Rows: JsonArray;
        Row: JsonObject;
        Index: Integer;
    begin
        FilterBatch(Batch, Line);
        if Line.FindSet() then
            repeat
                Clear(Row);
                Ref.GetTable(Line);
                for Index := 1 to Ref.FieldCount() do begin
                    Field := Ref.FieldIndex(Index);
                    if Field.Class = FieldClass::Normal then
                        Row.Add(Format(Field.Number, 0, 9), Format(Field.Value, 0, 9));
                end;
                Row.Add('systemId', Format(Line.SystemId, 0, 4));
                Rows.Add(Row);
            until Line.Next() = 0;
        Rows.WriteTo(Result);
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
