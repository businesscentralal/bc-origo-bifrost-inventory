namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Tracking;
using Microsoft.Inventory.Transfer;
using Microsoft.Purchases.Document;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issue 355: read and preview types refuse an unknown data key and accept every documented one.</summary>
codeunit 97945 "Inv Unknown Key Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryPurchase: Codeunit "Library - Purchase";
        LibraryWarehouse: Codeunit "Library - Warehouse";
        TransferHelper: Codeunit "Transfer Order Test Helper";

    [Test]
    procedure UnknownKeyIsRefusedByAllTenTypes1033()
    begin
        VerifyRefusals(1033);
    end;

    [Test]
    procedure UnknownKeyIsRefusedByAllTenTypes1039()
    begin
        VerifyRefusals(1039);
    end;

    [Test]
    procedure TrackingGetRefusesUnknownSourceKeys()
    var
        Request: JsonObject;
        Source: JsonObject;
        Response: JsonObject;
    begin
        Initialize();
        Source.Add('type', 'PurchaseLine');
        Source.Add('systemId', Format(CreateGuid(), 0, 4));
        Source.Add('transferDirektion', 'Inbound');
        Source.Add('other', 1);
        Request.Add('source', Source);

        // The first unknown key of source is named, before the source line is looked up.
        Execute("Message Type ori"::"Inventory.Tracking.Get", Request, 1033, Response);
        AssertText(Response, 'code', 'UnknownParameter');
        AssertText(Response, 'parameter', 'source.transferDirektion');
        AssertText(Response, 'received', 'transferDirektion');
        AssertText(Response, 'expected', 'type, systemId, transferDirection');
        AssertNoWarnings(Response);

        // A data key is checked before any key of source, also when source comes first.
        Request.Add('bogus', 1);
        Execute("Message Type ori"::"Inventory.Tracking.Get", Request, 1039, Response);
        AssertText(Response, 'parameter', 'bogus');
        AssertNoWarnings(Response);

        // A source that is not an object keeps its own refusal.
        Clear(Request);
        Request.Add('source', 'PurchaseLine');
        Execute("Message Type ori"::"Inventory.Tracking.Get", Request, 1033, Response);
        AssertText(Response, 'code', 'InvalidParameterFormat');
    end;

    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure UnknownKeyIsRefusedWithRestrictedPermissions()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
        Response: JsonObject;
    begin
        LowerPermissions.SetOutsideO365Scope();
        Initialize();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Request.Add('asOfDate', '2026-01-31');
        Request.Add('itemNo', 'ANY');

        Execute("Message Type ori"::"Inventory.Valuation.Get", Request, 1033, Response);
        LowerPermissions.SetOutsideO365Scope();

        AssertText(Response, 'code', 'UnknownParameter');
        AssertText(Response, 'parameter', 'itemNo');
    end;

    [Test]
    procedure DataThatIsNotAnObjectIsLeftToTheFormatValidation()
    var
        Payload: Text;
        Payloads: List of [Text];
        Response: JsonObject;
        MessageId: Guid;
    begin
        // The key check runs first and must not hide the typed answer to a wrong JSON shape.
        Initialize();
        Payloads.Add('[]');
        Payloads.Add('[{"bogus":1}]');
        Payloads.Add('not json');
        foreach Payload in Payloads do begin
            Response := Dispatch("Message Type ori"::"Inventory.TransferOrder.Statistics", Payload, MessageId);
            AssertText(Response, 'code', 'InvalidParameterFormat');
            AssertText(Response, 'parameter', 'data');
            AssertText(Response, 'expected', 'a JSON object');
        end;
    end;

    [Test]
    procedure RefusalKeepsTheStoredRequest()
    var
        TempBlob: Codeunit "Temp Blob";
        MessageRef: RecordRef;
        Response: JsonObject;
        InStream: InStream;
        MessageId: Guid;
        StoredRequest: Text;
        PayloadTok: Label '{"itemNo":"ANY","bogus":1}', Locked = true;
    begin
        Initialize();
        Response := Dispatch("Message Type ori"::"Inventory.TrackingAvailability.Get", PayloadTok, MessageId);
        AssertText(Response, 'code', 'UnknownParameter');
        AssertNoWarnings(Response);

        // Foundation's message table (10077897) is internal: field 1 is Id and field 8 is Request Data.
        MessageRef.Open(10077897);
        MessageRef.Field(1).SetRange(MessageId);
        MessageRef.FindFirst();
        TempBlob.FromRecordRef(MessageRef, 8);
        TempBlob.CreateInStream(InStream, TextEncoding::UTF8);
        InStream.Read(StoredRequest);
        Assert.AreEqual(PayloadTok, StoredRequest, 'The message log keeps the request as it was sent.');
    end;

    [Test]
    procedure HelpOfAllTenTypesDescribesTheRefusal()
    var
        MessageType: Enum "Message Type ori";
    begin
        foreach MessageType in Types() do
            VerifyHelp(MessageType);
    end;

    [Test]
    procedure ReservationGetAcceptsEveryDocumentedKey()
    var
        PurchaseLine: Record "Purchase Line";
        Entry: Record "Reservation Entry";
        Request: JsonObject;
    begin
        Initialize();
        CreateTrackedPurchaseLine(PurchaseLine);
        Entry.SetRange("Source Type", Database::"Purchase Line");
        Entry.SetRange("Source ID", PurchaseLine."Document No.");
        Entry.FindFirst();
        Request.Add('itemNo', PurchaseLine."No.");
        Request.Add('entryNo', Entry."Entry No.");
        Request.Add('sourceType', Database::"Purchase Line");
        Request.Add('sourceSubtype', 1);
        Request.Add('sourceNo', PurchaseLine."Document No.");
        Request.Add('sourceLineNo', PurchaseLine."Line No.");
        Request.Add('sourceProdOrderLine', 0);
        AssertSucceeds("Message Type ori"::"Inventory.Reservation.Get", Request);
        Request.Add('sourceBatchName', 'NONE');
        AssertSucceeds("Message Type ori"::"Inventory.Reservation.Get", Request);
    end;

    [Test]
    procedure TransferOrderReadsAcceptEveryIdentifierKey()
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        TransitLocation: Record Location;
        Item: Record Item;
        Header: Record "Transfer Header";
        Request: JsonObject;
        KeyName: Text;
        Value: Text;
    begin
        Initialize();
        TransferHelper.SetupLocationsAndItem(FromLocation, ToLocation, TransitLocation, Item, 100);
        TransferHelper.CreateTransferHeader(Header, FromLocation.Code, ToLocation.Code, TransitLocation.Code);
        TransferHelper.CreateTransferLine(Header, Item."No.", 10);
        Codeunit.Run(Codeunit::"Release Transfer Document", Header);
        Header.Get(Header."No.");

        foreach KeyName in 'documentNo,transferOrderNo,no,systemId,recordSystemId,id'.Split(',') do begin
            if KeyName in ['systemId', 'recordSystemId', 'id'] then
                Value := Format(Header.SystemId, 0, 4)
            else
                Value := Header."No.";
            Clear(Request);
            Request.Add(KeyName, Value);
            AssertSucceeds("Message Type ori"::"Inventory.TransferOrder.Statistics", Request);
            Request.Add('postingType', 'Ship');
            AssertSucceeds("Message Type ori"::"Inventory.TransferOrder.PreviewPost", Request);
        end;
    end;

    [Test]
    procedure UndoReceiptKeepsItsAnswerAndThePostedReceipt()
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        TransitLocation: Record Location;
        Item: Record Item;
        Header: Record "Transfer Header";
        Receipt: Record "Transfer Receipt Header";
        ReceiptLine: Record "Transfer Receipt Line";
        Ledger: Record "Item Ledger Entry";
        Request: JsonObject;
        Response: JsonObject;
        ModifiedAt: DateTime;
        Entries: Integer;
        LineCount: Integer;
        TransferNo: Code[20];
    begin
        Initialize();
        TransferHelper.SetupLocationsAndItem(FromLocation, ToLocation, TransitLocation, Item, 10);
        TransferHelper.CreateTransferHeader(Header, FromLocation.Code, ToLocation.Code, TransitLocation.Code);
        TransferHelper.CreateTransferLine(Header, Item."No.", 3);
        TransferNo := Header."No.";
        LibraryWarehouse.PostTransferOrder(Header, true, true);
        Receipt.SetRange("Transfer Order No.", TransferNo);
        Receipt.FindFirst();
        ModifiedAt := Receipt.SystemModifiedAt;
        ReceiptLine.SetRange("Document No.", Receipt."No.");
        LineCount := ReceiptLine.Count();
        Entries := Ledger.Count();

        Request.Add('documentNo', Receipt."No.");
        Execute("Message Type ori"::"Inventory.Transfer.UndoReceipt", Request, 1033, Response);
        AssertText(Response, 'code', 'PreconditionFailed');
        Request.Add('expectedCount', 1);
        Execute("Message Type ori"::"Inventory.Transfer.UndoReceipt", Request, 1033, Response);
        AssertText(Response, 'code', 'PreconditionFailed');
        Request.Add('bogus', 1);
        Execute("Message Type ori"::"Inventory.Transfer.UndoReceipt", Request, 1033, Response);
        AssertText(Response, 'code', 'UnknownParameter');

        Assert.IsTrue(Receipt.Get(Receipt."No."), 'The posted receipt remains.');
        Assert.AreEqual(ModifiedAt, Receipt.SystemModifiedAt, 'The posted receipt is unchanged.');
        Assert.AreEqual(LineCount, ReceiptLine.Count(), 'The receipt lines are unchanged.');
        Assert.AreEqual(Entries, Ledger.Count(), 'Nothing is posted.');
    end;

    [Test]
    procedure ValuationAndRevaluationAcceptEveryDocumentedKey()
    var
        Item: Record Item;
        Request: JsonObject;
    begin
        Initialize();
        LibraryInventory.CreateItem(Item);
        AddStock(Item."No.", '');
        Request.Add('asOfDate', Format(WorkDate(), 0, 9));
        Request.Add('itemFilter', Item."No.");
        Request.Add('locationFilter', 'BF97945');
        Request.Add('variantFilter', 'BF*');
        Request.Add('inventoryPostingGroupFilter', 'BF*');
        Request.Add('take', 10);
        Request.Add('skip', 0);
        AssertSucceeds("Message Type ori"::"Inventory.Valuation.Get", Request);

        Clear(Request);
        Request.Add('itemNo', Item."No.");
        AssertSucceeds("Message Type ori"::"Inventory.Revaluation.Calculate", Request);
    end;

    [Test]
    procedure TrackingReadsAcceptEveryItemSelectionKey()
    var
        Item: Record Item;
        Request: JsonObject;
        MessageType: Enum "Message Type ori";
        KeyName: Text;
    begin
        Initialize();
        LibraryInventory.CreateItem(Item);
        AddStock(Item."No.", 'BF-LOT');
        foreach MessageType in TrackingTypes() do
            foreach KeyName in 'itemNo,itemId,id,systemId,recordSystemId,tableView'.Split(',') do begin
                Request := ItemSelector(Item, KeyName);
                Request.Add('locationFilter', 'BF97945');
                Request.Add('locationCode', 'BF97945');
                Request.Add('variantCode', '');
                Request.Add('lotNo', 'BF-LOT');
                Request.Add('serialNo', '');
                Request.Add('packageNo', '');
                Request.Add('skip', 0);
                Request.Add('take', 10);
                AssertSucceeds(MessageType, Request);
            end;
    end;

    [Test]
    procedure TrackingGetAcceptsEveryDocumentKey()
    var
        PurchaseLine: Record "Purchase Line";
        Request: JsonObject;
        Source: JsonObject;
    begin
        Initialize();
        CreateTrackedPurchaseLine(PurchaseLine);
        Source.Add('type', 'PurchaseLine');
        Source.Add('systemId', Format(PurchaseLine.SystemId, 0, 4));
        Source.Add('transferDirection', 'Outbound');
        Request.Add('source', Source);
        AssertSucceeds("Message Type ori"::"Inventory.Tracking.Get", Request);

        Clear(Request);
        Request.Add('documentType', 'Purchase.Order');
        Request.Add('documentNo', PurchaseLine."Document No.");
        Request.Add('lineNo', PurchaseLine."Line No.");
        Request.Add('transferDirection', 'Outbound');
        AssertSucceeds("Message Type ori"::"Inventory.Tracking.Get", Request);

        Clear(Request);
        Request.Add('documentType', 'Purchase.Order');
        Request.Add('systemId', Format(PurchaseLine.SystemId, 0, 4));
        AssertSucceeds("Message Type ori"::"Inventory.Tracking.Get", Request);
    end;

    [Test]
    procedure TrackingInfoGetAcceptsEveryDocumentedKey()
    var
        Item: Record Item;
        LotInfo: Record "Lot No. Information";
        SerialInfo: Record "Serial No. Information";
        PackageInfo: Record "Package No. Information";
        Request: JsonObject;
        KeyName: Text;
        NumberKey: Text;
    begin
        Initialize();
        LibraryInventory.CreateItem(Item);
        LotInfo."Item No." := Item."No.";
        LotInfo."Lot No." := 'BF-NO';
        LotInfo.Insert();
        SerialInfo."Item No." := Item."No.";
        SerialInfo."Serial No." := 'BF-NO';
        SerialInfo.Insert();
        PackageInfo."Item No." := Item."No.";
        PackageInfo."Package No." := 'BF-NO';
        PackageInfo.Insert();

        foreach NumberKey in 'lotNo,serialNo,packageNo'.Split(',') do
            foreach KeyName in 'itemNo,itemId,id,systemId,recordSystemId,tableView'.Split(',') do begin
                Request := ItemSelector(Item, KeyName);
                Request.Add('variantCode', '');
                Request.Add(NumberKey, 'BF-NO');
                AssertSucceeds("Message Type ori"::"Inventory.TrackingInfo.Get", Request);
            end;
    end;

    [Test]
    procedure ReclassPreviewAcceptsEveryDocumentedKey()
    var
        Item: Record Item;
        Location: Record Location;
        JournalTemplate: Record "Item Journal Template";
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Request: JsonObject;
        LineIds: JsonArray;
    begin
        Initialize();
        LibraryInventory.CreateItem(Item);
        CreateStock(Item);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, "Item Journal Template Type"::Transfer);
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
        LibraryInventory.CreateItemJournalLine(Line, JournalTemplate.Name, Batch.Name, Line."Entry Type"::Transfer, Item."No.", 2);
        Line.Validate("New Location Code", Location.Code);
        Line.Modify(true);
        LineIds.Add(Format(Line.SystemId, 0, 4));
        Commit();

        Request.Add('journalTemplateName', JournalTemplate.Name);
        Request.Add('journalBatchName', Batch.Name);
        Request.Add('lineSystemIds', LineIds);
        AssertSucceeds("Message Type ori"::"Inventory.Reclassification.PreviewPost", Request);

        Clear(Request);
        Request.Add('templateName', JournalTemplate.Name);
        Request.Add('batchName', Batch.Name);
        AssertSucceeds("Message Type ori"::"Inventory.Reclassification.PreviewPost", Request);
    end;

    local procedure VerifyRefusals(LanguageId: Integer)
    var
        Request: JsonObject;
        Response: JsonObject;
        MessageType: Enum "Message Type ori";
        Token: JsonToken;
    begin
        Initialize();
        // No identifier is sent: the key is refused before any record is looked up.
        Request.Add('bogus', 'x');
        Request.Add('second', 'y');
        foreach MessageType in Types() do begin
            Execute(MessageType, Request, LanguageId, Response);
            AssertText(Response, 'status', 'Error');
            AssertText(Response, 'code', 'UnknownParameter');
            AssertText(Response, 'parameter', 'bogus');
            AssertText(Response, 'received', 'bogus');
            AssertNoWarnings(Response);
            Assert.IsTrue(Response.Get('expected', Token) and (Token.AsValue().AsText() <> ''), 'The allowed keys are listed.');
            if LanguageId = 1039 then begin
                AssertContains(Response, 'error', 'óþekktan lykil');
                AssertContains(Response, 'nextStep', 'Leyfðir lyklar');
            end else begin
                AssertContains(Response, 'error', 'unknown key');
                AssertContains(Response, 'nextStep', 'Allowed keys');
            end;
        end;
    end;

    local procedure VerifyHelp(MessageType: Enum "Message Type ori")
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Token: JsonToken;
        Entry: JsonToken;
        Value: JsonToken;
        ErrorEntries: Integer;
        WarningFields: Integer;
        ChapterText: Text;
    begin
        ContractMgt.GetContract(MessageType, Contract);
        Assert.IsTrue(Contract.Get('errors', Token), 'Errors chapter.');
        foreach Entry in Token.AsArray() do
            if Entry.AsObject().Get('code', Value) then
                if Value.AsValue().AsText() = 'UnknownParameter' then
                    ErrorEntries += 1;
        Assert.AreEqual(1, ErrorEntries, 'One UnknownParameter entry: ' + Format(MessageType));
        Assert.IsTrue(Contract.Get('response', Token), 'Response chapter.');
        Token.AsObject().Get('fields', Token);
        foreach Entry in Token.AsArray() do
            if Entry.AsObject().Get('name', Value) then
                if Value.AsValue().AsText() = 'warnings' then begin
                    WarningFields += 1;
                    Entry.WriteTo(ChapterText);
                    Assert.IsTrue(ChapterText.Contains('UnknownParameter'), 'The warnings text names the refusal.');
                end;
        Assert.AreEqual(1, WarningFields, 'One warnings field: ' + Format(MessageType));
    end;

    local procedure Types() List: List of [Enum "Message Type ori"]
    begin
        List.Add("Message Type ori"::"Inventory.Reservation.Get");
        List.Add("Message Type ori"::"Inventory.TransferOrder.Statistics");
        List.Add("Message Type ori"::"Inventory.TransferOrder.PreviewPost");
        List.Add("Message Type ori"::"Inventory.Valuation.Get");
        List.Add("Message Type ori"::"Inventory.Reclassification.PreviewPost");
        List.Add("Message Type ori"::"Inventory.Revaluation.Calculate");
        List.Add("Message Type ori"::"Inventory.Tracking.Get");
        List.Add("Message Type ori"::"Inventory.TrackingAvailability.Get");
        List.Add("Message Type ori"::"Inventory.TrackingInfo.Get");
        List.Add("Message Type ori"::"Inventory.Transfer.UndoReceipt");
    end;

    local procedure TrackingTypes() List: List of [Enum "Message Type ori"]
    begin
        List.Add("Message Type ori"::"Inventory.Tracking.Get");
        List.Add("Message Type ori"::"Inventory.TrackingAvailability.Get");
    end;

    local procedure Initialize()
    var
        Setup: Record "Inventory Setup ori";
    begin
        Setup.InsertIfNotExists();
        Setup.Get();
        Setup."Transfer Orders" := true;
        Setup.Reservations := true;
        Setup."Item Tracking" := true;
        Setup.Costing := true;
        Setup.Reclassification := true;
        Setup.Modify(true);
    end;

    local procedure Execute(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer; var Response: JsonObject)
    begin
        Clear(Response);
        TransferHelper.ProcessMessage(MessageType, Request, LanguageId, Response);
    end;

    local procedure AssertSucceeds(MessageType: Enum "Message Type ori"; Request: JsonObject)
    var
        Response: JsonObject;
        Token: JsonToken;
        ResponseText: Text;
        RequestText: Text;
    begin
        Execute(MessageType, Request, 1033, Response);
        Response.WriteTo(ResponseText);
        Request.WriteTo(RequestText);
        Assert.IsTrue(Response.Get('status', Token), ResponseText);
        Assert.AreEqual('Success', Token.AsValue().AsText(), Format(MessageType) + ' ' + RequestText + ' ' + ResponseText);
        Assert.IsFalse(ResponseText.Contains('UnknownParameter'), ResponseText);
    end;

    local procedure Dispatch(MessageType: Enum "Message Type ori"; Payload: Text; var MessageId: Guid) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        EmptyTaskId: Guid;
        ResponseTime: Duration;
        ResponseText: Text;
    begin
        Clear(MessageId);
        RequestContent.AddText(Payload);
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', '', '', RequestContent,
            EmptyTaskId, 1033, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
    end;

    local procedure AssertNoWarnings(Response: JsonObject)
    var
        ResponseText: Text;
    begin
        // Foundation's warning says that the key may be ignored, which contradicts the refusal.
        Response.WriteTo(ResponseText);
        Assert.IsFalse(Response.Contains('warnings'), ResponseText);
    end;

    local procedure AssertText(Response: JsonObject; KeyName: Text; Expected: Text)
    var
        Token: JsonToken;
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.IsTrue(Response.Get(KeyName, Token), ResponseText);
        Assert.AreEqual(Expected, Token.AsValue().AsText(), ResponseText);
    end;

    local procedure AssertContains(Response: JsonObject; KeyName: Text; Expected: Text)
    var
        Token: JsonToken;
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.IsTrue(Response.Get(KeyName, Token), ResponseText);
        Assert.IsTrue(Token.AsValue().AsText().Contains(Expected), ResponseText);
    end;

    local procedure ItemSelector(Item: Record Item; KeyName: Text) Request: JsonObject
    begin
        case KeyName of
            'itemNo':
                Request.Add(KeyName, Item."No.");
            'tableView':
                Request.Add(KeyName, 'WHERE(No.=CONST(' + Item."No." + '))');
            else
                Request.Add(KeyName, Format(Item.SystemId, 0, 4));
        end;
    end;

    local procedure CreateTrackedPurchaseLine(var PurchaseLine: Record "Purchase Line")
    var
        Item: Record Item;
        TrackingCode: Record "Item Tracking Code";
        PurchaseHeader: Record "Purchase Header";
        SourceSpecification: Record "Tracking Specification";
        TempSpecification: Record "Tracking Specification" temporary;
        PurchaseReserve: Codeunit "Purch. Line-Reserve";
        TrackingLines: Page "Item Tracking Lines";
    begin
        LibraryInventory.CreateItemTrackingCode(TrackingCode);
        TrackingCode."Lot Specific Tracking" := true;
        TrackingCode.Modify(true);
        LibraryInventory.CreateItem(Item);
        Item.Validate("Item Tracking Code", TrackingCode.Code);
        Item.Modify(true);
        LibraryPurchase.CreatePurchHeader(PurchaseHeader, PurchaseHeader."Document Type"::Order, '');
        LibraryPurchase.CreatePurchaseLine(PurchaseLine, PurchaseHeader, PurchaseLine.Type::Item, Item."No.", 10);
        PurchaseReserve.InitFromPurchLine(SourceSpecification, PurchaseLine);
        TempSpecification := SourceSpecification;
        TempSpecification."Entry No." := 1;
        TempSpecification."Lot No." := 'BF-LOT';
        TempSpecification."Quantity (Base)" := 2;
        TempSpecification.Insert();
        TrackingLines.SetBlockCommit(true);
        TrackingLines.RegisterItemTrackingLines(SourceSpecification, WorkDate(), TempSpecification);
    end;

    local procedure CreateStock(var Item: Record Item)
    var
        JournalTemplate: Record "Item Journal Template";
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
    begin
        LibraryInventory.CreateItemJournalTemplate(JournalTemplate);
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
        LibraryInventory.CreateItemJournalLine(Line, JournalTemplate.Name, Batch.Name, Line."Entry Type"::"Positive Adjmt.", Item."No.", 10);
        LibraryInventory.PostItemJournalLine(JournalTemplate.Name, Batch.Name);
    end;

    local procedure AddStock(ItemNo: Code[20]; LotNo: Code[50])
    var
        Ledger: Record "Item Ledger Entry";
        EntryNo: Integer;
    begin
        // Test-only open stock; the test transaction is rolled back by the test runner.
        if Ledger.FindLast() then
            EntryNo := Ledger."Entry No.";
        Ledger.Init();
        Ledger."Entry No." := EntryNo + 1;
        Ledger."Item No." := ItemNo;
        Ledger."Location Code" := 'BF97945';
        Ledger."Lot No." := LotNo;
        Ledger."Posting Date" := WorkDate();
        Ledger.Quantity := 5;
        Ledger."Remaining Quantity" := 5;
        Ledger.Open := true;
        Ledger.Positive := true;
        Ledger.Insert();
    end;
}
