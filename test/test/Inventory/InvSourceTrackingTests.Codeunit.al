namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Tracking;
using Microsoft.Inventory.Transfer;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.History;
using Microsoft.Sales.Document;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>Exercises native source tracking with independently created purchase lines and tracking data.</summary>
codeunit 96974 "Inv. Source Tracking Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryPurchase: Codeunit "Library - Purchase";
        LibraryUtility: Codeunit "Library - Utility";
        TestLibrary: Codeunit "Inventory Test Library ori";

    /// <summary>Assignment belongs to the source line and never inserts a persistent tracking specification.</summary>
    [Test]
    procedure AssignLotUsesSourceReservationAndNoPersistentSpecification()
    var
        PurchaseLine: Record "Purchase Line";
        ReservationEntry: Record "Reservation Entry";
        TrackingSpecification: Record "Tracking Specification";
        Request: JsonObject;
        Response: JsonObject;
        CountBefore: Integer;
    begin
        CreatePurchaseLine(PurchaseLine, false);
        CountBefore := TrackingSpecification.Count();
        Request := AssignmentRequest(PurchaseLine, 'LOT-A', '', 2);

        ExecuteTracking(Request, false, Response);

        AssertStatus(Response, 'Success');
        FilterSourceEntries(PurchaseLine, ReservationEntry);
        Assert.AreEqual(1, ReservationEntry.Count(), 'One source-bound tracking entry.');
        ReservationEntry.FindFirst();
        Assert.AreEqual('LOT-A', ReservationEntry."Lot No.", 'Assigned lot.');
        Assert.AreEqual(2, ReservationEntry."Quantity (Base)", 'Assigned purchase quantity.');
        Assert.AreEqual(CountBefore, TrackingSpecification.Count(), 'No direct persistent tracking specification insert.');
    end;

    /// <summary>Serial quantity validation refuses multiple units before native writes.</summary>
    [Test]
    procedure SerialQuantityTwoIsRefusedWithoutWrites()
    var
        PurchaseLine: Record "Purchase Line";
        ReservationEntry: Record "Reservation Entry";
        Response: JsonObject;
    begin
        CreatePurchaseLine(PurchaseLine, true);

        ExecuteTracking(AssignmentRequest(PurchaseLine, '', 'SERIAL-A', 2), false, Response);

        AssertStatus(Response, 'Error');
        FilterSourceEntries(PurchaseLine, ReservationEntry);
        Assert.IsTrue(ReservationEntry.IsEmpty(), 'Invalid serial quantity creates no tracking.');
    end;

    /// <summary>A later invalid row prevents assignment of earlier valid rows.</summary>
    [Test]
    procedure InvalidSecondEntryLeavesSourceUnchanged()
    var
        PurchaseLine: Record "Purchase Line";
        ReservationEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        Entries: JsonArray;
        Entry: JsonObject;
        Token: JsonToken;
    begin
        CreatePurchaseLine(PurchaseLine, false);
        Request := AssignmentRequest(PurchaseLine, 'LOT-A', '', 1);
        Request.Get('entries', Token);
        Entries := Token.AsArray();
        Entry.Add('serialNo', 'SERIAL-B');
        Entry.Add('quantity', 2);
        Entries.Add(Entry);
        Request.Replace('entries', Entries);

        ExecuteTracking(Request, false, Response);

        AssertStatus(Response, 'Error');
        FilterSourceEntries(PurchaseLine, ReservationEntry);
        Assert.IsTrue(ReservationEntry.IsEmpty(), 'Validation is complete before the first assignment.');
    end;

    /// <summary>An entry belonging to another line cannot be removed.</summary>
    [Test]
    procedure DeleteRejectsEntryFromDifferentSource()
    var
        PurchaseLine: Record "Purchase Line";
        OtherLine: Record "Purchase Line";
        ReservationEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreatePurchaseLine(PurchaseLine, false);
        CreatePurchaseLine(OtherLine, false);
        ExecuteTracking(AssignmentRequest(PurchaseLine, 'LOT-A', '', 2), false, Response);
        AssertStatus(Response, 'Success');
        FilterSourceEntries(PurchaseLine, ReservationEntry);
        ReservationEntry.FindFirst();
        Request.Add('source', SourceObject(OtherLine));
        Request.Add('entryNo', ReservationEntry."Entry No.");

        ExecuteTracking(Request, true, Response);

        AssertStatus(Response, 'Error');
        Assert.AreEqual(1, ReservationEntry.Count(), 'Foreign source entry must remain.');
    end;

    /// <summary>Deleting one entry preserves tracking belonging to a different lot on the same line.</summary>
    [Test]
    procedure DeleteSelectedEntryPreservesOtherTracking()
    var
        PurchaseLine: Record "Purchase Line";
        ReservationEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreatePurchaseLine(PurchaseLine, false);
        ExecuteTracking(AssignmentRequest(PurchaseLine, 'LOT-A', '', 2), false, Response);
        AssertStatus(Response, 'Success');
        ExecuteTracking(AssignmentRequest(PurchaseLine, 'LOT-B', '', 3), false, Response);
        AssertStatus(Response, 'Success');
        FilterSourceEntries(PurchaseLine, ReservationEntry);
        ReservationEntry.SetRange("Lot No.", 'LOT-A');
        ReservationEntry.FindFirst();
        Request.Add('source', SourceObject(PurchaseLine));
        Request.Add('entryNo', ReservationEntry."Entry No.");

        ExecuteTracking(Request, true, Response);

        AssertStatus(Response, 'Success');
        Assert.IsTrue(ReservationEntry.IsEmpty(), 'Selected lot is removed.');
        ReservationEntry.SetRange("Lot No.", 'LOT-B');
        ReservationEntry.FindFirst();
        Assert.AreEqual(3, ReservationEntry."Quantity (Base)", 'Other lot remains unchanged.');
    end;

    /// <summary>Omitting entry numbers removes all unposted tracking belonging to the selected source.</summary>
    [Test]
    procedure Scenario_AC03_OmittedEntryNumbersRemovesSourceTracking()
    var
        PurchaseLine: Record "Purchase Line";
        ReservationEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreatePurchaseLine(PurchaseLine, false);
        ExecuteTracking(AssignmentRequest(PurchaseLine, 'LOT-A', '', 2), false, Response);
        AssertStatus(Response, 'Success');
        Request.Add('source', SourceObject(PurchaseLine));
        

        ExecuteTracking(Request, true, Response);

        AssertStatus(Response, 'Success');
        FilterSourceEntries(PurchaseLine, ReservationEntry);
        Assert.IsTrue(ReservationEntry.IsEmpty(), 'Omitting entry numbers removes the selected source tracking.');
    end;

    /// <summary>Sales tracking uses a self-posted lot and deletes only pending demand tracking.</summary>
    [Test]
    procedure SalesTrackingRoundTrip()
    var
        PurchaseLine: Record "Purchase Line";
        Header: Record "Sales Header";
        Line: Record "Sales Line";
        LibrarySales: Codeunit "Library - Sales";
    begin
        CreatePurchaseLine(PurchaseLine, false);
        PostTrackedReceipt(PurchaseLine, 10);
        LibrarySales.CreateSalesHeader(Header, Header."Document Type"::Order, '');
        LibrarySales.CreateSalesLine(Line, Header, Line.Type::Item, PurchaseLine."No.", 10);

        AssertTrackingRoundTrip(GenericSource('SalesLine', Line.SystemId), Database::"Sales Line", Line."Document No.", Line."Line No.", false);
    end;

    /// <summary>Transfer tracking uses real locations and self-posted stock through the native transfer run mode.</summary>
    [Test]
    procedure TransferTrackingRoundTrip()
    var
        PurchaseLine: Record "Purchase Line";
        FromLocation: Record Location;
        ToLocation: Record Location;
        TransitLocation: Record Location;
        Header: Record "Transfer Header";
        Line: Record "Transfer Line";
        LibraryWarehouse: Codeunit "Library - Warehouse";
        Source: JsonObject;
    begin
        CreatePurchaseLine(PurchaseLine, false);
        LibraryWarehouse.CreateTransferLocations(FromLocation, ToLocation, TransitLocation);
        PurchaseLine.Validate("Location Code", FromLocation.Code);
        PurchaseLine.Modify(true);
        PostTrackedReceipt(PurchaseLine, 10);
        LibraryInventory.CreateTransferHeader(Header, FromLocation.Code, ToLocation.Code, TransitLocation.Code);
        LibraryInventory.CreateTransferLine(Header, Line, PurchaseLine."No.", 10);
        Source := GenericSource('TransferLine', Line.SystemId);
        Source.Add('transferDirection', 'Outbound');

        AssertTrackingRoundTrip(Source, Database::"Transfer Line", Line."Document No.", Line."Line No.", false);
    end;

    /// <summary>Removing unposted purchase tracking after a partial receipt cannot undo the posted lot quantity.</summary>
    [Test]
    procedure PartialReceiptDeletePreservesPostedLedger()
    var
        PurchaseLine: Record "Purchase Line";
        Ledger: Record "Item Ledger Entry";
        Entry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreatePurchaseLine(PurchaseLine, false);
        PostTrackedReceipt(PurchaseLine, 4);
        Request.Add('source', SourceObject(PurchaseLine));
        Ledger.SetRange("Item No.", PurchaseLine."No.");
        Ledger.SetRange("Lot No.", 'ROUND-LOT');
        Ledger.CalcSums(Quantity);
        Assert.AreEqual(4, Ledger.Quantity, 'Fixture really posted a partial receipt.');
        FilterSourceEntries(PurchaseLine, Entry);
        Entry.CalcSums("Quantity (Base)");
        Assert.AreEqual(6, Entry."Quantity (Base)", 'Six tracked units remain pending.');

        Entry.FindFirst();
        Request.Add('entryNo', Entry."Entry No.");
        ExecuteTracking(Request, true, Response);

        AssertStatus(Response, 'Success');
        Assert.IsTrue(Entry.IsEmpty(), 'Only pending purchase tracking was removed.');
        Ledger.CalcSums(Quantity);
        Assert.AreEqual(4, Ledger.Quantity, 'Deleting pending tracking cannot change posted inventory.');
    end;

    /// <summary>The supported single-entry API round-trips lot and serial source tracking in both runtime languages.</summary>
    [Test]
    procedure BilingualLotAndSerialRoundTrip()
    var
        SavedLanguage: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        AssertPublicRoundTrip(false);
        AssertPublicRoundTrip(true);
        GlobalLanguage(1039);
        AssertPublicRoundTrip(false);
        AssertPublicRoundTrip(true);
        GlobalLanguage(SavedLanguage);
    end;

    local procedure AssertPublicRoundTrip(Serial: Boolean)
    var
        Line: Record "Purchase Line";
        TempArgument: Record "Message Argument ori" temporary;
        TrackingRead: Codeunit "Inventory Tracking Read ori";
        Request: JsonObject;
        Response: JsonObject;
        ReadRequest: JsonObject;
        DeleteRequest: JsonObject;
        Token: JsonToken;
        Rows: JsonArray;
        Row: JsonObject;
        EntryNo: Integer;
    begin
        CreatePurchaseLine(Line, Serial);
        Request.Add('source', SourceObject(Line));
        Request.Add('itemNo', Line."No.");
        Request.Add('quantity', 1);
        if Serial then
            Request.Add('serialNo', 'SERIAL-ROUND')
        else begin
            Request.Add('lotNo', 'LOT-ROUND');
            Request.Add('packageNo', 'PACKAGE-ROUND');
        end;
        ExecuteTracking(Request, false, Response);
        AssertStatus(Response, 'Success');
        Assert.IsTrue(Response.Get('entryNo', Token), 'Single-entry compatibility response includes the native reservation entry.');
        EntryNo := Token.AsValue().AsInteger();
        Assert.IsTrue(EntryNo > 0, 'Native entry allocation never returns zero.');
        ReadRequest.Add('source', SourceObject(Line));
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(ReadRequest);
        TrackingRead.ReadTracking(TempArgument);
        Response := TempArgument.GetResponseJson();
        AssertStatus(Response, 'Success');
        Response.Get('trackingLines', Token);
        Rows := Token.AsArray();
        Assert.AreEqual(1, Rows.Count(), 'Exactly the assigned tracking entry is visible.');
        Rows.Get(0, Token);
        Row := Token.AsObject();
        Row.Get('entryNo', Token);
        Assert.AreEqual(EntryNo, Token.AsValue().AsInteger(), 'Readback identifies the created native entry.');
        DeleteRequest.Add('source', SourceObject(Line));
        DeleteRequest.Add('entryNo', EntryNo);
        ExecuteTracking(DeleteRequest, true, Response);
        AssertStatus(Response, 'Success');
        TempArgument.SetRequestJson(ReadRequest);
        TrackingRead.ReadTracking(TempArgument);
        Response := TempArgument.GetResponseJson();
        AssertStatus(Response, 'Error');
        Response.Get('code', Token);
        Assert.AreEqual('RecordNotFound', Token.AsValue().AsText(), 'Deleted pending tracking is absent.');
    end;

    /// <summary>The optional old item key cannot redirect tracking away from the explicitly selected line.</summary>
    [Test]
    procedure ItemMismatchDoesNotWrite()
    var
        Line: Record "Purchase Line";
        Entry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreatePurchaseLine(Line, false);
        Request := AssignmentRequest(Line, 'MISMATCH', '', 1);
        Request.Add('itemNo', 'OTHER-ITEM');
        ExecuteTracking(Request, false, Response);
        AssertStatus(Response, 'Error');
        FilterSourceEntries(Line, Entry);
        Assert.IsTrue(Entry.IsEmpty(), 'Mismatch refused before native tracking.');
    end;

    /// <summary>An unavailable receipt undo never appears as enabled, even when the caller can post.</summary>
    [Test]
    procedure ReceiptUndoRemainsDisabledCompatibilityIdentifier()
    var
        ReceiptUndo: Codeunit "Transf Undo Rcpt Impl ori";
        Contract: JsonObject;
    begin
        Assert.IsFalse(ReceiptUndo.IsEnabled(), 'The unavailable receipt undo is excluded from the active roster.');
        Assert.IsTrue(ReceiptUndo.GetEffect(Contract), 'Released interface remains available for compatibility.');
    end;

    /// <summary>Two lots with different expiration dates on a purchase line reach the item ledger, and a later sale posts without a lot.</summary>
    [Test]
    procedure Scenario423_AC05_AC07_PurchaseLineExpirationDates()
    var
        Item: Record Item;
        Line: Record "Purchase Line";
    begin
        CreateExpiryPurchase(Item, Line);
        AssertStatus(AssignExpiryLots(SourceObject(Line), true), 'Success');
        AssertExpiryReservations(Item."No.", Database::"Purchase Line");

        ReceiveCurrentTracking(Line, 10);

        AssertExpiryLedger(Item."No.");
        AssertSaleWithoutLot(Item);
    end;

    /// <summary>The same on an item journal purchase line.</summary>
    [Test]
    procedure Scenario423_AC05_AC07_ItemJournalExpirationDates()
    var
        Item: Record Item;
        Line: Record "Item Journal Line";
    begin
        CreateExpiryJournal(Item, Line);
        AssertStatus(AssignExpiryLots(GenericSource('ItemJournalLine', Line.SystemId), true), 'Success');
        AssertExpiryReservations(Item."No.", Database::"Item Journal Line");

        LibraryInventory.PostItemJournalLine(Line."Journal Template Name", Line."Journal Batch Name");

        AssertExpiryLedger(Item."No.");
        AssertSaleWithoutLot(Item);
    end;

    /// <summary>Without expirationDate the assignment succeeds and the receipt stops; delete, assign with dates and post.</summary>
    [Test]
    procedure Scenario423_AC06_PurchaseWithoutExpirationDate()
    var
        Item: Record Item;
        Line: Record "Purchase Line";
        TrackingSpecification: Record "Tracking Specification";
    begin
        CreateExpiryPurchase(Item, Line);
        AssertStatus(AssignExpiryLots(SourceObject(Line), false), 'Success');
        AssertExcess(AssignExpiryLots(SourceObject(Line), true), 'entries', 0);
        Commit();

        asserterror ReceiveCurrentTracking(Line, 10);
        Assert.ExpectedError(TrackingSpecification.FieldCaption("Expiration Date"));

        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        RecoverWithDates(SourceObject(Line));
        ReceiveCurrentTracking(Line, 10);
        AssertExpiryLedger(Item."No.");
    end;

    /// <summary>The same refusal and recovery on the item journal line.</summary>
    [Test]
    procedure Scenario423_AC06_ItemJournalWithoutExpirationDate()
    var
        Item: Record Item;
        Line: Record "Item Journal Line";
        TrackingSpecification: Record "Tracking Specification";
    begin
        CreateExpiryJournal(Item, Line);
        AssertStatus(AssignExpiryLots(GenericSource('ItemJournalLine', Line.SystemId), false), 'Success');
        Commit();

        asserterror LibraryInventory.PostItemJournalLine(Line."Journal Template Name", Line."Journal Batch Name");
        Assert.ExpectedError(TrackingSpecification.FieldCaption("Expiration Date"));

        RecoverWithDates(GenericSource('ItemJournalLine', Line.SystemId));
        LibraryInventory.PostItemJournalLine(Line."Journal Template Name", Line."Journal Batch Name");
        AssertExpiryLedger(Item."No.");
    end;

    /// <summary>Search words, short description and the two help examples, in English and Icelandic.</summary>
    [Test]
    procedure Scenario423_AC03_AC04_SearchWordsAndExamples()
    var
        Implementation: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        Contract: Interface "Msg Contract ori";
        Examples: JsonArray;
        ExamplesText: Text;
        Notes: Text;
        SavedLanguage: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        Implementation := "Message Type ori"::"Inventory.Tracking.Assign";
        Discovery := "Message Type ori"::"Inventory.Tracking.Assign";
        Contract := "Message Type ori"::"Inventory.Tracking.Assign";

        GlobalLanguage(1033);
        AssertContainsAll(Discovery.GetKeywords(), 'expiration date|expiry|best before|lot on purchase receipt|lot on item journal');
        AssertContainsAll(Implementation.GetDescription(), 'expiration dates');
        GlobalLanguage(1039);
        AssertContainsAll(Discovery.GetKeywords(), 'fyrningardagsetning|síðasti neysludagur|best fyrir|lota við móttöku|lota á birgðabókarlínu');
        AssertContainsAll(Implementation.GetDescription(), 'fyrningardagsetning');

        Contract.GetExamples(Examples);
        Examples.WriteTo(ExamplesText);
        AssertContainsAll(ExamplesText, 'Two lots with different expiration dates on one purchase line|on an item journal line|2027-03-31|2027-06-30|ItemJournalLine');
        Contract.GetNotes(Notes);
        AssertContainsAll(Notes, 'posting the inbound purchase or item journal line stops|Inventory.Tracking.Delete, assign again with expirationDate');
        GlobalLanguage(SavedLanguage);
    end;

    local procedure AssertContainsAll(Value: Text; Phrases: Text)
    var
        Phrase: Text;
    begin
        foreach Phrase in Phrases.Split('|') do
            Assert.IsTrue(Value.Contains(Phrase), Phrase + ' is missing in: ' + Value);
    end;

    local procedure CreateExpiryItem(var Item: Record Item)
    var
        ItemTrackingCode: Record "Item Tracking Code";
    begin
        RemoveOrphanEntryRelations();
        LibraryInventory.CreateItemTrackingCode(ItemTrackingCode);
        ItemTrackingCode.Validate("Use Expiration Dates", true);
        ItemTrackingCode.Validate("Man. Expir. Date Entry Reqd.", true);
        ItemTrackingCode.Validate("Lot Specific Tracking", false);
        ItemTrackingCode.Validate("Lot Purchase Inbound Tracking", true);
        ItemTrackingCode.Modify(true);
        LibraryInventory.CreateItem(Item);
        Item.Validate("Item Tracking Code", ItemTrackingCode.Code);
        Item.Modify(true);
    end;

    local procedure CreateExpiryPurchase(var Item: Record Item; var Line: Record "Purchase Line")
    var
        Header: Record "Purchase Header";
    begin
        CreateExpiryItem(Item);
        LibraryPurchase.CreatePurchHeader(Header, Header."Document Type"::Order, '');
        LibraryPurchase.CreatePurchaseLine(Line, Header, Line.Type::Item, Item."No.", 10);
    end;

    local procedure CreateExpiryJournal(var Item: Record Item; var Line: Record "Item Journal Line")
    var
        JournalTemplate: Record "Item Journal Template";
        Batch: Record "Item Journal Batch";
    begin
        CreateExpiryItem(Item);
        LibraryInventory.CreateItemJournalTemplate(JournalTemplate);
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
        LibraryInventory.CreateItemJournalLine(Line, Batch."Journal Template Name", Batch.Name, Line."Entry Type"::Purchase, Item."No.", 10);
    end;

    local procedure AssignExpiryLots(Source: JsonObject; WithDates: Boolean): JsonObject
    var
        Request: JsonObject;
        Entries: JsonArray;
        First: JsonObject;
        Second: JsonObject;
    begin
        First := TrackingObject('EXP-A', '', 4);
        Second := TrackingObject('EXP-B', '', 6);
        if WithDates then begin
            First.Add('expirationDate', Format(ExpiryDate(1), 0, 9));
            Second.Add('expirationDate', Format(ExpiryDate(2), 0, 9));
        end;
        Entries.Add(First);
        Entries.Add(Second);
        Request.Add('source', Source);
        Request.Add('entries', Entries);
        exit(TestLibrary.ExecuteType("Message Type ori"::"Inventory.Tracking.Assign", '', Request, false));
    end;

    local procedure RecoverWithDates(Source: JsonObject)
    var
        Request: JsonObject;
        Response: JsonObject;
    begin
        Request.Add('source', Source);
        Response := TestLibrary.ExecuteType("Message Type ori"::"Inventory.Tracking.Delete", '', Request, false);
        AssertStatus(Response, 'Success');
        AssertStatus(AssignExpiryLots(Source, true), 'Success');
    end;

    local procedure ExpiryDate(Index: Integer): Date
    begin
        exit(WorkDate() + 100 * Index);
    end;

    local procedure AssertExpiryReservations(ItemNo: Code[20]; SourceTable: Integer)
    var
        Entry: Record "Reservation Entry";
    begin
        Entry.SetRange("Item No.", ItemNo);
        Entry.SetRange("Source Type", SourceTable);
        Assert.AreEqual(2, Entry.Count(), 'Two tracking entries.');
        Entry.SetRange("Lot No.", 'EXP-A');
        Entry.FindFirst();
        Assert.AreEqual(4, Entry."Quantity (Base)", 'First lot quantity.');
        Assert.AreEqual(ExpiryDate(1), Entry."Expiration Date", 'First lot date.');
        Entry.SetRange("Lot No.", 'EXP-B');
        Entry.FindFirst();
        Assert.AreEqual(6, Entry."Quantity (Base)", 'Second lot quantity.');
        Assert.AreEqual(ExpiryDate(2), Entry."Expiration Date", 'Second lot date.');
    end;

    local procedure AssertExpiryLedger(ItemNo: Code[20])
    var
        Ledger: Record "Item Ledger Entry";
    begin
        Ledger.SetRange("Item No.", ItemNo);
        Ledger.SetRange("Lot No.", 'EXP-A');
        Ledger.FindFirst();
        Assert.AreEqual(4, Ledger.Quantity, 'First lot quantity posted.');
        Assert.AreEqual(ExpiryDate(1), Ledger."Expiration Date", 'First lot date posted.');
        Ledger.SetRange("Lot No.", 'EXP-B');
        Ledger.FindFirst();
        Assert.AreEqual(6, Ledger.Quantity, 'Second lot quantity posted.');
        Assert.AreEqual(ExpiryDate(2), Ledger."Expiration Date", 'Second lot date posted.');
    end;

    local procedure AssertSaleWithoutLot(Item: Record Item)
    var
        Header: Record "Sales Header";
        Line: Record "Sales Line";
        Ledger: Record "Item Ledger Entry";
        LibrarySales: Codeunit "Library - Sales";
    begin
        LibrarySales.CreateSalesHeader(Header, Header."Document Type"::Order, '');
        LibrarySales.CreateSalesLine(Line, Header, Line.Type::Item, Item."No.", 1);
        LibrarySales.PostSalesDocument(Header, true, false);
        Ledger.SetRange("Item No.", Item."No.");
        Ledger.SetRange("Entry Type", Ledger."Entry Type"::Sale);
        Ledger.FindFirst();
        Assert.AreEqual(-1, Ledger.Quantity, 'Sale posted.');
        Assert.AreEqual('', Ledger."Lot No.", 'The sale posts without a lot.');
    end;

    local procedure PostTrackedReceipt(var PurchaseLine: Record "Purchase Line"; ReceiveQuantity: Decimal)
    var
        Header: Record "Purchase Header";
        Response: JsonObject;
    begin
        ExecuteTracking(AssignmentRequest(PurchaseLine, 'ROUND-LOT', '', 10), false, Response);
        AssertStatus(Response, 'Success');
        PurchaseLine.Validate("Qty. to Receive", ReceiveQuantity);
        PurchaseLine.Modify(true);
        Header.Get(PurchaseLine."Document Type", PurchaseLine."Document No.");
        LibraryPurchase.PostPurchaseDocument(Header, true, false);
        PurchaseLine.Get(PurchaseLine."Document Type", PurchaseLine."Document No.", PurchaseLine."Line No.");
    end;

    local procedure GenericSource(TypeName: Text; SystemId: Guid) Source: JsonObject
    begin
        Source.Add('type', TypeName);
        Source.Add('systemId', Format(SystemId, 0, 4));
    end;

    local procedure AssertTrackingRoundTrip(Source: JsonObject; SourceTable: Integer; SourceId: Code[20]; RefNo: Integer; Positive: Boolean)
    var
        Entry: Record "Reservation Entry";
        Specification: Record "Tracking Specification";
        TempArgument: Record "Message Argument ori" temporary;
        TrackingRead: Codeunit "Inventory Tracking Read ori";
        Request: JsonObject;
        DeleteRequest: JsonObject;
        Tracking: JsonObject;
        Entries: JsonArray;
        Response: JsonObject;
        BeforeSpecifications: Integer;
    begin
        BeforeSpecifications := Specification.Count();
        Request.Add('source', Source);
        Tracking.Add('lotNo', 'ROUND-LOT');
        Tracking.Add('quantity', 2);
        Entries.Add(Tracking);
        Request.Add('entries', Entries);
        ExecuteTracking(Request, false, Response);
        AssertStatus(Response, 'Success');
        Entry.SetRange("Source Type", SourceTable);
        Entry.SetRange("Source ID", SourceId);
        Entry.SetRange("Source Ref. No.", RefNo);
        Entry.SetRange(Positive, Positive);
        Entry.SetRange("Lot No.", 'ROUND-LOT');
        Assert.AreEqual(1, Entry.Count(), 'One selected native source tracking row.');
        Entry.FindFirst();
        Assert.AreEqual(2, Abs(Entry."Quantity (Base)"), 'Tracking has the requested base quantity.');
        Assert.AreEqual(BeforeSpecifications, Specification.Count(), 'Assignment did not create persistent tracking specification rows.');
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        TrackingRead.ReadTracking(TempArgument);
        AssertStatus(TempArgument.GetResponseJson(), 'Success');
        DeleteRequest.Add('source', Source);
        DeleteRequest.Add('entryNo', Entry."Entry No.");

        ExecuteTracking(DeleteRequest, true, Response);

        AssertStatus(Response, 'Success');
        Assert.IsTrue(Entry.IsEmpty(), 'Pending tracking was removed on the selected source.');
    end;

    /// <summary>Native output tracking on an assembly header keeps the complete source pointer.</summary>
    [Test]
    procedure Scenario_AC01_AssemblyOutputTrackingRoundTrips()
    var
        PurchaseLine: Record "Purchase Line";
        Header: Record "Assembly Header";
        LibraryAssembly: Codeunit "Library - Assembly";
    begin
        // Story #37, AC01 | Time: WorkDate for native source date | Risk: None
        // [GIVEN] An independently created tracked item and assembly order.
        CreatePurchaseLine(PurchaseLine, false);
        LibraryAssembly.CreateAssemblyHeader(Header, WorkDate(), PurchaseLine."No.", '', 10, '');
        // [WHEN] Tracking is assigned and removed through the native adapters.
        // [THEN] Only tracking for this assembly source changes.
        AssertTrackingRoundTrip(GenericSource('AssemblyHeader', Header.SystemId), Database::"Assembly Header", Header."No.", 0, true);
    end;

    /// <summary>Assembly consumption tracking uses its component line rather than the output header.</summary>
    [Test]
    procedure Scenario_AC01_AssemblyComponentTrackingRoundTrips()
    var
        PurchaseLine: Record "Purchase Line";
        ParentItem: Record Item;
        Header: Record "Assembly Header";
        Line: Record "Assembly Line";
        LibraryAssembly: Codeunit "Library - Assembly";
    begin
        // Story #37, AC01 | Time: WorkDate for native source date | Risk: None
        // [GIVEN] Self-posted lot stock and a separate assembly component source.
        CreatePurchaseLine(PurchaseLine, false);
        PostTrackedReceipt(PurchaseLine, 10);
        LibraryInventory.CreateItem(ParentItem);
        LibraryAssembly.CreateAssemblyHeader(Header, WorkDate(), ParentItem."No.", '', 10, '');
        LibraryAssembly.CreateAssemblyLine(Header, Line, Line.Type::Item, PurchaseLine."No.", PurchaseLine."Unit of Measure Code", 10, 1, '');
        // [WHEN] Component tracking is assigned and removed.
        // [THEN] Only the selected native component source changes.
        AssertTrackingRoundTrip(GenericSource('AssemblyLine', Line.SystemId), Database::"Assembly Line", Header."No.", Line."Line No.", false);
    end;

    /// <summary>Native item journal tracking preserves template, batch and line identity.</summary>
    [Test]
    procedure Scenario_AC01_ItemJournalTrackingRoundTrips()
    var
        PurchaseLine: Record "Purchase Line";
        ItemJournalTemplate: Record "Item Journal Template";
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
    begin
        // Story #37, AC01 | Time: WorkDate for native journal date | Risk: None
        // [GIVEN] A self-created positive adjustment journal and tracked item.
        CreatePurchaseLine(PurchaseLine, false);
        LibraryInventory.CreateItemJournalTemplate(ItemJournalTemplate);
        LibraryInventory.CreateItemJournalBatch(Batch, ItemJournalTemplate.Name);
        LibraryInventory.CreateItemJournalLine(Line, Batch."Journal Template Name", Batch.Name, Line."Entry Type"::"Positive Adjmt.", PurchaseLine."No.", 10);
        // [WHEN] Tracking is assigned and removed through the native adapters.
        // [THEN] The selected journal source alone is affected.
        AssertTrackingRoundTrip(GenericSource('ItemJournalLine', Line.SystemId), Database::"Item Journal Line", ItemJournalTemplate.Name, Line."Line No.", true);
    end;

    /// <summary>A bulk selection validates every source entry before any removal.</summary>
    [Test]
    procedure Scenario_AC03_ForeignSecondEntryLeavesBothSourcesUnchanged()
    var
        Line: Record "Purchase Line";
        OtherLine: Record "Purchase Line";
        Entry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        EntryNumbers: JsonArray;
    begin
        // Story #37, AC03 | Time: WorkDate through fixture | Risk: None
        // [GIVEN] Tracking on two independent source lines.
        CreatePurchaseLine(Line, false);
        CreatePurchaseLine(OtherLine, false);
        ExecuteTracking(AssignmentRequest(Line, 'LOT-A', '', 2), false, Response);
        AssertStatus(Response, 'Success');
        FilterSourceEntries(Line, Entry);
        Entry.FindFirst();
        EntryNumbers.Add(Entry."Entry No.");
        ExecuteTracking(AssignmentRequest(OtherLine, 'LOT-B', '', 2), false, Response);
        AssertStatus(Response, 'Success');
        FilterSourceEntries(OtherLine, Entry);
        Entry.FindFirst();
        EntryNumbers.Add(Entry."Entry No.");
        Request.Add('source', SourceObject(Line));
        Request.Add('entryNos', EntryNumbers);
        // [WHEN] The second entry belongs to another source.
        ExecuteTracking(Request, true, Response);
        // [THEN] The whole request fails before removal.
        AssertStatus(Response, 'Error');
        Assert.AreEqual(1, Entry.Count(), 'Foreign tracking remains.');
        FilterSourceEntries(Line, Entry);
        Assert.AreEqual(1, Entry.Count(), 'Earlier valid selection remains.');
    end;

    /// <summary>A duplicate entry selection is removed once and an empty explicit array is refused.</summary>
    [Test]
    procedure Scenario_AC03_DuplicateSelectionCountsOnce()
    var
        Line: Record "Purchase Line";
        Entry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        EntryNumbers: JsonArray;
        Token: JsonToken;
    begin
        // Story #37, AC03 | Time: WorkDate through fixture | Risk: None
        // [GIVEN] One tracked source and an explicitly empty selection.
        CreatePurchaseLine(Line, false);
        ExecuteTracking(AssignmentRequest(Line, 'LOT-A', '', 2), false, Response);
        AssertStatus(Response, 'Success');
        Request.Add('source', SourceObject(Line));
        Request.Add('entryNos', EntryNumbers);
        // [WHEN] An empty explicit array is sent.
        ExecuteTracking(Request, true, Response);
        // [THEN] It is refused and tracking remains.
        AssertStatus(Response, 'Error');
        FilterSourceEntries(Line, Entry);
        Entry.FindFirst();
        EntryNumbers.Add(Entry."Entry No.");
        EntryNumbers.Add(Entry."Entry No.");
        Request.Replace('entryNos', EntryNumbers);
        ExecuteTracking(Request, true, Response);
        AssertStatus(Response, 'Success');
        Response.Get('entriesDeleted', Token);
        Assert.AreEqual(1, Token.AsValue().AsInteger(), 'Duplicates count once.');
        Assert.IsTrue(Entry.IsEmpty(), 'Selected tracking removed.');
    end;

    /// <summary>A fractional number cannot round to an existing entry and remove it.</summary>
    [Test]
    procedure Scenario_AC03_FractionalEntryNumber_PreservesTracking()
    var
        Line: Record "Purchase Line";
        Entry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        EntryNumbers: JsonArray;
        FractionalEntryNo: Decimal;
    begin
        // Story #37, AC03 | Time: no date dependency | Risk: independently created purchase source only.
        // [GIVEN] An existing source entry that an integer conversion could round to.
        CreatePurchaseLine(Line, false);
        ExecuteTracking(AssignmentRequest(Line, 'LOT-FRACTION', '', 1), false, Response);
        AssertStatus(Response, 'Success');
        FilterSourceEntries(Line, Entry);
        Entry.FindFirst();
        FractionalEntryNo := Entry."Entry No." + 0.1;
        EntryNumbers.Add(FractionalEntryNo);
        Request.Add('source', SourceObject(Line));
        Request.Add('entryNos', EntryNumbers);

        // [WHEN] The API helper validates the selected entries before deleting any tracking.
        ExecuteTracking(Request, true, Response);

        // [THEN] The fractional selection is refused rather than rounded to the owned entry.
        AssertStatus(Response, 'Error');
        Response.Get('code', Token);
        Assert.AreEqual('InvalidParameterFormat', Token.AsValue().AsText(), 'Entry numbers must be positive whole numbers.');
        Assert.AreEqual(1, Entry.Count(), 'Fractional input must preserve the existing tracking row.');
    end;

    /// <summary>A turned-off tracking domain only hides discovery; normal source validation remains in English.</summary>
    [Test]
    procedure Scenario_AC01_DomainOffOnlyHidesTracking_In1033()
    begin
        // Story #37, AC01 | Time: no date dependency | Risk: own test-company setup only.
        AssertDomainOffTracking(1033);
    end;

    /// <summary>A turned-off tracking domain only hides discovery; normal source validation remains in Icelandic.</summary>
    [Test]
    procedure Scenario_AC01_DomainOffOnlyHidesTracking_In1039()
    begin
        // Story #37, AC01 | Time: no date dependency | Risk: own test-company setup only.
        AssertDomainOffTracking(1039);
    end;

    local procedure AssertDomainOffTracking(LanguageId: Integer)
    var
        Setup: Record "Inventory Setup ori";
        ReservationEntry: Record "Reservation Entry";
        TrackingSpecification: Record "Tracking Specification";
        AssignImpl: Codeunit "Tracking Assign Impl ori";
        DeleteImpl: Codeunit "Tracking Delete Impl ori";
        PreviousLanguage: Integer;
        ReservationCount: Integer;
        SpecificationCount: Integer;
    begin
        // [GIVEN] The company switch is off, independently of source permissions and request validity.
        Setup.InsertIfNotExists();
        Setup."Item Tracking" := false;
        Setup.Modify();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ReservationCount := ReservationEntry.Count();
        SpecificationCount := TrackingSpecification.Count();
        Assert.IsFalse(AssignImpl.IsEnabled(), 'Assignment discovery must honor the company switch.');
        Assert.IsFalse(DeleteImpl.IsEnabled(), 'Deletion discovery must honor the company switch.');

        // [WHEN] Each message implementation is called directly: this API has no page action.
        // [THEN] The switch only changes discovery; the implementation reaches its normal checks.
        AssertDomainOffResponse(false);
        AssertDomainOffResponse(true);
        Assert.AreEqual(ReservationCount, ReservationEntry.Count(), 'Empty requests create or remove no reservation rows.');
        Assert.AreEqual(SpecificationCount, TrackingSpecification.Count(), 'Empty requests change no specifications.');
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertDomainOffResponse(DeleteMode: Boolean)
    var
        TempArgument: Record "Message Argument ori" temporary;
        AssignImpl: Codeunit "Tracking Assign Impl ori";
        DeleteImpl: Codeunit "Tracking Delete Impl ori";
        DomainCheck: Codeunit "Inv. MCP Fixture ori";
        TrackingWrite: Codeunit "Inventory Tracking Write ori";
        Response: JsonObject;
        Request: JsonObject;
        Token: JsonToken;
    begin
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Assert.IsTrue(TrackingWrite.AssertEnabled(TempArgument), 'The execution gate checks permissions, not the domain switch.');
        if DeleteMode then begin
            DomainCheck.AssertDomainOffOnlyHidesType(DeleteImpl, TempArgument);
            TrackingWrite.SetDeleteMode();
        end else
            DomainCheck.AssertDomainOffOnlyHidesType(AssignImpl, TempArgument);
        // The implementation's native boundary validates the empty source without requiring a licensed call.
        TrackingWrite.Run(TempArgument);
        Response := TempArgument.GetResponseJson();
        AssertStatus(Response, 'Error');
        Assert.IsTrue(Response.Get('code', Token), 'The normal source validation returns a coded error.');
        Assert.AreEqual('MissingParameter', Token.AsValue().AsText(), 'An empty source is validated normally with the domain off.');
        Assert.IsTrue(Response.Get('parameter', Token), 'Source validation identifies the missing parameter.');
        Assert.AreEqual('source', Token.AsValue().AsText(), 'The source, not the company setup, is missing.');
    end;

    /// <summary>Item Entry Relation rows left committed by other suites without a ledger entry would collide with the next posted entry number; clear them inside this test transaction only.</summary>
    local procedure RemoveOrphanEntryRelations()
    var
        EntryRelation: Record "Item Entry Relation";
        Ledger: Record "Item Ledger Entry";
    begin
        if EntryRelation.FindSet() then
            repeat
                if not Ledger.Get(EntryRelation."Item Entry No.") then
                    EntryRelation.Delete();
            until EntryRelation.Next() = 0;
    end;

    /// <summary>Leftover relation rows at the next ledger entry numbers (a rerun on a used database) cannot break self-posted tracking.</summary>
    [Test]
    procedure RoundTripSurvivesLeftoverEntryRelations()
    var
        PurchaseLine: Record "Purchase Line";
        Header: Record "Sales Header";
        Line: Record "Sales Line";
        Ledger: Record "Item Ledger Entry";
        EntryRelation: Record "Item Entry Relation";
        LibrarySales: Codeunit "Library - Sales";
        NextEntryNo: Integer;
        Offset: Integer;
    begin
        // Story #251 | Time: WorkDate unchanged | Risk: relation keys can already be occupied on a reused company.
        if Ledger.FindLast() then
            NextEntryNo := Ledger."Entry No.";
        for Offset := 1 to 20 do begin
            NextEntryNo += 1;
            // Keep existing leftovers and seed only at free keys above the ledger.
            while EntryRelation.Get(NextEntryNo) do
                NextEntryNo += 1;
            EntryRelation.Init();
            EntryRelation."Item Entry No." := NextEntryNo;
            EntryRelation."Source Type" := Database::"Purch. Rcpt. Line";
            EntryRelation."Source ID" := 'LEFTOVER';
            EntryRelation.Insert();
        end;

        CreatePurchaseLine(PurchaseLine, false);
        PostTrackedReceipt(PurchaseLine, 10);
        LibrarySales.CreateSalesHeader(Header, Header."Document Type"::Order, '');
        LibrarySales.CreateSalesLine(Line, Header, Line.Type::Item, PurchaseLine."No.", 10);

        AssertTrackingRoundTrip(GenericSource('SalesLine', Line.SystemId), Database::"Sales Line", Line."Document No.", Line."Line No.", false);
    end;

    /// <summary>The next lot on a partly received purchase line keeps the whole requested quantity to handle and to invoice.</summary>
    [Test]
    procedure Scenario330_AC01_PurchaseNextLotAfterPartialReceipt()
    begin
        // Story #330, AC1 | Time: WorkDate through fixture | Risk: None
        AssertPurchaseNextLot(3, 1033);
        AssertPurchaseNextLot(6, 1033);
        AssertPurchaseNextLot(3, 1039);
        AssertPurchaseNextLot(6, 1039);
    end;

    local procedure AssertPurchaseNextLot(Quantity: Decimal; LanguageId: Integer)
    var
        Line: Record "Purchase Line";
        Entry: Record "Reservation Entry";
    begin
        // [GIVEN] 4 of 10 pieces assigned and received as LOT-A, with no pending tracking.
        CreatePurchaseLine(Line, false);
        ReceivePart(Line, 'LOT-A', '', 4);
        FilterSourceEntries(Line, Entry);
        Assert.IsTrue(Entry.IsEmpty(), 'No tracking is pending after the first receipt.');
        // [WHEN] The next lot is assigned through the public type.
        AssertStatus(AssignPublic(SourceObject(Line), 'LOT-B', '', Quantity, LanguageId), 'Success');
        // [THEN] The pending tracking can be handled and invoiced in full.
        AssertPendingLot(Entry, 'LOT-B', Quantity, Quantity);
        // [THEN] The purchase order receives exactly that quantity in one posting.
        ReceiveCurrentTracking(Line, Quantity);
        Assert.AreEqual(4, LedgerQuantity(Line."No.", 'LOT-A', ''), 'The first receipt is unchanged.');
        Assert.AreEqual(Quantity, LedgerQuantity(Line."No.", 'LOT-B', ''), 'The next lot is received in one posting.');
    end;

    /// <summary>A serial number can follow a posted one, and the lot of the posted receipt can be used again.</summary>
    [Test]
    procedure Scenario330_AC01_SerialAndSameLotAfterPartialReceipt()
    var
        Line: Record "Purchase Line";
        Entry: Record "Reservation Entry";
    begin
        // Story #330, AC1 | Time: WorkDate through fixture | Risk: None
        CreatePurchaseLine(Line, true);
        ReceivePart(Line, '', 'SERIAL-A', 1);
        AssertStatus(AssignPublic(SourceObject(Line), '', 'SERIAL-B', 1, 1033), 'Success');
        FilterSourceEntries(Line, Entry);
        Entry.FindFirst();
        Assert.AreEqual(1, Entry."Qty. to Handle (Base)", 'The next serial number can be handled.');
        Assert.AreEqual(1, Entry."Qty. to Invoice (Base)", 'The next serial number can be invoiced.');

        CreatePurchaseLine(Line, false);
        ReceivePart(Line, 'LOT-A', '', 4);
        AssertStatus(AssignPublic(SourceObject(Line), 'LOT-A', '', 6, 1033), 'Success');
        FilterSourceEntries(Line, Entry);
        AssertPendingLot(Entry, 'LOT-A', 6, 6);
    end;

    /// <summary>The next lot on a partly shipped sales line is shipped in full by Sales.Document.Post.</summary>
    [Test]
    procedure Scenario330_AC03_SalesNextLotAfterPartialShipment()
    var
        PurchaseLine: Record "Purchase Line";
        Header: Record "Sales Header";
        Line: Record "Sales Line";
        Entry: Record "Reservation Entry";
        LibrarySales: Codeunit "Library - Sales";
        Request: JsonObject;
    begin
        // Story #330, AC3 | Time: WorkDate through fixture | Risk: None
        // [GIVEN] Self-posted LOT-A and LOT-B stock, and a sales line with 2 of 10 shipped as LOT-A.
        CreatePurchaseLine(PurchaseLine, false);
        ReceivePart(PurchaseLine, 'LOT-A', '', 4);
        ReceivePart(PurchaseLine, 'LOT-B', '', 6);
        LibrarySales.CreateSalesHeader(Header, Header."Document Type"::Order, '');
        LibrarySales.CreateSalesLine(Line, Header, Line.Type::Item, PurchaseLine."No.", 10);
        AssertStatus(AssignPublic(GenericSource('SalesLine', Line.SystemId), 'LOT-A', '', 2, 1033), 'Success');
        Line.Validate("Qty. to Ship", 2);
        Line.Modify(true);
        LibrarySales.PostSalesDocument(Header, true, false);
        // [WHEN] 4 pieces of the next lot are assigned.
        AssertStatus(AssignPublic(GenericSource('SalesLine', Line.SystemId), 'LOT-B', '', 4, 1039), 'Success');
        // [THEN] The demand entry is negative and covers all 4 pieces.
        FilterEntries(Entry, Database::"Sales Line", Line."Document Type".AsInteger(), Line."Document No.", Line."Line No.");
        AssertPendingLot(Entry, 'LOT-B', -4, -4);
        // [THEN] The public posting type ships exactly these 4 pieces.
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        Line.Validate("Qty. to Ship", 4);
        Line.Modify(true);
        Request.Add('orderNo', Header."No.");
        Request.Add('ship', true);
        Request.Add('invoice', false);
        AssertStatus(TestLibrary.ExecuteType("Message Type ori"::"Sales.Document.Post", '', Request, false), 'Success');
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        Assert.AreEqual(6, Line."Quantity Shipped", 'Both shipments are posted.');
        Assert.AreEqual(2, LedgerQuantity(PurchaseLine."No.", 'LOT-A', ''), 'The first shipment is unchanged.');
        Assert.AreEqual(2, LedgerQuantity(PurchaseLine."No.", 'LOT-B', ''), 'All 4 pieces of the next lot are shipped.');
    end;

    /// <summary>The next lot on a partly shipped transfer line gets the whole quantity and is shipped in one posting.</summary>
    [Test]
    procedure Scenario330_AC03_TransferNextLotAfterPartialShipment()
    var
        Line: Record "Transfer Line";
        Entry: Record "Reservation Entry";
    begin
        // Story #330, AC3 | Time: WorkDate through fixture | Risk: None
        CreatePartlyShippedTransfer(Line);
        AssertStatus(AssignPublic(TransferSource(Line, 'Outbound'), 'LOT-B', '', 3, 1033), 'Success');
        FilterEntries(Entry, Database::"Transfer Line", 0, Line."Document No.", Line."Line No.");
        AssertPendingLot(Entry, 'LOT-B', -3, 0);

        CreatePartlyShippedTransfer(Line);
        AssertStatus(AssignPublic(TransferSource(Line, 'Outbound'), 'LOT-B', '', 6, 1039), 'Success');
        FilterEntries(Entry, Database::"Transfer Line", 0, Line."Document No.", Line."Line No.");
        AssertPendingLot(Entry, 'LOT-B', -6, 0);
        PostTransfer(Line, true, 6);
        Line.Get(Line."Document No.", Line."Line No.");
        Assert.AreEqual(10, Line."Quantity Shipped", 'The rest of the line is shipped in one posting.');
        Assert.AreEqual(0, LedgerQuantity(Line."Item No.", 'LOT-B', Line."Transfer-from Code"), 'The next lot left the sending location.');
        Assert.AreEqual(6, LedgerQuantity(Line."Item No.", 'LOT-B', Line."In-Transit Code"), 'The next lot is in transit.');
    end;

    /// <summary>After a partial receipt the unshipped balance takes the next lot, and the rest is received with the shipped lots.</summary>
    [Test]
    procedure Scenario330_AC03_TransferNextLotAfterPartialReceipt()
    var
        Line: Record "Transfer Line";
        Entry: Record "Reservation Entry";
        ToCode: Code[10];
        ItemNo: Code[20];
    begin
        // Story #330, AC3 | Time: WorkDate through fixture | Risk: None
        // [GIVEN] 4 of 10 shipped as LOT-A and 2 of these received.
        CreatePartlyShippedTransfer(Line);
        ToCode := Line."Transfer-to Code";
        ItemNo := Line."Item No.";
        PostTransfer(Line, false, 2);
        Assert.AreEqual(2, LedgerQuantity(ItemNo, 'LOT-A', ToCode), 'Fixture received 2 pieces.');
        // [WHEN] The next lot is assigned to the unshipped balance and shipped.
        AssertStatus(AssignPublic(TransferSource(Line, 'Outbound'), 'LOT-B', '', 6, 1033), 'Success');
        FilterEntries(Entry, Database::"Transfer Line", 0, Line."Document No.", Line."Line No.");
        AssertPendingLot(Entry, 'LOT-B', -6, 0);
        PostTransfer(Line, true, 6);
        // [THEN] The derived inbound tracking holds the shipped lots that are not received.
        Assert.AreEqual(2, DerivedInboundQuantity(Line, 'LOT-A'), 'LOT-A still to receive.');
        Assert.AreEqual(6, DerivedInboundQuantity(Line, 'LOT-B'), 'LOT-B still to receive.');
        Assert.AreEqual(2, LedgerQuantity(ItemNo, 'LOT-A', ToCode), 'The first receipt is unchanged.');
        // [THEN] The rest is received with lot continuity.
        PostTransfer(Line, false, 8);
        Assert.AreEqual(4, LedgerQuantity(ItemNo, 'LOT-A', ToCode), 'All of LOT-A is received.');
        Assert.AreEqual(6, LedgerQuantity(ItemNo, 'LOT-B', ToCode), 'All of LOT-B is received.');
    end;

    /// <summary>The open quantity limits the sum of all entries, in both languages, and a refusal changes nothing.</summary>
    [Test]
    procedure Scenario330_AC04_PurchaseCapacityIsExact()
    var
        Line: Record "Purchase Line";
        Entry: Record "Reservation Entry";
    begin
        // Story #330, AC4 | Time: WorkDate through fixture | Risk: None
        // [GIVEN] 4 of 10 received, and a current posting quantity below the open quantity.
        CreatePurchaseLine(Line, false);
        ReceivePart(Line, 'LOT-A', '', 4);
        Line.Validate("Qty. to Receive", 1);
        Line.Modify(true);
        FilterSourceEntries(Line, Entry);
        // [THEN] One smallest unit more than the open quantity is refused, alone or as a sum.
        AssertExcess(AssignPublic(SourceObject(Line), 'LOT-B', '', 6.00001, 1033), 'entries', 6);
        AssertExcess(AssignPublic(SourceObject(Line), 'LOT-B', '', 6.00001, 1039), 'entries', 6);
        AssertExcess(AssignTwoLots(SourceObject(Line), 'LOT-B', 3, 'LOT-C', 3.00001), 'entries', 6);
        AssertExcess(AssignTwoLots(SourceObject(Line), 'LOT-B', 3, 'LOT-B', 4), 'entries', 6);
        Assert.IsTrue(Entry.IsEmpty(), 'A refused request writes no tracking.');
        // [THEN] Pending tracking counts, and the same lot adds up to exactly the open quantity.
        AssertStatus(AssignPublic(SourceObject(Line), 'LOT-B', '', 2, 1033), 'Success');
        AssertExcess(AssignPublic(SourceObject(Line), 'LOT-B', '', 5, 1033), 'entries', 4);
        AssertPendingLot(Entry, 'LOT-B', 2, 2);
        AssertStatus(AssignPublic(SourceObject(Line), 'LOT-B', '', 4, 1033), 'Success');
        AssertPendingLot(Entry, 'LOT-B', 6, 6);
        AssertExcess(AssignTopLevel(SourceObject(Line), 'LOT-C', 1), 'quantity', 0);
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        Assert.AreEqual(1, Line."Qty. to Receive", 'Assignment does not change the posting quantity.');
        Assert.AreEqual(10, Line.Quantity, 'Assignment does not change the line quantity.');
    end;

    /// <summary>A caller with the Bifrost set and native purchase permissions gets both the assignment and the coded refusal.</summary>
    [Test]
    procedure Scenario330_AC04_RestrictedPermissions()
    var
        Line: Record "Purchase Line";
        Entry: Record "Reservation Entry";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Refused: JsonObject;
        Assigned: JsonObject;
    begin
        // Story #330, AC4 | Time: WorkDate through fixture | Risk: None
        // [GIVEN] A partly received line, then a caller without SUPER.
        CreatePurchaseLine(Line, false);
        ReceivePart(Line, 'LOT-A', '', 4);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('BIFROST API ori');
        LowerPermissions.AddPermissionSet('D365 BASIC');
        // The purchase set alone cannot write reservation entries, which the native permission gate requires.
        LowerPermissions.AddPermissionSet('D365 TEAM MEMBER');
        LowerPermissions.AddPermissionSet('D365 PURCH DOC, EDIT');
        // [WHEN] The caller asks for too much and then for the open quantity.
        Refused := AssignPublic(SourceObject(Line), 'LOT-B', '', 7, 1033);
        Assigned := AssignPublic(SourceObject(Line), 'LOT-B', '', 6, 1033);
        LowerPermissions.SetOutsideO365Scope();
        // [THEN] The refusal is the capacity refusal, and the open quantity is assigned.
        AssertExcess(Refused, 'entries', 6);
        AssertStatus(Assigned, 'Success');
        FilterSourceEntries(Line, Entry);
        AssertPendingLot(Entry, 'LOT-B', 6, 6);
    end;

    /// <summary>The refusal text is in the language of the request.</summary>
    [Test]
    procedure Scenario330_AC04_RefusalIsLocalized()
    var
        Line: Record "Purchase Line";
        English: JsonObject;
        Icelandic: JsonObject;
    begin
        // Story #330, AC4 | Time: WorkDate through fixture | Risk: None
        CreatePurchaseLine(Line, false);
        ReceivePart(Line, 'LOT-A', '', 4);
        English := AssignPublic(SourceObject(Line), 'LOT-B', '', 7, 1033);
        Icelandic := AssignPublic(SourceObject(Line), 'LOT-B', '', 7, 1039);
        AssertExcess(English, 'entries', 6);
        AssertExcess(Icelandic, 'entries', 6);
        Assert.IsTrue(ReadText(English, 'error').Contains('6 base units'), ReadText(English, 'error'));
        Assert.IsTrue(ReadText(Icelandic, 'error').Contains('6 grunneiningar'), ReadText(Icelandic, 'error'));
        Assert.AreNotEqual(ReadText(English, 'nextStep'), ReadText(Icelandic, 'nextStep'), 'The next step is translated.');
    end;

    /// <summary>The limit is in base units when the document line uses another unit, also after the first receipt is invoiced.</summary>
    [Test]
    procedure Scenario330_AC04_OtherUnitAndInvoicedReceipt()
    var
        Line: Record "Purchase Line";
        Entry: Record "Reservation Entry";
        ItemUnit: Record "Item Unit of Measure";
        Header: Record "Purchase Header";
    begin
        // Story #330, AC4 | Time: WorkDate through fixture | Risk: None
        // [GIVEN] 5 boxes of 4 pieces, with 2 boxes received and invoiced.
        CreatePurchaseLine(Line, false);
        LibraryInventory.CreateItemUnitOfMeasureCode(ItemUnit, Line."No.", 4);
        Line.Validate("Unit of Measure Code", ItemUnit.Code);
        Line.Validate(Quantity, 5);
        Line.Modify(true);
        AssertStatus(AssignPublic(SourceObject(Line), 'LOT-A', '', 8, 1033), 'Success');
        Line.Validate("Qty. to Receive", 2);
        Line.Modify(true);
        Header.Get(Line."Document Type", Line."Document No.");
        Header.Validate("Vendor Invoice No.", LibraryUtility.GenerateGUID());
        Header.Modify(true);
        LibraryPurchase.PostPurchaseDocument(Header, true, true);
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        Assert.AreEqual(8, Line."Qty. Invoiced (Base)", 'Fixture invoiced the first receipt.');
        // [THEN] 12 base units are open, not 3 and not 20.
        FilterSourceEntries(Line, Entry);
        AssertExcess(AssignPublic(SourceObject(Line), 'LOT-B', '', 12.00001, 1033), 'entries', 12);
        Assert.IsTrue(Entry.IsEmpty(), 'A refused request writes no tracking.');
        AssertStatus(AssignPublic(SourceObject(Line), 'LOT-B', '', 12, 1033), 'Success');
        AssertPendingLot(Entry, 'LOT-B', 12, 12);
    end;

    /// <summary>The open quantity limits sales shipments and both directions of a transfer.</summary>
    [Test]
    procedure Scenario330_AC04_SalesAndTransferCapacity()
    var
        PurchaseLine: Record "Purchase Line";
        Header: Record "Sales Header";
        SalesLine: Record "Sales Line";
        TransferLine: Record "Transfer Line";
        Entry: Record "Reservation Entry";
        LibrarySales: Codeunit "Library - Sales";
    begin
        // Story #330, AC4 | Time: WorkDate through fixture | Risk: None
        CreatePurchaseLine(PurchaseLine, false);
        ReceivePart(PurchaseLine, 'LOT-A', '', 10);
        LibrarySales.CreateSalesHeader(Header, Header."Document Type"::Order, '');
        LibrarySales.CreateSalesLine(SalesLine, Header, SalesLine.Type::Item, PurchaseLine."No.", 10);
        AssertStatus(AssignPublic(GenericSource('SalesLine', SalesLine.SystemId), 'LOT-A', '', 2, 1033), 'Success');
        SalesLine.Validate("Qty. to Ship", 2);
        SalesLine.Modify(true);
        LibrarySales.PostSalesDocument(Header, true, false);
        AssertExcess(AssignPublic(GenericSource('SalesLine', SalesLine.SystemId), 'LOT-A', '', 9, 1039), 'entries', 8);
        AssertStatus(AssignPublic(GenericSource('SalesLine', SalesLine.SystemId), 'LOT-A', '', 3, 1033), 'Success');
        AssertExcess(AssignPublic(GenericSource('SalesLine', SalesLine.SystemId), 'LOT-A', '', 6, 1033), 'entries', 5);

        CreatePartlyShippedTransfer(TransferLine);
        AssertExcess(AssignPublic(TransferSource(TransferLine, 'Outbound'), 'LOT-B', '', 7, 1033), 'entries', 6);
        FilterEntries(Entry, Database::"Transfer Line", 0, TransferLine."Document No.", TransferLine."Line No.");
        Assert.IsTrue(Entry.IsEmpty(), 'A refused request writes no transfer tracking.');
        AssertStatus(AssignPublic(TransferSource(TransferLine, 'Outbound'), 'LOT-B', '', 6, 1033), 'Success');
        // The shipped lot and the lot assigned for shipment already cover the whole receipt.
        AssertExcess(AssignPublic(TransferSource(TransferLine, 'Inbound'), 'LOT-C', '', 1, 1039), 'entries', 0);
    end;

    local procedure ReceivePart(var Line: Record "Purchase Line"; LotNo: Text; SerialNo: Text; Quantity: Decimal)
    begin
        AssertStatus(AssignPublic(SourceObject(Line), LotNo, SerialNo, Quantity, 1033), 'Success');
        ReceiveCurrentTracking(Line, Quantity);
    end;

    local procedure ReceiveCurrentTracking(var Line: Record "Purchase Line"; Quantity: Decimal)
    var
        Header: Record "Purchase Header";
    begin
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
        Line.Validate("Qty. to Receive", Quantity);
        Line.Modify(true);
        Header.Get(Line."Document Type", Line."Document No.");
        LibraryPurchase.PostPurchaseDocument(Header, true, false);
        Line.Get(Line."Document Type", Line."Document No.", Line."Line No.");
    end;

    local procedure CreatePartlyShippedTransfer(var Line: Record "Transfer Line")
    var
        PurchaseLine: Record "Purchase Line";
        Header: Record "Transfer Header";
        FromLocation: Record Location;
        ToLocation: Record Location;
        TransitLocation: Record Location;
        UnusedItem: Record Item;
        TransferHelper: Codeunit "Transfer Order Test Helper";
    begin
        // 4 pieces of LOT-A and 6 of LOT-B at the sending location, and a transfer of 10 with LOT-A shipped.
        TestLibrary.EnableTransferOrders();
        TransferHelper.SetupLocationsAndItem(FromLocation, ToLocation, TransitLocation, UnusedItem, 0);
        CreatePurchaseLine(PurchaseLine, false);
        PurchaseLine.Validate("Location Code", FromLocation.Code);
        PurchaseLine.Validate(Quantity, 10);
        PurchaseLine.Modify(true);
        ReceivePart(PurchaseLine, 'LOT-A', '', 4);
        ReceivePart(PurchaseLine, 'LOT-B', '', 6);
        TransferHelper.CreateTransferHeader(Header, FromLocation.Code, ToLocation.Code, TransitLocation.Code);
        TransferHelper.CreateTransferLine(Header, PurchaseLine."No.", 10);
        Line.Reset();
        Line.SetRange("Document No.", Header."No.");
        Line.FindFirst();
        AssertStatus(AssignPublic(TransferSource(Line, 'Outbound'), 'LOT-A', '', 4, 1033), 'Success');
        PostTransfer(Line, true, 4);
        Line.Get(Line."Document No.", Line."Line No.");
        Assert.AreEqual(4, Line."Quantity Shipped", 'Fixture shipped 4 pieces.');
    end;

    local procedure PostTransfer(Line: Record "Transfer Line"; Ship: Boolean; Quantity: Decimal)
    var
        Request: JsonObject;
        Row: JsonObject;
        Rows: JsonArray;
    begin
        Row.Add('lineNo', Line."Line No.");
        if Ship then
            Row.Add('qtyToShip', Quantity)
        else
            Row.Add('qtyToReceive', Quantity);
        Rows.Add(Row);
        Request.Add('documentNo', Line."Document No.");
        Request.Add('lines', Rows);
        if Ship then
            AssertStatus(TestLibrary.ExecuteType("Message Type ori"::"Inventory.TransferOrder.Ship", '', Request, false), 'Success')
        else
            AssertStatus(TestLibrary.ExecuteType("Message Type ori"::"Inventory.TransferOrder.Receive", '', Request, false), 'Success');
    end;

    local procedure TransferSource(Line: Record "Transfer Line"; Direction: Text) Source: JsonObject
    begin
        Source := GenericSource('TransferLine', Line.SystemId);
        Source.Add('transferDirection', Direction);
    end;

    local procedure DerivedInboundQuantity(Line: Record "Transfer Line"; LotNo: Code[50]): Decimal
    var
        Entry: Record "Reservation Entry";
    begin
        Entry.SetRange("Source Type", Database::"Transfer Line");
        Entry.SetRange("Source Subtype", 1);
        Entry.SetRange("Source ID", Line."Document No.");
        Entry.SetRange("Source Prod. Order Line", Line."Line No.");
        Entry.SetRange("Lot No.", LotNo);
        Entry.CalcSums("Quantity (Base)");
        exit(Entry."Quantity (Base)");
    end;

    local procedure AssignPublic(Source: JsonObject; LotNo: Text; SerialNo: Text; Quantity: Decimal; LanguageId: Integer) Response: JsonObject
    var
        DispatchHelper: Codeunit "Transfer Order Test Helper";
        Request: JsonObject;
        Entries: JsonArray;
    begin
        Request.Add('source', Source);
        Entries.Add(TrackingObject(LotNo, SerialNo, Quantity));
        Request.Add('entries', Entries);
        // The Foundation dispatcher answers in the language of the request, not of the test session.
        DispatchHelper.ProcessMessage("Message Type ori"::"Inventory.Tracking.Assign", Request, LanguageId, Response);
    end;

    local procedure AssignTwoLots(Source: JsonObject; FirstLot: Text; FirstQuantity: Decimal; SecondLot: Text; SecondQuantity: Decimal): JsonObject
    var
        Request: JsonObject;
        Entries: JsonArray;
    begin
        Request.Add('source', Source);
        Entries.Add(TrackingObject(FirstLot, '', FirstQuantity));
        Entries.Add(TrackingObject(SecondLot, '', SecondQuantity));
        Request.Add('entries', Entries);
        exit(TestLibrary.ExecuteType("Message Type ori"::"Inventory.Tracking.Assign", '', Request, false));
    end;

    local procedure AssignTopLevel(Source: JsonObject; LotNo: Text; Quantity: Decimal): JsonObject
    var
        Request: JsonObject;
    begin
        Request := TrackingObject(LotNo, '', Quantity);
        Request.Add('source', Source);
        exit(TestLibrary.ExecuteType("Message Type ori"::"Inventory.Tracking.Assign", '', Request, false));
    end;

    local procedure TrackingObject(LotNo: Text; SerialNo: Text; Quantity: Decimal) Tracking: JsonObject
    begin
        if LotNo <> '' then
            Tracking.Add('lotNo', LotNo);
        if SerialNo <> '' then
            Tracking.Add('serialNo', SerialNo);
        Tracking.Add('quantity', Quantity);
    end;

    /// <summary>Checks the signed sums of the pending rows for one lot; transfers pass zero to skip the invoice quantity.</summary>
    local procedure AssertPendingLot(var Entry: Record "Reservation Entry"; LotNo: Code[50]; Quantity: Decimal; QuantityToInvoice: Decimal)
    begin
        Entry.SetRange("Lot No.", LotNo);
        Entry.CalcSums("Quantity (Base)", "Qty. to Handle (Base)", "Qty. to Invoice (Base)");
        Assert.AreEqual(Quantity, Entry."Quantity (Base)", 'Tracking quantity.');
        Assert.AreEqual(Quantity, Entry."Qty. to Handle (Base)", 'Quantity to handle.');
        if QuantityToInvoice <> 0 then
            Assert.AreEqual(QuantityToInvoice, Entry."Qty. to Invoice (Base)", 'Quantity to invoice.');
        Entry.SetRange("Lot No.");
    end;

    local procedure AssertExcess(Response: JsonObject; ParameterName: Text; OpenQuantity: Decimal)
    begin
        AssertStatus(Response, 'Error');
        Assert.AreEqual('InvalidParameter', ReadText(Response, 'code'), 'The excess is a coded refusal: ' + ReadText(Response, 'error'));
        Assert.AreEqual(ParameterName, ReadText(Response, 'parameter'), 'The refusal names the parameter that was sent.');
        Assert.IsTrue(ReadText(Response, 'error').Contains(' ' + Format(OpenQuantity) + ' '), ReadText(Response, 'error'));
        Assert.AreNotEqual('', ReadText(Response, 'nextStep'), 'The refusal has a next step.');
    end;

    local procedure ReadText(Response: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
        Serialized: Text;
    begin
        Response.WriteTo(Serialized);
        Assert.IsTrue(Response.Get(Name, Token), Name + ': ' + Serialized);
        exit(Token.AsValue().AsText());
    end;

    local procedure LedgerQuantity(ItemNo: Code[20]; LotNo: Code[50]; LocationCode: Code[10]): Decimal
    var
        Ledger: Record "Item Ledger Entry";
    begin
        Ledger.SetRange("Item No.", ItemNo);
        Ledger.SetRange("Lot No.", LotNo);
        Ledger.SetRange("Location Code", LocationCode);
        Ledger.CalcSums(Quantity);
        exit(Ledger.Quantity);
    end;

    local procedure FilterEntries(var Entry: Record "Reservation Entry"; SourceType: Integer; SourceSubtype: Integer; SourceId: Code[20]; RefNo: Integer)
    begin
        Entry.Reset();
        Entry.SetRange("Source Type", SourceType);
        Entry.SetRange("Source Subtype", SourceSubtype);
        Entry.SetRange("Source ID", SourceId);
        Entry.SetRange("Source Ref. No.", RefNo);
    end;

    local procedure CreatePurchaseLine(var PurchaseLine: Record "Purchase Line"; SerialTracking: Boolean)
    var
        Item: Record Item;
        ItemTrackingCode: Record "Item Tracking Code";
        PurchaseHeader: Record "Purchase Header";
    begin
        RemoveOrphanEntryRelations();
        LibraryInventory.CreateItemTrackingCode(ItemTrackingCode);
        ItemTrackingCode."SN Specific Tracking" := SerialTracking;
        ItemTrackingCode."Lot Specific Tracking" := not SerialTracking;
        ItemTrackingCode.Modify(true);
        LibraryInventory.CreateItem(Item);
        Item.Validate("Item Tracking Code", ItemTrackingCode.Code);
        Item.Modify(true);
        LibraryPurchase.CreatePurchHeader(PurchaseHeader, PurchaseHeader."Document Type"::Order, '');
        LibraryPurchase.CreatePurchaseLine(PurchaseLine, PurchaseHeader, PurchaseLine.Type::Item, Item."No.", 10);
    end;

    local procedure SourceObject(PurchaseLine: Record "Purchase Line") Source: JsonObject
    begin
        Source.Add('type', 'PurchaseLine');
        Source.Add('systemId', Format(PurchaseLine.SystemId, 0, 4));
    end;

    local procedure AssignmentRequest(PurchaseLine: Record "Purchase Line"; LotNo: Text; SerialNo: Text; Quantity: Decimal) Request: JsonObject
    var
        Entry: JsonObject;
        Entries: JsonArray;
    begin
        Request.Add('source', SourceObject(PurchaseLine));
        Entry.Add('lotNo', LotNo);
        Entry.Add('serialNo', SerialNo);
        Entry.Add('quantity', Quantity);
        Entries.Add(Entry);
        Request.Add('entries', Entries);
    end;

    local procedure ExecuteTracking(Request: JsonObject; DeleteMode: Boolean; var Response: JsonObject)
    var
        TempArgument: Record "Message Argument ori" temporary;
        TrackingWrite: Codeunit "Inventory Tracking Write ori";
    begin
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        if DeleteMode then
            TrackingWrite.SetDeleteMode();
        TrackingWrite.Run(TempArgument);
        Response := TempArgument.GetResponseJson();
    end;

    local procedure FilterSourceEntries(PurchaseLine: Record "Purchase Line"; var ReservationEntry: Record "Reservation Entry")
    begin
        ReservationEntry.Reset();
        ReservationEntry.SetRange("Source Type", Database::"Purchase Line");
        ReservationEntry.SetRange("Source Subtype", PurchaseLine."Document Type".AsInteger());
        ReservationEntry.SetRange("Source ID", PurchaseLine."Document No.");
        ReservationEntry.SetRange("Source Ref. No.", PurchaseLine."Line No.");
    end;

    local procedure AssertStatus(Response: JsonObject; Expected: Text)
    var
        Token: JsonToken;
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.IsTrue(Response.Get('status', Token), ResponseText);
        Assert.AreEqual(Expected, Token.AsValue().AsText(), ResponseText);
    end;
}
