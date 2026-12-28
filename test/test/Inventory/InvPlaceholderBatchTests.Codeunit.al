namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Inventory.Counting.Journal;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Tracking;
using Microsoft.Inventory.Setup;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>#301: a batch that holds only BC's blank post-posting placeholder line is empty for Inventory.CycleCount.Calculate and Inventory.PhysInventory.Calculate; every other line keeps the refusal.</summary>
codeunit 97911 "Inv Placeholder Batch Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        InventoryTestLibrary: Codeunit "Inventory Test Library ori";

    /// <summary>AC01-AC03: C on a placeholder-only batch succeeds, removes the placeholder and counts only generated lines.</summary>
    [Test]
    procedure Scenario_AC01_AC03_CycleOk()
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
        Run("Message Type ori"::"Inventory.CycleCount.Calculate", Request(Batch, Item."No."), Response, 1033);
        Assert.AreEqual('Success', GetText(Response, 'status'), Format(Response));
        FilterBatch(Batch, Line);
        Line.SetRange(SystemId, OldId);
        Assert.IsTrue(Line.IsEmpty(), 'The placeholder is gone.');
        FilterBatch(Batch, Line);
        Assert.AreEqual(Line.Count(), GetInteger(Response, 'linesCreated'), 'Only generated lines are counted.');
        Assert.AreEqual(1, Line.Count(), 'One generated line.');
    end;

    /// <summary>AC04-AC06: P on a placeholder-only batch succeeds, removes the placeholder and counts only generated lines.</summary>
    [Test]
    procedure Scenario_AC04_AC06_PhysOk()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Response: JsonObject;
        OldId: Guid;
    begin
        CreateStock(Item);
        CreatePhysicalBatch(Batch);
        OldId := InsertPlaceholder(Batch);
        Run("Message Type ori"::"Inventory.PhysInventory.Calculate", Request(Batch, Item."No."), Response, 1039);
        Assert.AreEqual('Success', GetText(Response, 'status'), Format(Response));
        FilterBatch(Batch, Line);
        Line.SetRange(SystemId, OldId);
        Assert.IsTrue(Line.IsEmpty(), 'The placeholder is gone.');
        FilterBatch(Batch, Line);
        Assert.AreEqual(Line.Count(), GetInteger(Response, 'linesCreated'), 'Only generated lines are counted.');
        Assert.AreEqual(1, Line.Count(), 'One generated line.');
    end;

    /// <summary>AC10/AC11: a line with an Item No. keeps the refusal for C and P.</summary>
    [Test]
    procedure Scenario_AC10_AC11_RealLineRefused()
    var
        Item: Record Item;
    begin
        CreateCountedStock(Item, WorkDate());
        RefuseWith(Item, "Message Type ori"::"Inventory.CycleCount.Calculate", 1, Item."No.");
        RefuseWith(Item, "Message Type ori"::"Inventory.PhysInventory.Calculate", 1, Item."No.");
    end;

    /// <summary>AC13: a blank-item line with a nonzero counted quantity is not a placeholder.</summary>
    [Test]
    procedure Scenario_AC13_QtyRefused()
    var
        Item: Record Item;
    begin
        CreateCountedStock(Item, WorkDate());
        RefuseWith(Item, "Message Type ori"::"Inventory.CycleCount.Calculate", 2, '');
        RefuseWith(Item, "Message Type ori"::"Inventory.PhysInventory.Calculate", 2, '');
    end;

    /// <summary>AC15: a blank zero line with a Lot No. is not a placeholder.</summary>
    [Test]
    procedure Scenario_AC15_LotRefused()
    var
        Item: Record Item;
    begin
        CreateCountedStock(Item, WorkDate());
        RefuseWith(Item, "Message Type ori"::"Inventory.CycleCount.Calculate", 3, '');
    end;

    /// <summary>AC16/AC19a: a blank zero line with a linked Reservation Entry is refused and the entry stays.</summary>
    [Test]
    procedure Scenario_AC16_AC19a_ReservationLinkRefused()
    var
        Item: Record Item;
        Reservation: Record "Reservation Entry";
        Before: Integer;
    begin
        CreateCountedStock(Item, WorkDate());
        RefuseWith(Item, "Message Type ori"::"Inventory.CycleCount.Calculate", 4, '');
        Reservation.SetRange("Source Type", Database::"Item Journal Line");
        Reservation.SetRange("Source Ref. No.", 10000);
        Reservation.SetRange("Reservation Status", Reservation."Reservation Status"::Prospect);
        Before := Reservation.Count();
        Assert.IsTrue(Before >= 1, 'The linked Reservation Entry is unchanged.');
    end;

    /// <summary>AC17/AC19b: a blank zero line with a linked Tracking Specification is refused and the row stays.</summary>
    [Test]
    procedure Scenario_AC17_AC19b_SpecLinkRefused()
    var
        Item: Record Item;
        Specification: Record "Tracking Specification";
    begin
        CreateCountedStock(Item, WorkDate());
        RefuseWith(Item, "Message Type ori"::"Inventory.CycleCount.Calculate", 5, '');
        Specification.SetRange("Source Type", Database::"Item Journal Line");
        Specification.SetRange("Source Ref. No.", 10000);
        Assert.IsTrue(not Specification.IsEmpty(), 'The linked Tracking Specification is unchanged.');
    end;

    /// <summary>AC37: an invalid postingDate on a placeholder-only batch keeps the placeholder.</summary>
    [Test]
    procedure Scenario_AC37_BadDateKeepsPlaceholder()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Req: JsonObject;
        Response: JsonObject;
        OldId: Guid;
    begin
        CreateCountedStock(Item, WorkDate());
        CreatePhysicalBatch(Batch);
        OldId := InsertPlaceholder(Batch);
        Req := Request(Batch, Item."No.");
        Req.Replace('postingDate', 'not-a-date');
        Run("Message Type ori"::"Inventory.CycleCount.Calculate", Req, Response, 1033);
        Assert.AreEqual('Error', GetText(Response, 'status'), 'The bad date is refused.');
        FilterBatch(Batch, Line);
        Line.SetRange(SystemId, OldId);
        Assert.IsFalse(Line.IsEmpty(), 'The placeholder is kept.');
    end;

    [Test]
    procedure Scenario_AC30_CycleFail()
    begin
        // Story 301, AC30 | Time: WorkDate | Risk: native transaction rollback.
        VerifyRollback("Message Type ori"::"Inventory.CycleCount.Calculate", true);
    end;

    [Test]
    procedure Scenario_AC31_PhysFail()
    begin
        // Story 301, AC31 | Time: WorkDate | Risk: native transaction rollback.
        VerifyRollback("Message Type ori"::"Inventory.PhysInventory.Calculate", true);
    end;

    [Test]
    procedure Scenario_AC34_CycleRollback()
    begin
        // Story 301, AC34 | Time: WorkDate | Risk: native transaction rollback.
        VerifyRollback("Message Type ori"::"Inventory.CycleCount.Calculate", false);
    end;

    [Test]
    procedure Scenario_AC35_PhysRollback()
    begin
        // Story 301, AC35 | Time: WorkDate | Risk: native transaction rollback.
        VerifyRollback("Message Type ori"::"Inventory.PhysInventory.Calculate", false);
    end;

    local procedure VerifyRollback(MessageType: Enum "Message Type ori"; NativeFailure: Boolean)
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Failure: Codeunit "Inv Calc Failure Test ori";
        Response: JsonObject;
        Before: Text;
        ItemBefore: Text;
        OldId: Guid;
    begin
        CreateCountedStock(Item, WorkDate());
        CreatePhysicalBatch(Batch);
        OldId := InsertPlaceholder(Batch);
        Before := Snapshot(Batch);
        ItemBefore := RecordSnapshot(Item.RecordId);
        Commit();
        if NativeFailure then begin
            Failure.SetPlaceholder(OldId);
            BindSubscription(Failure);
            Run(MessageType, Request(Batch, Item."No."), Response, 1033);
            UnbindSubscription(Failure);
            Assert.IsTrue(Failure.WasReached(), 'Native generation was reached after deletion.');
            Assert.AreEqual('Error', GetText(Response, 'status'), Format(Response));
            Assert.IsTrue(StrPos(Format(Response), 'Owned calculation failure after placeholder cleanup.') > 0, Format(Response));
        end else begin
            asserterror RunThenRollback(MessageType, Request(Batch, Item."No."), OldId);
            Assert.ExpectedError('Owned caller rollback after successful calculation.');
        end;
        Assert.AreEqual(Before, Snapshot(Batch), 'Full journal snapshot, including old SystemId, restored.');
        Assert.AreEqual(ItemBefore, RecordSnapshot(Item.RecordId), 'Counting dates and all item fields restored.');
    end;

    local procedure RunThenRollback(MessageType: Enum "Message Type ori"; Req: JsonObject; OldId: Guid)
    var
        OldLine: Record "Item Journal Line";
        Library: Codeunit "Inventory Test Library ori";
        Response: JsonObject;
    begin
        Response := Library.ExecuteType(MessageType, '', Req, true);
        Assert.AreEqual('Success', GetText(Response, 'status'), Format(Response));
        Assert.AreEqual(1, GetInteger(Response, 'linesCreated'), 'Generated line observed before rollback.');
        Assert.IsFalse(OldLine.GetBySystemId(OldId), 'Placeholder deletion observed before rollback.');
        Error('Owned caller rollback after successful calculation.');
    end;

    [Test]
    procedure Help_CycleCalc_PlaceholderAndPermissionDenied()
    begin
        // Story 301, AC42a | Time: none | Risk: bilingual permission guidance.
        VerifyHelp("Message Type ori"::"Inventory.CycleCount.Calculate", false);
    end;

    [Test]
    procedure Help_PhysCalc_PlaceholderAndPermissionDenied()
    begin
        // Story 301, AC42b | Time: none | Risk: bilingual permission guidance.
        VerifyHelp("Message Type ori"::"Inventory.PhysInventory.Calculate", false);
    end;

    [Test]
    procedure Help_StdCostImplement_PlaceholderAndPermissionDenied()
    begin
        // Story 301, AC42c | Time: none | Risk: bilingual permission guidance.
        VerifyHelp("Message Type ori"::"Inventory.StandardCost.Implement", true);
    end;

    [Test]
    procedure Help_Suggest_DoesNotAdvertisePlaceholderErrors()
    var
        Contract: Interface "Msg Contract ori";
        Errors: JsonArray;
        TextValue: Text;
    begin
        // Story 301, review 7445752349 finding 4 | Time: none | Risk: shared contract scope.
        Contract := "Message Type ori"::"Inventory.StandardCost.Suggest";
        Contract.GetErrors(Errors);
        Errors.WriteTo(TextValue);
        Assert.AreEqual(0, StrPos(TextValue, 'Reservation Entry'), 'Suggest never classifies a journal.');
        Assert.AreEqual(0, StrPos(TextValue, 'Tracking Specification'), 'Suggest has no tracking safety probes.');
        Assert.AreEqual(0, StrPos(TextValue, 'Item Journal Line'), 'Suggest has no journal gate.');
    end;

    local procedure VerifyHelp(MessageType: Enum "Message Type ori"; NotesTranslated: Boolean)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: Interface "Msg Contract ori";
        Result: JsonObject;
        Errors: JsonArray;
        Notes: Text;
        ErrorText: Text;
        SavedLanguage: Integer;
        Index: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        Contract := MessageType;
        for Index := 1 to 2 do begin
            GlobalLanguage(1033 + (Index - 1) * 6);
            Assert.IsTrue(ContractMgt.GetContract(MessageType, Result), 'Public contract is available at both LCIDs.');
            Assert.AreEqual(1033 + (Index - 1) * 6, GlobalLanguage(), 'Contract restores caller language.');
            // Foundation intentionally normalizes public contract chapters to English (#777/#1239).
            Assert.IsTrue(StrPos(Format(Result), 'placeholder') > 0, 'Public contract declares the exception.');
            Contract.GetNotes(Notes);
            Contract.GetErrors(Errors);
            Errors.WriteTo(ErrorText);
            Assert.IsTrue(StrPos(ErrorText, 'PermissionDenied') > 0, 'PermissionDenied is documented.');
            Assert.IsTrue(StrPos(ErrorText, 'Reservation Entry') > 0, 'Reservation read is documented.');
            Assert.IsTrue(StrPos(ErrorText, 'Tracking Specification') > 0, 'Tracking read is documented.');
            Assert.IsTrue(StrPos(ErrorText, 'Item Journal Line') > 0, 'Journal write is documented.');
            // Locked help notes are English at both LCIDs; notes that still have a translation follow the session language.
            if (Index = 2) and NotesTranslated then begin
                Assert.IsTrue(StrPos(Notes, 'stoðlín') > 0, 'Icelandic placeholder explanation.');
                Assert.IsTrue(StrPos(Notes, 'Tóm keyrsla sleppur við þessar viðbótarathuganir') > 0, Notes);
                Assert.IsTrue(StrPos(Notes, 'Allar keyrslur krefjast enn skrifheimildar') > 0, Notes);
            end else begin
                Assert.IsTrue(StrPos(Notes, 'An empty batch avoids these additional tracking-read checks.') > 0, Notes);
                Assert.IsTrue(StrPos(Notes, 'Every batch still requires the existing Item Journal Line write permission') > 0, Notes);
            end;
        end;
        GlobalLanguage(SavedLanguage);
    end;

    local procedure RecordSnapshot(Id: RecordId) Result: Text
    var
        Ref: RecordRef;
        Field: FieldRef;
        Row: JsonObject;
        Index: Integer;
    begin
        Ref.Get(Id);
        for Index := 1 to Ref.FieldCount() do begin
            Field := Ref.FieldIndex(Index);
            if Field.Class = FieldClass::Normal then
                Row.Add(Format(Field.Number, 0, 9), Format(Field.Value, 0, 9));
        end;
        Row.WriteTo(Result);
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

    local procedure RefuseWith(Item: Record Item; MessageType: Enum "Message Type ori"; Kind: Integer; ItemNo: Code[20])
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Response: JsonObject;
        Count: Integer;
    begin
        CreatePhysicalBatch(Batch);
        InsertRefusedLine(Batch, Kind, ItemNo);
        FilterBatch(Batch, Line);
        Count := Line.Count();
        Run(MessageType, Request(Batch, Item."No."), Response, 1033);
        Assert.AreEqual('Error', GetText(Response, 'status'), Format(Response));
        Assert.AreEqual('PreconditionFailed', GetText(Response, 'code'), 'Stable code.');
        Assert.AreEqual('batchName', GetText(Response, 'parameter'), 'Names batchName.');
        Assert.AreEqual(Count, Line.Count(), 'No line was written or deleted.');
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

    local procedure InsertRefusedLine(Batch: Record "Item Journal Batch"; Kind: Integer; ItemNo: Code[20])
    var
        Line: Record "Item Journal Line";
        Reservation: Record "Reservation Entry";
        Specification: Record "Tracking Specification";
        EntryNo: Integer;
    begin
        InsertPlaceholder(Batch);
        Line.Get(Batch."Journal Template Name", Batch.Name, 10000);
        case Kind of
            1:
                Line."Item No." := ItemNo;
            2:
                Line."Qty. (Phys. Inventory)" := 1;
            3:
                Line."Lot No." := 'LOT301';
            4:
                begin
                    if Reservation.FindLast() then;
                    EntryNo := Reservation."Entry No." + 1;
                    Clear(Reservation);
                    Reservation.Init();
                    Reservation."Entry No." := EntryNo;
                    Reservation.Positive := true;
                    Reservation.SetSource(Database::"Item Journal Line", Line."Entry Type".AsInteger(), Line."Journal Template Name", Line."Line No.", Line."Journal Batch Name", 0);
                    Reservation."Reservation Status" := Reservation."Reservation Status"::Prospect;
                    Reservation.Insert();
                    Clear(Reservation);
                    Line.SetReservEntrySourceFilters(Reservation, false);
                    Assert.IsFalse(Reservation.IsEmpty(), 'Seeded Reservation Entry matches the native source filter.');
                end;
            5:
                begin
                    if Specification.FindLast() then
                        Specification."Entry No." += 1
                    else
                        Specification."Entry No." := 1;
                    Specification."Source Type" := Database::"Item Journal Line";
                    Specification."Source Subtype" := Line."Entry Type".AsInteger();
                    Specification."Source ID" := Line."Journal Template Name";
                    Specification."Source Batch Name" := Line."Journal Batch Name";
                    Specification."Source Ref. No." := Line."Line No.";
                    Specification.Insert();
                end;
        end;
        Line.Modify();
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
