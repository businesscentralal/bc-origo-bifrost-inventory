namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Tracking;
using Microsoft.Inventory.Transfer;
using Microsoft.Manufacturing.Document;
using Microsoft.Service.Document;
using Microsoft.Service.Test;
using Microsoft.Sales.Document;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Native tests for Inventory.Reservation.Create, .Get and .Cancel against a real source line (#7, #122, #125).</summary>
codeunit 96946 "Reservation Create Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        DomainSetup: Codeunit "Inventory Test Library ori";
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Transfer Order Test Helper";

    [Test]
    procedure Create_TransferLine_ReservesAndCancelRemovesPair()
    var
        Item: Record Item;
        TransferHeader: Record "Transfer Header";
        TransferLine: Record "Transfer Line";
        ReservationEntry: Record "Reservation Entry";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
        EntryNo: Integer;
    begin
        DomainSetup.EnableReservations();
        // [GIVEN] A released transfer order line for 6 of an item with 10 on hand at the from location.
        CreateTransferLine(Item, TransferHeader, TransferLine, 10, 6);

        // [WHEN] Reservation.Create reserves 3 against the outbound transfer line.
        RequestJson.Add('sourceType', Database::"Transfer Line");
        RequestJson.Add('sourceNo', TransferHeader."No.");
        RequestJson.Add('sourceLineNo', TransferLine."Line No.");
        RequestJson.Add('quantity', 3);
        RequestJson.Add('itemNo', Item."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", RequestJson, ResponseJson);

        // [THEN] Success with the entry number and the reserved quantity, and both sides of the pair exist.
        AssertStatus(ResponseJson, 'Success');
        Assert.IsTrue(ResponseJson.Get('entryNo', Token), 'entryNo missing');
        EntryNo := Token.AsValue().AsInteger();
        Assert.AreNotEqual(0, EntryNo, 'entryNo must be populated');
        Assert.IsTrue(ResponseJson.Get('quantity', Token), 'quantity missing');
        Assert.AreEqual(3, Token.AsValue().AsDecimal(), 'Reserved quantity');
        Assert.IsTrue(ResponseJson.Get('fullAutoReservation', Token), 'fullAutoReservation missing');
        Assert.IsTrue(Token.AsValue().AsBoolean(), 'The full quantity is available');
        ReservationEntry.SetRange("Entry No.", EntryNo);
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        Assert.AreEqual(2, ReservationEntry.Count(), 'A reservation is a pair of entries sharing the entry number');
        ReservationEntry.SetRange(Positive, false);
        ReservationEntry.FindFirst();
        Assert.AreEqual(Database::"Transfer Line", ReservationEntry."Source Type", 'The demand side is the transfer line');
        Assert.AreEqual(TransferHeader."No.", ReservationEntry."Source ID", 'Demand source no.');

        // [WHEN] Reservation.Cancel is called with that entry number.
        Clear(RequestJson);
        Clear(ResponseJson);
        RequestJson.Add('entryNo', EntryNo);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", RequestJson, ResponseJson);

        // [THEN] Success and no reservation with that number is left.
        AssertStatus(ResponseJson, 'Success');
        ReservationEntry.Reset();
        ReservationEntry.SetRange("Entry No.", EntryNo);
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        Assert.IsTrue(ReservationEntry.IsEmpty(), 'The reservation pair is cancelled');
    end;

    [Test]
    procedure Create_NoSupply_ReturnsPreconditionFailed()
    var
        Item: Record Item;
        TransferHeader: Record "Transfer Header";
        TransferLine: Record "Transfer Line";
        ReservationEntry: Record "Reservation Entry";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
    begin
        DomainSetup.EnableReservations();
        // [GIVEN] A transfer line for an item with nothing on hand.
        CreateTransferLine(Item, TransferHeader, TransferLine, 0, 2);

        // [WHEN] Reservation.Create is called.
        RequestJson.Add('sourceType', Database::"Transfer Line");
        RequestJson.Add('sourceNo', TransferHeader."No.");
        RequestJson.Add('sourceLineNo', TransferLine."Line No.");
        RequestJson.Add('quantity', 2);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", RequestJson, ResponseJson);

        // [THEN] PreconditionFailed and no reservation entry exists for the line.
        AssertStatus(ResponseJson, 'Error');
        Assert.IsTrue(ResponseJson.Get('code', Token), 'code missing');
        Assert.AreEqual('PreconditionFailed', Token.AsValue().AsText(), 'Nothing to reserve');
        ReservationEntry.SetRange("Source Type", Database::"Transfer Line");
        ReservationEntry.SetRange("Source ID", TransferHeader."No.");
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        Assert.IsTrue(ReservationEntry.IsEmpty(), 'No reservation was written');
    end;

    [Test]
    procedure Create_MissingSourceType_ReturnsMissingParameter()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
    begin
        DomainSetup.EnableReservations();
        // [GIVEN] A request without sourceType.
        RequestJson.Add('sourceNo', 'TO-NONE');
        RequestJson.Add('sourceLineNo', 10000);
        RequestJson.Add('quantity', 1);
        // [WHEN] Reservation.Create runs.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", RequestJson, ResponseJson);
        // [THEN] MissingParameter names sourceType.
        AssertStatus(ResponseJson, 'Error');
        Assert.IsTrue(ResponseJson.Get('code', Token), 'code missing');
        Assert.AreEqual('MissingParameter', Token.AsValue().AsText(), 'code');
        Assert.IsTrue(ResponseJson.Get('parameter', Token), 'parameter missing');
        Assert.AreEqual('sourceType', Token.AsValue().AsText(), 'parameter');
    end;

    [Test]
    procedure Create_UnknownSourceLine_ReturnsRecordNotFound()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
    begin
        DomainSetup.EnableReservations();
        // [GIVEN] A transfer line reference that does not exist.
        RequestJson.Add('sourceType', Database::"Transfer Line");
        RequestJson.Add('sourceNo', 'NO-SUCH-TO');
        RequestJson.Add('sourceLineNo', 10000);
        RequestJson.Add('quantity', 1);
        // [WHEN] Reservation.Create runs.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", RequestJson, ResponseJson);
        // [THEN] RecordNotFound.
        AssertStatus(ResponseJson, 'Error');
        Assert.IsTrue(ResponseJson.Get('code', Token), 'code missing');
        Assert.AreEqual('RecordNotFound', Token.AsValue().AsText(), 'code');
    end;

    [Test]
    procedure Create_UnsupportedSourceTypeOrZeroQuantity_ReturnsInvalidParameter()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
    begin
        DomainSetup.EnableReservations();
        // [GIVEN] An unsupported source table (Item Ledger Entry, 32).
        RequestJson.Add('sourceType', 32);
        RequestJson.Add('sourceNo', 'X');
        RequestJson.Add('sourceLineNo', 1);
        RequestJson.Add('quantity', 1);
        // [WHEN] Reservation.Create runs.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", RequestJson, ResponseJson);
        // [THEN] InvalidParameter on sourceType.
        AssertStatus(ResponseJson, 'Error');
        Assert.IsTrue(ResponseJson.Get('parameter', Token), 'parameter missing');
        Assert.AreEqual('sourceType', Token.AsValue().AsText(), 'parameter');

        // [GIVEN] A zero quantity.
        Clear(RequestJson);
        Clear(ResponseJson);
        RequestJson.Add('sourceType', Database::"Transfer Line");
        RequestJson.Add('sourceNo', 'X');
        RequestJson.Add('sourceLineNo', 1);
        RequestJson.Add('quantity', 0);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", RequestJson, ResponseJson);
        // [THEN] InvalidParameter on quantity.
        AssertStatus(ResponseJson, 'Error');
        Assert.IsTrue(ResponseJson.Get('parameter', Token), 'parameter missing');
        Assert.AreEqual('quantity', Token.AsValue().AsText(), 'parameter');
    end;

    [Test]
    procedure Cancel_UnknownEntry_ReturnsRecordNotFound()
    var
        ReservationEntry: Record "Reservation Entry";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
        EntryNo: Integer;
    begin
        DomainSetup.EnableReservations();
        // [GIVEN] An entry number above every existing reservation entry.
        ReservationEntry.SetLoadFields("Entry No.");
        if ReservationEntry.FindLast() then
            EntryNo := ReservationEntry."Entry No.";
        RequestJson.Add('entryNo', EntryNo + 1000);
        // [WHEN] Reservation.Cancel runs.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", RequestJson, ResponseJson);
        // [THEN] RecordNotFound on entryNo.
        AssertStatus(ResponseJson, 'Error');
        Assert.IsTrue(ResponseJson.Get('code', Token), 'code missing');
        Assert.AreEqual('RecordNotFound', Token.AsValue().AsText(), 'code');
        Assert.IsTrue(ResponseJson.Get('parameter', Token), 'parameter missing');
        Assert.AreEqual('entryNo', Token.AsValue().AsText(), 'parameter');
        // [THEN] The refusal carries received, expected and an actionable nextStep (#151 refusal contract, #169).
        Assert.IsTrue(ResponseJson.Get('received', Token), 'received missing');
        Assert.AreEqual(Format(EntryNo + 1000, 0, 9), Token.AsValue().AsText(), 'received');
        Assert.IsTrue(ResponseJson.Get('expected', Token), 'expected missing');
        Assert.AreNotEqual('', Token.AsValue().AsText(), 'expected must not be empty');
        Assert.IsTrue(ResponseJson.Get('nextStep', Token), 'nextStep missing');
        Assert.IsTrue(Token.AsValue().AsText().Contains('Inventory.Reservation.Get'), 'nextStep names Inventory.Reservation.Get');
    end;

    [Test]
    procedure Scenario_AC03_CreateSales_ItemReserveNever_RefusesWithoutWrites()
    begin
        VerifySalesEligibility('itemNever');
    end;

    [Test]
    procedure Scenario_AC03_CreateSales_LineReserveNever_RefusesWithoutWrites()
    begin
        VerifySalesEligibility('lineNever');
    end;

    [Test]
    procedure Scenario_AC03_CreateSales_DropShipment_RefusesWithoutWrites()
    begin
        VerifySalesEligibility('drop');
    end;

    [Test]
    procedure Scenario_AC03_CreateSales_SpecialOrder_RefusesWithoutWrites()
    begin
        VerifySalesEligibility('special');
    end;

    [Test]
    procedure Scenario_AC03_CreateSales_NoShipmentDate_RefusesWithoutWrites()
    begin
        VerifySalesEligibility('date');
    end;

    [Test]
    procedure Scenario_AC03_CreateSales_Eligible_ReservesAndCancelsPair()
    begin
        VerifySalesEligibility('valid');
    end;

    [Test]
    procedure Scenario_AC03_Cancel_MixedStatus_PreservesPair()
    begin
        VerifyCancelConsistency('status');
    end;

    [Test]
    procedure Scenario_AC03_Cancel_MissingSupply_PreservesPair()
    begin
        VerifyCancelConsistency('missing');
    end;

    [Test]
    procedure Scenario_AC03_Cancel_UnequalBaseQuantity_PreservesPair()
    begin
        VerifyCancelConsistency('quantity');
    end;

    [Test]
    procedure Scenario_AC03_Cancel_DifferentItem_PreservesPair()
    begin
        VerifyCancelConsistency('item');
    end;

    [Test]
    procedure Scenario_Issue7_AC2_GetBySourceLine_ReturnsOnlyThatLine()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        OtherLine: Record "Sales Line";
        Request: JsonObject;
        Response: JsonObject;
        Entries: JsonArray;
        EntryToken: JsonToken;
        Token: JsonToken;
        EntryObject: JsonObject;
    begin
        // [GIVEN] Two reserved lines of one sales order.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 10, 3);
        AddSalesLine(SalesHeader, SalesLine, OtherLine, 2);
        ReserveSalesLine(SalesHeader, SalesLine, 2);
        ReserveSalesLine(SalesHeader, OtherLine, 1);

        // [WHEN] Reservation.Get reads the first line.
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceSubtype', 1);
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Get", Request, Response);

        // [THEN] Only the demand entries of that line come back, with source, tracking and sign fields.
        AssertStatus(Response, 'Success');
        Response.Get('entries', Token);
        Entries := Token.AsArray();
        Assert.AreNotEqual(0, Entries.Count(), 'The line has reservation entries.');
        foreach EntryToken in Entries do begin
            EntryObject := EntryToken.AsObject();
            EntryObject.Get('sourceRefNo', Token);
            Assert.AreEqual(SalesLine."Line No.", Token.AsValue().AsInteger(), 'Only the requested line.');
            EntryObject.Get('sourceType', Token);
            Assert.AreEqual(Database::"Sales Line", Token.AsValue().AsInteger(), 'sourceType of the demand side.');
            EntryObject.Get('positive', Token);
            Assert.IsFalse(Token.AsValue().AsBoolean(), 'A sales line is the demand side.');
            EntryObject.Get('quantityBase', Token);
            Assert.IsTrue(Token.AsValue().AsDecimal() < 0, 'The stored sign is kept.');
            Assert.IsTrue(EntryObject.Contains('lotNo') and EntryObject.Contains('serialNo') and EntryObject.Contains('packageNo'), 'Tracking keys are answered.');
            EntryObject.Get('reservationStatus', Token);
            Assert.AreEqual('Reservation', Token.AsValue().AsText(), 'Status by name.');
        end;
    end;

    [Test]
    procedure Scenario_Issue7_AC3_GetByEntryNo_ReturnsPairAndUnknownIsRecordNotFound()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ReservationEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        EntryNo: Integer;
    begin
        // [GIVEN] One reservation on a sales line.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 10, 3);
        EntryNo := ReserveSalesLine(SalesHeader, SalesLine, 2);

        // [WHEN] Reservation.Get reads that entry number.
        Request.Add('entryNo', EntryNo);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Get", Request, Response);

        // [THEN] Both sides of the pair are answered.
        AssertStatus(Response, 'Success');
        Response.Get('entries', Token);
        Assert.AreEqual(2, Token.AsArray().Count(), 'Supply and demand side share the entry number.');

        // [WHEN] An entry number that does not exist is read.
        ReservationEntry.FindLast();
        Clear(Request);
        Clear(Response);
        Request.Add('entryNo', ReservationEntry."Entry No." + 1000);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Get", Request, Response);

        // [THEN] A coded RecordNotFound, not an exception.
        AssertStatus(Response, 'Error');
        Response.Get('code', Token);
        Assert.AreEqual('RecordNotFound', Token.AsValue().AsText(), 'Unknown entry.');
    end;

    [Test]
    procedure Scenario_Issue7_GetSourceTypeWithoutSourceNo_ReturnsMissingParameter()
    var
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // [GIVEN] The Reservations domain is on.
        DomainSetup.EnableReservations();
        // [WHEN] Reservation.Get names a source type without the document.
        Request.Add('sourceType', Database::"Sales Line");
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Get", Request, Response);
        // [THEN] MissingParameter: a source line needs sourceType and sourceNo together.
        AssertStatus(Response, 'Error');
        Response.Get('code', Token);
        Assert.AreEqual('MissingParameter', Token.AsValue().AsText(), 'sourceNo is required with sourceType.');
    end;

    [Test]
    procedure Scenario_Issue7_AC8_CancelBySourceLine_CancelsEveryPairOfTheLine()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        OtherLine: Record "Sales Line";
        ReservationEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        FirstEntryNo: Integer;
        SecondEntryNo: Integer;
        Expected: Integer;
    begin
        // [GIVEN] Two reservations on one sales line and one on another line.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 10, 3);
        AddSalesLine(SalesHeader, SalesLine, OtherLine, 2);
        FirstEntryNo := ReserveSalesLine(SalesHeader, SalesLine, 1);
        SecondEntryNo := ReserveSalesLine(SalesHeader, SalesLine, 1);
        ReserveSalesLine(SalesHeader, OtherLine, 1);
        Expected := 2;
        if FirstEntryNo = SecondEntryNo then
            Expected := 1;

        // [WHEN] Reservation.Cancel names the first source line.
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", Request, Response);

        // [THEN] Every pair of that line is cancelled, the other line keeps its reservation.
        AssertStatus(Response, 'Success');
        Response.Get('entriesCancelled', Token);
        Assert.AreEqual(Expected, Token.AsValue().AsInteger(), 'entriesCancelled counts the pairs of the line.');
        Response.Get('quantity', Token);
        Assert.AreEqual(2, Token.AsValue().AsDecimal(), 'Cancelled quantity of the line.');
        ReservationEntry.SetRange("Source Type", Database::"Sales Line");
        ReservationEntry.SetRange("Source ID", SalesHeader."No.");
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        ReservationEntry.SetRange("Source Ref. No.", SalesLine."Line No.");
        Assert.IsTrue(ReservationEntry.IsEmpty(), 'No reservation is left on the line.');
        ReservationEntry.SetRange("Source Ref. No.", OtherLine."Line No.");
        Assert.IsFalse(ReservationEntry.IsEmpty(), 'The other line is untouched.');
    end;

    [Test]
    procedure Scenario_Issue7_AC8_CancelBySourceLine_NoReservations_SucceedsWithZero()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // [GIVEN] An open sales line without reservations.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 10, 3);
        // [WHEN] Reservation.Cancel names the line.
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", Request, Response);
        // [THEN] Idempotent Success with entriesCancelled 0.
        AssertStatus(Response, 'Success');
        Response.Get('entriesCancelled', Token);
        Assert.AreEqual(0, Token.AsValue().AsInteger(), 'Nothing to cancel.');
    end;

    [Test]
    procedure Scenario_Issue7_AC8_CancelBySourceLine_MissingLineNo_ReturnsMissingParameter()
    var
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // [GIVEN] The Reservations domain is on.
        DomainSetup.EnableReservations();
        // [WHEN] Reservation.Cancel names a document without a line.
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', 'NOSUCHDOC');
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", Request, Response);
        // [THEN] MissingParameter for sourceLineNo.
        AssertStatus(Response, 'Error');
        Response.Get('code', Token);
        Assert.AreEqual('MissingParameter', Token.AsValue().AsText(), 'sourceLineNo is required.');
    end;

    [Test]
    procedure Scenario_Issue7_AC7_ClosedSalesLine_CreateAndCancelArePreconditionFailed()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ReservationEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // [GIVEN] A sales line whose outstanding quantity is 0.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 10, 3);
        SalesLine.Validate(Quantity, 0);
        SalesLine.Modify(true);
        Assert.AreEqual(0, SalesLine."Outstanding Quantity", 'Fixture: the line is closed.');

        // [WHEN] Reservation.Create is called for the closed line.
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Request.Add('quantity', 1);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);
        // [THEN] PreconditionFailed and nothing is written.
        AssertStatus(Response, 'Error');
        Response.Get('code', Token);
        Assert.AreEqual('PreconditionFailed', Token.AsValue().AsText(), 'Create refuses a closed line.');
        ReservationEntry.SetRange("Item No.", Item."No.");
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        Assert.IsTrue(ReservationEntry.IsEmpty(), 'No reservation was written.');

        // [WHEN] Reservation.Cancel names the closed line.
        Clear(Request);
        Clear(Response);
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", Request, Response);
        // [THEN] PreconditionFailed as well.
        AssertStatus(Response, 'Error');
        Response.Get('code', Token);
        Assert.AreEqual('PreconditionFailed', Token.AsValue().AsText(), 'Cancel refuses a closed line.');
    end;

    [Test]
    procedure Scenario_AC04_LotFilter_ReservesMatchingInventory()
    begin
        // Story #7, AC04/AC05 | Time: WorkDate for supply and demand | Risk: None
        VerifySupplySelection('lot');
    end;

    [Test]
    procedure Scenario_AC04_SerialFilter_ReservesMatchingInventory()
    begin
        // Story #7, AC04/AC05 | Time: WorkDate for supply and demand | Risk: None
        VerifySupplySelection('serial');
    end;

    [Test]
    procedure Scenario_AC04_PackageFilter_ReservesMatchingInventory()
    begin
        // Story #7, AC04/AC05 | Time: WorkDate for supply and demand | Risk: None
        VerifySupplySelection('package');
    end;

    [Test]
    procedure Scenario_AC05_SelectedEntry_ReservesOnlyNamedSupply()
    begin
        // Story #7, AC04/AC05 | Time: WorkDate for supply and demand | Risk: None
        VerifySupplySelection('selected');
    end;

    [Test]
    procedure Scenario_AC05_TrackedSelectedSupply_CancelThenRecreateSucceeds()
    begin
        // Story #7: native cancellation retains tracking; recreating must return the new reservation pair.
        VerifySupplySelection('trackedRepeat');
    end;

    [Test]
    procedure Scenario_AC05_InsufficientSelectedSupply_LeavesNoReservation()
    begin
        // Story #7, AC04/AC05 | Time: WorkDate for supply and demand | Risk: None
        VerifySupplySelection('insufficient');
    end;

    [Test]
    procedure Scenario_AC05_ConflictingTracking_LeavesNoReservation()
    begin
        // Story #7, AC04/AC05 | Time: WorkDate for supply and demand | Risk: None
        VerifySupplySelection('conflict');
    end;

    [Test]
    procedure Scenario_AC04_InvalidTrackingValue_RefusesBeforeWrites()
    var
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // Story #7, AC04 | Time: None | Risk: None
        DomainSetup.EnableReservations();
        // [GIVEN] A lot number sent as a JSON number instead of a string.
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', 'NO-SUCH-LINE');
        Request.Add('sourceLineNo', 10000);
        Request.Add('quantity', 1);
        Request.Add('lotNo', 123);
        // [WHEN] Create validates the request before source resolution.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);
        // [THEN] InvalidParameterFormat identifies the malformed tracking key.
        AssertStatus(Response, 'Error');
        Response.Get('parameter', Token);
        Assert.AreEqual('lotNo', Token.AsValue().AsText(), 'Invalid tracking parameter.');
    end;

    [Test]
    procedure Scenario_AC04_ServiceLine_ReservesAndCancels()
    begin
        // Story #7, Oct06 source scope | Time: WorkDate for availability | Risk: None
        VerifyAdditionalSource('service');
    end;

    [Test]
    procedure Scenario_AC04_ProductionLine_ReservesAndCancels()
    begin
        // Story #7, Oct06 source scope | Time: WorkDate for availability | Risk: None
        VerifyAdditionalSource('production');
    end;

    [Test]
    procedure Scenario_AC04_ProductionComponent_ReservesAndCancels()
    begin
        // Story #7, Oct06 source scope | Time: WorkDate for availability | Risk: None
        VerifyAdditionalSource('component');
    end;

    [Test]
    procedure Scenario_AC08_ProductionStatus_CancelPreservesOtherStatus()
    begin
        // Story #7: equal production pointers in different statuses must not share cancellation.
        VerifyAdditionalSource('productionStatus');
    end;

    [Test]
    procedure Scenario_AC08_ComponentStatus_CancelPreservesOtherStatus()
    begin
        // Story #7: component cancellation also requires the complete production status key.
        VerifyAdditionalSource('componentStatus');
    end;

    [Test]
    procedure Scenario_AC04_ItemJournalLine_ReservesAndCancels()
    begin
        // Story #7, Oct06 source scope | Time: WorkDate for availability | Risk: None
        VerifyAdditionalSource('journal');
    end;

    [Test]
    procedure Scenario_AC04_AssemblyHeader_ReservesAndCancels()
    begin
        // Story #7, Oct06 source scope | Time: WorkDate for availability | Risk: None
        VerifyAdditionalSource('assemblyHeader');
    end;

    [Test]
    procedure Scenario_AC04_SerialMultipleUnits_RefusesWithoutWrites()
    begin
        // Story #7, AC04 | Time: WorkDate for supply | Risk: None
        VerifySupplySelection('serialOver');
    end;

    [Test]
    procedure Scenario_AC04_NonReservableJournal_RefusesWithoutWrites()
    begin
        // Story #7, AC04 | Time: WorkDate for supply | Risk: only Transfer journal lines can be reserved (#393)
        VerifyAdditionalSource('journalInvalid');
    end;

    [Test]
    procedure Issue393_NonTransferJournalLine_RefusedInBothLanguages()
    var
        Item: Record Item;
        JournalLine: Record "Item Journal Line";
        EntryType: Integer;
        Refused: Integer;
    begin
        // Issue #393 AC1 | Time: WorkDate | Risk: a line that can never be reserved gets a next step that cannot work
        DomainSetup.EnableReservations();
        // [GIVEN] An item in stock and one item journal line for it.
        CreateJournalLineWithStock(Item, JournalLine);
        foreach EntryType in Enum::"Item Ledger Entry Type".Ordinals() do
            if EntryType <> JournalLine."Entry Type"::Transfer.AsInteger() then begin
                // [GIVEN] The line has an entry type other than Transfer. Set directly: not every type can be typed in this template.
                JournalLine."Entry Type" := Enum::"Item Ledger Entry Type".FromInteger(EntryType);
                JournalLine.Modify(false);
                // [WHEN] [THEN] Create names the line with its own entry type and is refused in both languages.
                VerifyJournalRefusal(JournalLine, JournalRequest(JournalLine, EntryType), EntryType);
                Refused += 1;
            end;
        Assert.IsTrue(Refused >= 4, 'Purchase, Sale, Positive Adjmt. and Negative Adjmt. are covered.');
    end;

    [Test]
    procedure Issue393_NonTransferJournalLine_SentAsTransfer_SameRefusal()
    var
        Item: Record Item;
        JournalLine: Record "Item Journal Line";
        Request: JsonObject;
    begin
        // Issue #393 AC1, clarification 2 | Time: WorkDate | Risk: "sourceSubtype 4 is not valid" contradicts the help
        DomainSetup.EnableReservations();
        // [GIVEN] A Negative Adjmt. line for an item in stock.
        CreateJournalLineWithStock(Item, JournalLine);
        SetNegativeAdjustment(JournalLine);
        // [WHEN] [THEN] sourceSubtype 4 is sent: the entry type of the line decides.
        Request := JournalRequest(JournalLine, 4);
        VerifyJournalRefusal(JournalLine, Request, 4);
        // [WHEN] [THEN] itemNo and locationCode do not match either: the entry type is answered first.
        Request.Add('itemNo', 'W393-OTHER');
        Request.Add('locationCode', 'W393-LOC');
        VerifyJournalRefusal(JournalLine, Request, 4);
    end;

    [Test]
    procedure Issue393_TransferJournalLine_OtherSubtype_KeepsSubtypeRefusal()
    var
        Item: Record Item;
        JournalLine: Record "Item Journal Line";
        Response: JsonObject;
    begin
        // Issue #393 AC3 | Time: WorkDate | Risk: a correct line is reported as one that cannot be reserved
        DomainSetup.EnableReservations();
        // [GIVEN] A Transfer line for an item in stock.
        CreateJournalLineWithStock(Item, JournalLine);
        // [WHEN] Create names it with the ordinal of another entry type.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", JournalRequest(JournalLine, 3), 1033, Response);
        // [THEN] The answer is the subtype refusal from before, and nothing is reserved.
        AssertStatus(Response, 'Error');
        AssertText(Response, 'code', 'InvalidParameter');
        AssertText(Response, 'parameter', 'sourceSubtype');
        AssertText(Response, 'received', '3');
        AssertText(Response, 'error', 'sourceSubtype 3 is not valid for sourceType 83.');
        AssertText(Response, 'nextStep', 'Correct the source identifiers and quantity; read the source line before retrying.');
        AssertNoJournalReservation(JournalLine);
    end;

    [Test]
    procedure Issue393_UnknownJournalLine_KeepsRecordNotFound()
    var
        Item: Record Item;
        JournalLine: Record "Item Journal Line";
        Request: JsonObject;
        Response: JsonObject;
    begin
        // Issue #393 AC3 | Time: WorkDate | Risk: an unknown line is reported as one with a wrong entry type
        DomainSetup.EnableReservations();
        // [GIVEN] A Negative Adjmt. line, and a request for the line number after it.
        CreateJournalLineWithStock(Item, JournalLine);
        SetNegativeAdjustment(JournalLine);
        Request := JournalRequest(JournalLine, 3);
        Request.Replace('sourceLineNo', JournalLine."Line No." + 1);
        // [WHEN] Create runs.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, 1033, Response);
        // [THEN] The line is not found.
        AssertStatus(Response, 'Error');
        AssertText(Response, 'code', 'RecordNotFound');
        AssertText(Response, 'parameter', 'sourceLineNo');
    end;

    [Test]
    procedure Issue393_RestrictedCaller_GetsTheSameRefusal()
    var
        Item: Record Item;
        JournalLine: Record "Item Journal Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
    begin
        // Issue #393 AC1 | Time: WorkDate | Risk: the refusal works for SUPER only
        DomainSetup.EnableReservations();
        // [GIVEN] A Negative Adjmt. line for an item in stock.
        CreateJournalLineWithStock(Item, JournalLine);
        SetNegativeAdjustment(JournalLine);
        // [WHEN] A caller with the Bifrost write set and a Business Central user set runs Create.
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", JournalRequest(JournalLine, 3), 1033, Response);
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.StopLoggingNAVPermissions();
        // [THEN] The refusal names the entry type, not a missing permission.
        AssertStatus(Response, 'Error');
        AssertText(Response, 'code', 'InvalidParameter');
        AssertText(Response, 'parameter', 'sourceSubtype');
        AssertNoJournalReservation(JournalLine);
    end;

    [Test]
    procedure Issue393_Help_SaysOnlyTransferJournalLines()
    var
        Contract: Interface "Msg Contract ori";
        Parameters: JsonArray;
        Errors: JsonArray;
        SavedLanguage: Integer;
        LanguageId: Integer;
        Languages: List of [Integer];
        HelpText: Text;
    begin
        // Issue #393 AC4 | Time: None | Risk: the caller does not learn from the help that other entry types cannot be reserved
        SavedLanguage := GlobalLanguage();
        Languages.Add(1033);
        Languages.Add(1039);
        Contract := "Message Type ori"::"Inventory.Reservation.Create";
        foreach LanguageId in Languages do begin
            Clear(Parameters);
            Clear(Errors);
            GlobalLanguage(LanguageId);
            Contract.GetParameters(Parameters);
            Contract.GetErrors(Errors);
            GlobalLanguage(SavedLanguage);
            Parameters.WriteTo(HelpText);
            Assert.IsTrue(HelpText.Contains('For an item journal line (sourceType 83) only 4 (Transfer) can be reserved.'), 'sourceSubtype help in language ' + Format(LanguageId));
            Errors.WriteTo(HelpText);
            Assert.IsTrue(HelpText.Contains('Only 4 (Transfer) can be reserved, whatever sourceSubtype is sent.'), 'errors chapter in language ' + Format(LanguageId));
        end;
    end;

    [Test]
    procedure Scenario_AC04_JournalWithoutBatch_ReturnsMissingParameter()
    var
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // Story #7, AC04 | Time: None | Risk: None
        DomainSetup.EnableReservations();
        // [GIVEN] An incomplete journal source pointer.
        Request.Add('sourceType', Database::"Item Journal Line");
        Request.Add('sourceSubtype', 3);
        Request.Add('sourceNo', 'MISSING');
        Request.Add('sourceLineNo', 10000);
        Request.Add('quantity', 1);
        // [WHEN] Create validates the native journal key.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);
        // [THEN] The batch is mandatory before any source is read or reserved.
        AssertStatus(Response, 'Error');
        Response.Get('parameter', Token);
        Assert.AreEqual('sourceBatchName', Token.AsValue().AsText(), 'Batch part of the source key.');
    end;

    [Test]
    procedure Scenario_AC04_ComponentWithoutParentLine_ReturnsMissingParameter()
    var
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // Story #7, AC04 | Time: None | Risk: None
        DomainSetup.EnableReservations();
        // [GIVEN] A component pointer without its parent production line.
        Request.Add('sourceType', Database::"Prod. Order Component");
        Request.Add('sourceSubtype', 3);
        Request.Add('sourceNo', 'MISSING');
        Request.Add('sourceLineNo', 10000);
        Request.Add('quantity', 1);
        // [WHEN] Create validates the native production key.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);
        // [THEN] The parent line is mandatory before any source is read or reserved.
        AssertStatus(Response, 'Error');
        Response.Get('parameter', Token);
        Assert.AreEqual('sourceProdOrderLine', Token.AsValue().AsText(), 'Parent part of the source key.');
    end;

    [Test]
    procedure Scenario_AC08_GenericWrite_NamesDedicatedTypesInBothLanguages()
    var
        Request: JsonObject;
        Response: JsonObject;
        Row: JsonObject;
        Keys: JsonObject;
        Fields: JsonObject;
        Rows: JsonArray;
        ResponseText: Text;
        LanguageId: Integer;
        Languages: List of [Integer];
    begin
        // Story #7, write guard DoD | Time: None | Risk: None
        DomainSetup.EnableReservations();
        // [GIVEN] A valid generic write envelope targeting the guarded reservation table.
        Keys.Add('EntryNo_', 2147483000);
        Keys.Add('Positive', false);
        Fields.Add('Quantity', 1);
        Row.Add('primaryKey', Keys);
        Row.Add('fields', Fields);
        Rows.Add(Row);
        Request.Add('data', Rows);
        Languages.Add(1033);
        Languages.Add(1039);
        foreach LanguageId in Languages do begin
            // [WHEN] The request reaches Foundation's normal table write restriction.
            Clear(Response);
            Helper.ProcessMessage("Message Type ori"::"Data.Records.Set", 'Reservation Entry', Request, LanguageId, Response);
            // [THEN] Both dedicated native write types are named in the refusal in either language.
            AssertStatus(Response, 'Error');
            Response.WriteTo(ResponseText);
            Assert.IsTrue(ResponseText.Contains('Inventory.Reservation.Create'), 'Create is named in the restriction hint.');
            Assert.IsTrue(ResponseText.Contains('Inventory.Reservation.Cancel'), 'Cancel is named in the restriction hint.');
        end;
    end;

    [Test]
    procedure Create_AboveOpenQuantity_IsNotFull()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        // [GIVEN] A sales line of 5 with 3.5 already reserved and ample supply.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 100, 5);
        ReserveSalesLine(SalesHeader, SalesLine, 3.5);

        // [WHEN] 50 are requested.
        // [THEN] The open 1.5 are reserved and the answer says the request was not filled.
        VerifyFullFlag(SalesHeader, SalesLine, 50, 1.5, 1.5, false);
    end;

    [Test]
    procedure Create_ExactlyOpenQuantity_IsFull()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        // [GIVEN] A sales line of 5 with 3.5 already reserved and ample supply.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 100, 5);
        ReserveSalesLine(SalesHeader, SalesLine, 3.5);

        // [WHEN] Exactly the open 1.5 are requested. [THEN] The answer is full.
        VerifyFullFlag(SalesHeader, SalesLine, 1.5, 1.5, 1.5, true);
    end;

    [Test]
    procedure Create_SupplyForPartOnly_IsNotFull()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        // [GIVEN] A sales line of 5 and supply for only 3.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 3, 5);

        // [WHEN] The whole open quantity is requested. [THEN] Only 3 are reserved and the answer is not full.
        VerifyFullFlag(SalesHeader, SalesLine, 5, 3, 3, false);
    end;

    [Test]
    procedure Create_LargerUnitOfMeasure_FullRequestIsFull()
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        // [GIVEN] A sales line of 2 units of 12 base units each, with ample supply.
        CreateLargerUnitLine(SalesHeader, SalesLine, 100);

        // [WHEN] Both units are requested. [THEN] 24 base units are reserved and the answer is full.
        VerifyFullFlag(SalesHeader, SalesLine, 2, 2, 24, true);
    end;

    [Test]
    procedure Create_LargerUnitOfMeasure_AboveOpenQuantityIsNotFull()
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        // [GIVEN] A sales line of 2 units of 12 base units each, with ample supply.
        CreateLargerUnitLine(SalesHeader, SalesLine, 100);

        // [WHEN] 5 units are requested. [THEN] The open 2 are reserved and the answer is not full.
        VerifyFullFlag(SalesHeader, SalesLine, 5, 2, 24, false);
    end;

    [Test]
    procedure Create_LargerUnitOfMeasure_SupplyForPartIsNotFull()
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        // [GIVEN] A sales line of 2 units of 12 base units each, with supply for 18 base units.
        CreateLargerUnitLine(SalesHeader, SalesLine, 18);

        // [WHEN] Both units are requested. [THEN] 1.5 units are reserved and the answer is not full.
        VerifyFullFlag(SalesHeader, SalesLine, 2, 1.5, 18, false);
    end;

    [Test]
    procedure Create_SelectedEntry_FullRequestIsFull()
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // [GIVEN] A sales line of 5 and one inventory entry that covers it.
        CreateSelectedEntryRequest(SalesHeader, SalesLine, Request, 5);

        // [WHEN] The whole line is reserved from that entry.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);

        // [THEN] The answer is full.
        AssertStatus(Response, 'Success');
        Response.Get('fullAutoReservation', Token);
        Assert.IsTrue(Token.AsValue().AsBoolean(), 'The selected entry covers the request.');
    end;

    [Test]
    procedure Create_SelectedEntry_AboveOpenQuantityIsRefused()
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ReservationEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] A sales line of 5 and one inventory entry with more than that.
        CreateSelectedEntryRequest(SalesHeader, SalesLine, Request, 6);

        // [WHEN] More than the open quantity is requested from that entry.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);

        // [THEN] The request is refused and nothing is reserved.
        AssertStatus(Response, 'Error');
        ReservationEntry.SetRange("Source Type", Database::"Sales Line");
        ReservationEntry.SetRange("Source ID", SalesHeader."No.");
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        Assert.IsTrue(ReservationEntry.IsEmpty(), 'Refused request writes no reservation.');
    end;

    local procedure CreateLargerUnitLine(var SalesHeader: Record "Sales Header"; var SalesLine: Record "Sales Line"; OnHand: Decimal)
    var
        Item: Record Item;
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        LibraryInventory: Codeunit "Library - Inventory";
    begin
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, OnHand, 1);
        LibraryInventory.CreateItemUnitOfMeasureCode(ItemUnitOfMeasure, Item."No.", 12);
        SalesLine.Validate("Unit of Measure Code", ItemUnitOfMeasure.Code);
        SalesLine.Validate(Quantity, 2);
        SalesLine.Modify(true);
    end;

    local procedure CreateSelectedEntryRequest(var SalesHeader: Record "Sales Header"; var SalesLine: Record "Sales Line"; var Request: JsonObject; Quantity: Decimal)
    var
        Item: Record Item;
        LedgerEntry: Record "Item Ledger Entry";
    begin
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 10, 5);
        LedgerEntry.SetRange("Item No.", Item."No.");
        LedgerEntry.SetRange("Location Code", SalesLine."Location Code");
        LedgerEntry.FindLast();
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Request.Add('quantity', Quantity);
        Request.Add('itemLedgerEntryNo', LedgerEntry."Entry No.");
    end;

    local procedure VerifyFullFlag(SalesHeader: Record "Sales Header"; SalesLine: Record "Sales Line"; RequestedQuantity: Decimal; ExpectedQuantity: Decimal; ExpectedBase: Decimal; ExpectedFull: Boolean)
    var
        ReservationEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        EntryNos: JsonToken;
        EntryNo: JsonToken;
        Token: JsonToken;
        ReservedBase: Decimal;
    begin
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Request.Add('quantity', RequestedQuantity);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);

        AssertStatus(Response, 'Success');
        Response.Get('quantity', Token);
        Assert.AreEqual(ExpectedQuantity, Token.AsValue().AsDecimal(), 'quantity');
        Response.Get('requestedQuantity', Token);
        Assert.AreEqual(RequestedQuantity, Token.AsValue().AsDecimal(), 'requestedQuantity');
        Response.Get('fullAutoReservation', Token);
        Assert.AreEqual(ExpectedFull, Token.AsValue().AsBoolean(), 'fullAutoReservation');
        Response.Get('entryNos', EntryNos);
        foreach EntryNo in EntryNos.AsArray() do begin
            ReservationEntry.Get(EntryNo.AsValue().AsInteger(), false);
            ReservedBase -= ReservationEntry."Quantity (Base)";
        end;
        Assert.AreEqual(ExpectedBase, ReservedBase, 'Base quantity held by the new reservation entries');
    end;

    local procedure VerifyAdditionalSource(CaseName: Text)
    var
        Item: Record Item;
        ParentItem: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        AssemblyHeader: Record "Assembly Header";
        ServiceHeader: Record "Service Header";
        ServiceLine: Record "Service Line";
        ProductionOrder: Record "Production Order";
        ProdOrderLine: Record "Prod. Order Line";
        Component: Record "Prod. Order Component";
        JournalLine: Record "Item Journal Line";
        OtherBatch: Record "Item Journal Batch";
        OtherJournal: Record "Item Journal Line";
        OtherProdLine: Record "Prod. Order Line";
        OtherProductionOrder: Record "Production Order";
        OtherComponent: Record "Prod. Order Component";
        Entry: Record "Reservation Entry";
        LibraryAssembly: Codeunit "Library - Assembly";
        LibraryService: Codeunit "Library - Service";
        LibraryManufacturing: Codeunit "Library - Manufacturing";
        LibraryInventory: Codeunit "Library - Inventory";
        Request: JsonObject;
        Response: JsonObject;
        CancelRequest: JsonObject;
        IncompleteRequest: JsonObject;
        OtherRequest: JsonObject;
        ReadResponse: JsonObject;
        Token: JsonToken;
        SourceType: Integer;
        SourceSubtype: Integer;
        SourceLineNo: Integer;
        ParentLineNo: Integer;
        SourceNo: Code[20];
        BatchName: Code[10];
        DifferentStatus: Boolean;
    begin
        DifferentStatus := CaseName in ['productionStatus', 'componentStatus'];
        if CaseName = 'productionStatus' then
            CaseName := 'production';
        if CaseName = 'componentStatus' then
            CaseName := 'component';
        // [GIVEN] Real stock and native source records, independently seeded by the test.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 10, 5);
        case CaseName of
            'assemblyHeader':
                begin
                    LibraryAssembly.CreateAssemblyHeader(AssemblyHeader, WorkDate(), Item."No.", SalesLine."Location Code", 3, '');
                    SourceType := Database::"Assembly Header";
                    SourceSubtype := AssemblyHeader."Document Type".AsInteger();
                    SourceNo := AssemblyHeader."No.";
                end;
            'service':
                begin
                    LibraryService.CreateServiceHeader(ServiceHeader, ServiceHeader."Document Type"::Order, '');
                    LibraryService.CreateServiceLine(ServiceLine, ServiceHeader, ServiceLine.Type::Item, Item."No.");
                    ServiceLine.Validate("Location Code", SalesLine."Location Code");
                    ServiceLine.Validate(Quantity, 3);
                    ServiceLine.Validate("Needed by Date", WorkDate());
                    ServiceLine.Modify(true);
                    SourceType := Database::"Service Line";
                    SourceSubtype := ServiceLine."Document Type".AsInteger();
                    SourceNo := ServiceLine."Document No.";
                    SourceLineNo := ServiceLine."Line No.";
                end;
            'production', 'component':
                begin
                    if CaseName = 'component' then
                        LibraryInventory.CreateItem(ParentItem)
                    else
                        ParentItem := Item;
                    LibraryManufacturing.CreateProductionOrder(ProductionOrder, ProductionOrder.Status::Released,
                        ProductionOrder."Source Type"::Item, ParentItem."No.", 3);
                    LibraryManufacturing.CreateProdOrderLine(ProdOrderLine, ProductionOrder.Status, ProductionOrder."No.",
                        ParentItem."No.", '', SalesLine."Location Code", 3);
                    ProdOrderLine.Validate("Due Date", WorkDate());
                    ProdOrderLine.Modify(true);
                    SourceSubtype := ProdOrderLine.Status.AsInteger();
                    SourceNo := ProductionOrder."No.";
                    ParentLineNo := ProdOrderLine."Line No.";
                    if CaseName = 'production' then
                        SourceType := Database::"Prod. Order Line"
                    else begin
                        Component.Init();
                        Component.Status := ProductionOrder.Status;
                        Component."Prod. Order No." := ProductionOrder."No.";
                        Component."Prod. Order Line No." := ParentLineNo;
                        Component."Line No." := 10000;
                        Component.Insert(true);
                        Component.Validate("Item No.", Item."No.");
                        Component.Validate("Location Code", SalesLine."Location Code");
                        Component.Validate("Quantity per", 1);
                        Component.Validate("Expected Quantity", 3);
                        Component.Validate("Due Date", WorkDate());
                        Component.Modify(true);
                        SourceType := Database::"Prod. Order Component";
                        SourceLineNo := Component."Line No.";
                    end;
                end;
            'journal', 'journalInvalid':
                begin
                    LibraryInventory.CreateItemJnlLine(JournalLine, JournalLine."Entry Type"::Transfer, WorkDate(),
                        Item."No.", 3, SalesLine."Location Code");
                    if CaseName = 'journalInvalid' then begin
                        JournalLine.Validate("Entry Type", JournalLine."Entry Type"::"Negative Adjmt.");
                        JournalLine.Modify(true);
                    end;
                    SourceType := Database::"Item Journal Line";
                    SourceSubtype := JournalLine."Entry Type".AsInteger();
                    SourceNo := JournalLine."Journal Template Name";
                    BatchName := JournalLine."Journal Batch Name";
                    SourceLineNo := JournalLine."Line No.";
                end;
        end;
        Request.Add('sourceType', SourceType);
        Request.Add('sourceSubtype', SourceSubtype);
        Request.Add('sourceNo', SourceNo);
        Request.Add('sourceLineNo', SourceLineNo);
        if BatchName <> '' then
            Request.Add('sourceBatchName', BatchName);
        if ParentLineNo <> 0 then
            Request.Add('sourceProdOrderLine', ParentLineNo);
        CancelRequest := Request.Clone().AsObject();
        Request.Add('quantity', 2);

        // [WHEN] Create reserves through the native source-specific reservation subscriber.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);

        // [THEN] A journal line that is not a Transfer is refused; valid sources have an actual reservation pair.
        if CaseName = 'journalInvalid' then begin
            AssertStatus(Response, 'Error');
            Response.Get('code', Token);
            Assert.AreEqual('InvalidParameter', Token.AsValue().AsText(), 'The app refuses the journal line before Business Central does.');
            Response.Get('parameter', Token);
            Assert.AreEqual('sourceSubtype', Token.AsValue().AsText(), 'The entry type is the part that cannot be reserved.');
            Entry.SetRange("Source Type", SourceType);
            Entry.SetRange("Source ID", SourceNo);
            Entry.SetRange("Source Batch Name", BatchName);
            Assert.IsTrue(Entry.IsEmpty(), 'A refused journal line leaves no reservation entry.');
            exit;
        end;
        AssertStatus(Response, 'Success');
        Response.Get('quantity', Token);
        Assert.AreEqual(2, Token.AsValue().AsDecimal(), 'Reserved for the native source.');
        // [GIVEN] A second native source with the same template/order and line number but a different batch/parent.
        if CaseName in ['journal', 'production', 'component'] then begin
            OtherRequest := CancelRequest.Clone().AsObject();
            if CaseName = 'journal' then begin
                LibraryInventory.CreateItemJournalBatch(OtherBatch, JournalLine."Journal Template Name");
                LibraryInventory.CreateItemJournalLine(OtherJournal, JournalLine."Journal Template Name", OtherBatch.Name,
                    JournalLine."Entry Type", Item."No.", 3);
                if OtherJournal."Line No." <> SourceLineNo then
                    OtherJournal.Rename(OtherJournal."Journal Template Name", OtherJournal."Journal Batch Name", SourceLineNo);
                OtherJournal.Validate("Location Code", JournalLine."Location Code");
                OtherJournal.Modify(true);
                OtherRequest.Replace('sourceBatchName', OtherBatch.Name);
                OtherRequest.Replace('sourceLineNo', OtherJournal."Line No.");
                Assert.AreEqual(SourceLineNo, OtherJournal."Line No.", 'Equal line numbers exercise batch isolation.');
            end else begin
                OtherProductionOrder := ProductionOrder;
                if DifferentStatus then begin
                    OtherProductionOrder.Status := OtherProductionOrder.Status::"Firm Planned";
                    OtherProductionOrder.Insert(true);
                end;
                LibraryManufacturing.CreateProdOrderLine(OtherProdLine, OtherProductionOrder.Status, OtherProductionOrder."No.",
                    ParentItem."No.", '', SalesLine."Location Code", 3);
                OtherProdLine.Validate("Due Date", WorkDate());
                OtherProdLine.Modify(true);
                if DifferentStatus then
                    Assert.AreEqual(ParentLineNo, OtherProdLine."Line No.", 'Equal line numbers exercise status isolation.');
                if CaseName = 'component' then begin
                    OtherComponent := Component;
                    OtherComponent.Status := OtherProductionOrder.Status;
                    OtherComponent."Prod. Order Line No." := OtherProdLine."Line No.";
                    OtherComponent.Insert(true);
                end;
                OtherRequest.Replace('sourceSubtype', OtherProductionOrder.Status.AsInteger());
                OtherRequest.Replace('sourceProdOrderLine', OtherProdLine."Line No.");
            end;
            OtherRequest.Add('quantity', 1);
            Clear(ReadResponse);
            Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", OtherRequest, ReadResponse);
            AssertStatus(ReadResponse, 'Success');
            OtherRequest.Remove('quantity');
        end;
        // [WHEN] Get uses the complete source pointer.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Get", CancelRequest, ReadResponse);
        AssertStatus(ReadResponse, 'Success');
        ReadResponse.Get('entries', Token);
        Assert.AreEqual(1, Token.AsArray().Count(), 'Get selects only the requested batch or production parent.');
        Entry.SetRange("Source Type", SourceType);
        Entry.SetRange("Source Subtype", SourceSubtype);
        Entry.SetRange("Source ID", SourceNo);
        Entry.SetRange("Source Ref. No.", SourceLineNo);
        Entry.SetRange("Source Prod. Order Line", ParentLineNo);
        Entry.SetRange("Source Batch Name", BatchName);
        Entry.SetRange("Reservation Status", Entry."Reservation Status"::Reservation);
        Assert.IsFalse(Entry.IsEmpty(), 'A native source reservation exists.');
        if CaseName in ['production', 'component'] then begin
            // [WHEN] A destructive call omits a production key part.
            IncompleteRequest := CancelRequest.Clone().AsObject();
            IncompleteRequest.Remove('sourceProdOrderLine');
            Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", IncompleteRequest, Response);
            AssertStatus(Response, 'Error');
            Response.Get('code', Token);
            Assert.AreEqual('MissingParameter', Token.AsValue().AsText(), 'A production parent key is mandatory.');
            Response.Get('parameter', Token);
            Assert.AreEqual('sourceProdOrderLine', Token.AsValue().AsText(), 'Missing production parent is identified.');
            Assert.AreEqual(1, Entry.Count(), 'Missing parent leaves the requested reservation intact.');
            IncompleteRequest := CancelRequest.Clone().AsObject();
            IncompleteRequest.Remove('sourceSubtype');
            Clear(Response);
            Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", IncompleteRequest, Response);
            AssertStatus(Response, 'Error');
            Response.Get('code', Token);
            Assert.AreEqual('MissingParameter', Token.AsValue().AsText(), 'A production status is mandatory.');
            Response.Get('parameter', Token);
            Assert.AreEqual('sourceSubtype', Token.AsValue().AsText(), 'Missing production status is identified.');
            Assert.AreEqual(1, Entry.Count(), 'Missing status leaves the requested reservation intact.');
        end;
        Clear(Response);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", CancelRequest, Response);
        AssertStatus(Response, 'Success');
        Assert.IsTrue(Entry.IsEmpty(), 'Cancel is scoped to this exact native source pointer.');
        if OtherRequest.Contains('sourceType') then begin
            Clear(ReadResponse);
            Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Get", OtherRequest, ReadResponse);
            AssertStatus(ReadResponse, 'Success');
            ReadResponse.Get('entries', Token);
            Assert.AreEqual(1, Token.AsArray().Count(), 'The other batch or parent keeps its reservation.');
            Clear(ReadResponse);
            Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", OtherRequest, ReadResponse);
            AssertStatus(ReadResponse, 'Success');
        end;
    end;

    local procedure VerifySupplySelection(CaseName: Text)
    var
        Item: Record Item;
        ItemTrackingCode: Record "Item Tracking Code";
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        LedgerEntry: Record "Item Ledger Entry";
        Entry: Record "Reservation Entry";
        LibraryInventory: Codeunit "Library - Inventory";
        Request: JsonObject;
        Response: JsonObject;
        CancelRequest: JsonObject;
        Token: JsonToken;
        LotNo: Code[50];
        SerialNo: Code[50];
        PackageNo: Code[50];
        SupplyEntryNo: Integer;
        RequestedQuantity: Decimal;
    begin
        // [GIVEN] Independently posted stock, including an earlier nonmatching supply entry.
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 0, 5);
        RequestedQuantity := 2;
        LibraryInventory.CreateItemTrackingCode(ItemTrackingCode);
        case CaseName of
            'trackedRepeat':
                begin
                    ItemTrackingCode."Lot Specific Tracking" := true;
                    ItemTrackingCode."SN Specific Tracking" := true;
                    ItemTrackingCode."Package Specific Tracking" := true;
                    LotNo := 'CHOSEN-LOT';
                    SerialNo := 'CHOSEN-SERIAL';
                    PackageNo := 'CHOSEN-PACKAGE';
                    RequestedQuantity := 1;
                end;
            'lot', 'conflict':
                begin
                    ItemTrackingCode."Lot Specific Tracking" := true;
                    LotNo := 'CHOSEN-LOT';
                end;
            'serial', 'serialOver':
                begin
                    ItemTrackingCode."SN Specific Tracking" := true;
                    SerialNo := 'CHOSEN-SERIAL';
                    RequestedQuantity := 1;
                end;
            'package':
                begin
                    ItemTrackingCode."Package Specific Tracking" := true;
                    PackageNo := 'CHOSEN-PACKAGE';
                end;
        end;
        ItemTrackingCode.Modify(true);
        Item.Validate("Item Tracking Code", ItemTrackingCode.Code);
        Item.Modify(true);
        if CaseName = 'trackedRepeat' then
            PostTrackedSupply(Item, SalesLine."Location Code", 'OTHER-LOT', 'OTHER-SERIAL', 'OTHER-PACKAGE', 1)
        else
            if CaseName in ['lot', 'conflict'] then
                PostTrackedSupply(Item, SalesLine."Location Code", 'OTHER-LOT', '', '', 3)
            else
                if CaseName in ['serial', 'serialOver'] then
                    PostTrackedSupply(Item, SalesLine."Location Code", '', 'OTHER-SERIAL', '', 1)
                else
                    if CaseName = 'package' then
                        PostTrackedSupply(Item, SalesLine."Location Code", '', '', 'OTHER-PACKAGE', 3)
                    else
                        PostTrackedSupply(Item, SalesLine."Location Code", '', '', '', 3);
        PostTrackedSupply(Item, SalesLine."Location Code", LotNo, SerialNo, PackageNo, RequestedQuantity);
        LedgerEntry.SetRange("Item No.", Item."No.");
        LedgerEntry.FindLast();
        SupplyEntryNo := LedgerEntry."Entry No.";
        if CaseName in ['insufficient', 'serialOver'] then
            RequestedQuantity += 1;
        if CaseName = 'conflict' then
            LotNo := 'OTHER-LOT';
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Request.Add('quantity', RequestedQuantity);
        if LotNo <> '' then
            Request.Add('lotNo', LotNo);
        if SerialNo <> '' then
            Request.Add('serialNo', SerialNo);
        if PackageNo <> '' then
            Request.Add('packageNo', PackageNo);
        if CaseName in ['selected', 'insufficient', 'conflict', 'trackedRepeat'] then
            Request.Add('itemLedgerEntryNo', SupplyEntryNo);

        // [WHEN] Create selects the tracking dimensions or the explicitly named supply entry.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);

        // [THEN] A refusal leaves no reservation, or both native sides name exactly the requested supply.
        Entry.SetRange("Source Type", Database::"Sales Line");
        Entry.SetRange("Source ID", SalesHeader."No.");
        Entry.SetRange("Reservation Status", Entry."Reservation Status"::Reservation);
        if CaseName in ['insufficient', 'conflict', 'serialOver'] then begin
            AssertStatus(Response, 'Error');
            Assert.IsTrue(Entry.IsEmpty(), 'Refused supply selection is atomic.');
            LedgerEntry.Get(SupplyEntryNo);
            LedgerEntry.CalcFields("Reserved Quantity");
            Assert.AreEqual(0, LedgerEntry."Reserved Quantity", 'Supply remains unreserved.');
            exit;
        end;
        AssertStatus(Response, 'Success');
        Response.Get('quantity', Token);
        Assert.AreEqual(RequestedQuantity, Token.AsValue().AsDecimal(), 'Requested quantity reserved.');
        Entry.FindFirst();
        Assert.AreEqual(LotNo, Entry."Lot No.", 'Demand lot.');
        Assert.AreEqual(SerialNo, Entry."Serial No.", 'Demand serial.');
        Assert.AreEqual(PackageNo, Entry."Package No.", 'Demand package.');
        Entry.Get(Entry."Entry No.", true);
        Assert.AreEqual(Database::"Item Ledger Entry", Entry."Source Type", 'Inventory supply.');
        Assert.AreEqual(SupplyEntryNo, Entry."Source Ref. No.", 'Only the chosen supply entry.');
        if CaseName = 'trackedRepeat' then begin
            // [WHEN] The selected tracked reservation is cancelled and recreated on the same native source.
            CancelRequest.Add('entryNo', Entry."Entry No.");
            Clear(Response);
            Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", CancelRequest, Response);
            AssertStatus(Response, 'Success');
            Clear(Response);
            Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);
            // [THEN] Native conversion of retained tracking returns Success, not a stale partial-record JIT error.
            AssertStatus(Response, 'Success');
            Response.Get('quantity', Token);
            Assert.AreEqual(1, Token.AsValue().AsDecimal(), 'One tracked unit is reserved again.');
            Response.Get('entryNo', Token);
            Entry.Get(Token.AsValue().AsInteger(), true);
            Assert.AreEqual(SupplyEntryNo, Entry."Source Ref. No.", 'The same selected supply is reserved again.');
        end;
    end;

    local procedure PostTrackedSupply(Item: Record Item; LocationCode: Code[10]; LotNo: Code[50]; SerialNo: Code[50]; PackageNo: Code[50]; Quantity: Decimal)
    var
        JournalLine: Record "Item Journal Line";
        Entry: Record "Reservation Entry";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryTracking: Codeunit "Library - Item Tracking";
    begin
        LibraryInventory.CreateItemJnlLine(JournalLine, JournalLine."Entry Type"::"Positive Adjmt.", WorkDate(), Item."No.", Quantity, LocationCode);
        if (LotNo <> '') or (SerialNo <> '') or (PackageNo <> '') then
            LibraryTracking.CreateItemJournalLineItemTracking(Entry, JournalLine, SerialNo, LotNo, PackageNo, Quantity);
        LibraryInventory.PostItemJournalLine(JournalLine."Journal Template Name", JournalLine."Journal Batch Name");
    end;

    local procedure CreateOpenSalesLine(var Item: Record Item; var SalesHeader: Record "Sales Header"; var SalesLine: Record "Sales Line"; OnHand: Decimal; LineQuantity: Decimal)
    var
        TransferHeader: Record "Transfer Header";
        TransferLine: Record "Transfer Line";
        LibrarySales: Codeunit "Library - Sales";
    begin
        CreateTransferLine(Item, TransferHeader, TransferLine, OnHand, 1);
        Item.Get(Item."No.");
        Item.Validate(Reserve, Item.Reserve::Optional);
        Item.Modify(true);
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Order, '');
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, Item."No.", LineQuantity);
        SalesLine.Validate("Location Code", TransferLine."Transfer-from Code");
        SalesLine.Validate(Reserve, SalesLine.Reserve::Optional);
        SalesLine.Validate("Shipment Date", WorkDate());
        SalesLine.Modify(true);
    end;

    local procedure AddSalesLine(SalesHeader: Record "Sales Header"; TemplateLine: Record "Sales Line"; var SalesLine: Record "Sales Line"; LineQuantity: Decimal)
    var
        LibrarySales: Codeunit "Library - Sales";
    begin
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, TemplateLine."No.", LineQuantity);
        SalesLine.Validate("Location Code", TemplateLine."Location Code");
        SalesLine.Validate(Reserve, SalesLine.Reserve::Optional);
        SalesLine.Validate("Shipment Date", WorkDate());
        SalesLine.Modify(true);
    end;

    local procedure ReserveSalesLine(SalesHeader: Record "Sales Header"; SalesLine: Record "Sales Line"; Quantity: Decimal): Integer
    var
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Request.Add('quantity', Quantity);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);
        AssertStatus(Response, 'Success');
        Response.Get('entryNo', Token);
        exit(Token.AsValue().AsInteger());
    end;

    local procedure VerifySalesEligibility(CaseName: Text)
    var
        Item: Record Item;
        TransferHeader: Record "Transfer Header";
        TransferLine: Record "Transfer Line";
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ReservationEntry: Record "Reservation Entry";
        LibrarySales: Codeunit "Library - Sales";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        EntryNo: Integer;
    begin
        // Story #159 AC03 | Time: WorkDate for owned demand | Risk: Create bypasses AutoReserve eligibility.
        CreateTransferLine(Item, TransferHeader, TransferLine, 10, 1);
        Item.Get(Item."No.");
        Item.Validate(Reserve, Item.Reserve::Optional);
        Item.Modify(true);
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Order, '');
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, Item."No.", 3);
        SalesLine.Validate("Location Code", TransferLine."Transfer-from Code");
        SalesLine.Validate(Reserve, SalesLine.Reserve::Optional);
        SalesLine.Validate("Shipment Date", WorkDate());
        case CaseName of
            'itemNever':
                begin
                    Item.Get(Item."No.");
                    Item.Validate(Reserve, Item.Reserve::Never);
                    Item.Modify(true);
                end;
            'lineNever':
                SalesLine.Validate(Reserve, SalesLine.Reserve::Never);
            'drop':
                SalesLine."Drop Shipment" := true;
            'special':
                SalesLine."Special Order" := true;
            'date':
                SalesLine."Shipment Date" := 0D;
        end;
        SalesLine.Modify(true);
        Request.Add('sourceType', Database::"Sales Line");
        Request.Add('sourceNo', SalesHeader."No.");
        Request.Add('sourceLineNo', SalesLine."Line No.");
        Request.Add('quantity', 2);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);
        ReservationEntry.SetRange("Item No.", Item."No.");
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        if CaseName = 'valid' then begin
            AssertStatus(Response, 'Success');
            Assert.AreEqual(2, ReservationEntry.Count(), 'Eligible sales source produces a real pair.');
            Response.Get('entryNo', Token);
            EntryNo := Token.AsValue().AsInteger();
            Clear(Request);
            Clear(Response);
            Request.Add('entryNo', EntryNo);
            Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", Request, Response);
            AssertStatus(Response, 'Success');
            Assert.IsTrue(ReservationEntry.IsEmpty(), 'Valid sales pair is cancelled normally.');
        end else begin
            AssertStatus(Response, 'Error');
            Assert.IsTrue(Response.Get('code', Token), 'Eligibility refusal is coded.');
            Assert.AreEqual('PreconditionFailed', Token.AsValue().AsText(), 'Shared eligibility policy.');
            Assert.IsTrue(ReservationEntry.IsEmpty(), 'Refusal writes no reservation pair.');
            // Issue 383: the shared policy answers a next step that fits the fault.
            Clear(Response);
            Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, 1033, Response);
            Response.Get('nextStep', Token);
            case CaseName of
                'drop', 'special':
                    Assert.AreEqual('Choose a line that is not a drop shipment or special order.', Token.AsValue().AsText(), CaseName);
                'date':
                    Assert.AreEqual('Enter a shipment date on the line, then try again.', Token.AsValue().AsText(), CaseName);
                else
                    Assert.AreEqual('Change the item''s Reserve setting or reserve manually.', Token.AsValue().AsText(), CaseName);
            end;
        end;
    end;

    local procedure VerifyCancelConsistency(CaseName: Text)
    var
        Item: Record Item;
        TransferHeader: Record "Transfer Header";
        TransferLine: Record "Transfer Line";
        Demand: Record "Reservation Entry";
        Supply: Record "Reservation Entry";
        Pair: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        EntryNo: Integer;
        BeforeCount: Integer;
        DemandModifiedAt: DateTime;
        SupplyModifiedAt: DateTime;
    begin
        // Story #159 AC03 | Time: WorkDate | Risk: cancelling one side destroys an inconsistent reservation pair.
        CreateTransferLine(Item, TransferHeader, TransferLine, 10, 6);
        Request.Add('sourceType', Database::"Transfer Line");
        Request.Add('sourceNo', TransferHeader."No.");
        Request.Add('sourceLineNo', TransferLine."Line No.");
        Request.Add('quantity', 3);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, Response);
        AssertStatus(Response, 'Success');
        Response.Get('entryNo', Token);
        EntryNo := Token.AsValue().AsInteger();
        Demand.Get(EntryNo, false);
        Supply.Get(EntryNo, true);
        case CaseName of
            'status':
                Supply."Reservation Status" := Supply."Reservation Status"::Tracking;
            'quantity':
                Supply."Quantity (Base)" += 1;
            'item':
                Supply."Item No." := 'W8-MISMATCH';
        end;
        // Deliberately corrupt only this test's own native pair to exercise defensive cancellation.
        if CaseName = 'missing' then
            Supply.Delete(false)
        else begin
            Supply.Modify(false);
            SupplyModifiedAt := Supply.SystemModifiedAt;
        end;
        DemandModifiedAt := Demand.SystemModifiedAt;
        Pair.SetRange("Entry No.", EntryNo);
        BeforeCount := Pair.Count();
        Clear(Request);
        Clear(Response);
        Request.Add('entryNo', EntryNo);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Cancel", Request, Response);
        AssertStatus(Response, 'Error');
        Assert.IsTrue(Response.Get('code', Token), 'Inconsistent pair refusal is coded.');
        Assert.AreEqual('PreconditionFailed', Token.AsValue().AsText(), 'Pair consistency is checked.');
        Assert.AreEqual(BeforeCount, Pair.Count(), 'No side was removed.');
        Demand.Get(EntryNo, false);
        Assert.AreEqual(DemandModifiedAt, Demand.SystemModifiedAt, 'Demand side unchanged.');
        if CaseName <> 'missing' then begin
            Supply.Get(EntryNo, true);
            Assert.AreEqual(SupplyModifiedAt, Supply.SystemModifiedAt, 'Supply side unchanged.');
        end;
    end;

    local procedure CreateTransferLine(var Item: Record Item; var TransferHeader: Record "Transfer Header"; var TransferLine: Record "Transfer Line"; OnHand: Decimal; LineQuantity: Decimal)
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        InTransitLocation: Record Location;
    begin
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, OnHand);
        Helper.CreateTransferHeader(TransferHeader, FromLocation.Code, ToLocation.Code, InTransitLocation.Code);
        Helper.CreateTransferLine(TransferHeader, Item."No.", LineQuantity);
        TransferLine.SetRange("Document No.", TransferHeader."No.");
        TransferLine.FindFirst();
    end;

    local procedure CreateJournalLineWithStock(var Item: Record Item; var JournalLine: Record "Item Journal Line")
    var
        Location: Record Location;
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryWarehouse: Codeunit "Library - Warehouse";
    begin
        LibraryWarehouse.CreateLocationWithInventoryPostingSetup(Location);
        LibraryInventory.CreateItem(Item);
        Helper.CreatePositiveAdjustment(Item."No.", Location.Code, 10);
        LibraryInventory.CreateItemJnlLine(JournalLine, JournalLine."Entry Type"::Transfer, WorkDate(), Item."No.", 3, Location.Code);
    end;

    local procedure SetNegativeAdjustment(var JournalLine: Record "Item Journal Line")
    begin
        JournalLine.Validate("Entry Type", JournalLine."Entry Type"::"Negative Adjmt.");
        JournalLine.Modify(true);
    end;

    local procedure JournalRequest(JournalLine: Record "Item Journal Line"; SourceSubtype: Integer) Request: JsonObject
    begin
        Request.Add('sourceType', Database::"Item Journal Line");
        Request.Add('sourceSubtype', SourceSubtype);
        Request.Add('sourceNo', JournalLine."Journal Template Name");
        Request.Add('sourceBatchName', JournalLine."Journal Batch Name");
        Request.Add('sourceLineNo', JournalLine."Line No.");
        Request.Add('quantity', 1);
    end;

    local procedure VerifyJournalRefusal(JournalLine: Record "Item Journal Line"; Request: JsonObject; SentSubtype: Integer)
    var
        Response: JsonObject;
        ErrorEnglishLbl: Label 'Item journal line %1 %2 %3 cannot be reserved. Only item journal lines with entry type Transfer (4) can be reserved.', Locked = true;
        ErrorIcelandicLbl: Label 'Ekki er hægt að taka frá fyrir vörubókarlínu %1 %2 %3. Aðeins er hægt að taka frá fyrir vörubókarlínur með færslutegundinni Millifærsla (4).', Locked = true;
    begin
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, 1033, Response);
        AssertJournalRefusal(Response, SentSubtype,
            StrSubstNo(ErrorEnglishLbl, JournalLine."Journal Template Name", JournalLine."Journal Batch Name", JournalLine."Line No."),
            'an item journal line with entry type Transfer (4)',
            'Name an item journal line with entry type Transfer and send sourceSubtype 4. This line cannot be reserved.');
        Clear(Response);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reservation.Create", Request, 1039, Response);
        AssertJournalRefusal(Response, SentSubtype,
            StrSubstNo(ErrorIcelandicLbl, JournalLine."Journal Template Name", JournalLine."Journal Batch Name", JournalLine."Line No."),
            'vörubókarlína með færslutegundinni Millifærsla (4)',
            'Tilgreindu vörubókarlínu með færslutegundinni Millifærsla og sendu sourceSubtype 4. Ekki er hægt að taka frá fyrir þessa línu.');
        AssertNoJournalReservation(JournalLine);
    end;

    local procedure AssertJournalRefusal(Response: JsonObject; SentSubtype: Integer; ErrorText: Text; ExpectedText: Text; NextStepText: Text)
    begin
        AssertStatus(Response, 'Error');
        AssertText(Response, 'code', 'InvalidParameter');
        AssertText(Response, 'parameter', 'sourceSubtype');
        AssertText(Response, 'received', Format(SentSubtype, 0, 9));
        AssertText(Response, 'error', ErrorText);
        AssertText(Response, 'expected', ExpectedText);
        AssertText(Response, 'nextStep', NextStepText);
    end;

    local procedure AssertNoJournalReservation(JournalLine: Record "Item Journal Line")
    var
        Entry: Record "Reservation Entry";
    begin
        Entry.SetRange("Item No.", JournalLine."Item No.");
        Assert.IsTrue(Entry.IsEmpty(), 'A refused request leaves no reservation entry for the item.');
    end;

    local procedure AssertText(Response: JsonObject; KeyName: Text; Expected: Text)
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(KeyName, Token), 'Missing in the answer: ' + KeyName);
        Assert.AreEqual(Expected, Token.AsValue().AsText(), KeyName);
    end;

    local procedure AssertStatus(ResponseJson: JsonObject; Expected: Text)
    var
        Token: JsonToken;
        Serialized: Text;
    begin
        ResponseJson.WriteTo(Serialized);
        Assert.IsTrue(ResponseJson.Get('status', Token), 'status missing: ' + Serialized);
        Assert.AreEqual(Expected, Token.AsValue().AsText(), Serialized);
    end;

    /// <summary>Issue 347 AC2/AC3: a missing or malformed entryNo gets a next step, and the existing reservation stays.</summary>
    [Test]
    procedure Issue347_CancelMissingOrMalformedEntryNo_HasNextStep()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ReservationEntry: Record "Reservation Entry";
        EntryNo: Integer;
    begin
        DomainSetup.EnableReservations();
        CreateOpenSalesLine(Item, SalesHeader, SalesLine, 10, 2);
        EntryNo := ReserveSalesLine(SalesHeader, SalesLine, 2);
        VerifyCancelRefusal('{}', 'MissingParameter', '<missing>');
        VerifyCancelRefusal('{"entryNo":"' + Format(EntryNo, 0, 9) + '"}', 'InvalidParameterFormat', '"' + Format(EntryNo, 0, 9) + '"');
        VerifyCancelRefusal('{"entryNo":null}', 'InvalidParameterFormat', 'null');
        VerifyCancelRefusal('{"entryNo":0}', 'InvalidParameterFormat', '0');
        VerifyCancelRefusal('{"entryNo":-1}', 'InvalidParameterFormat', '-1');
        VerifyCancelRefusal('{"entryNo":1.5}', 'InvalidParameterFormat', '1.5');
        VerifyCancelRefusal('{"entryNo":[1]}', 'InvalidParameterFormat', '[1]');
        ReservationEntry.SetRange("Entry No.", EntryNo);
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        Assert.AreEqual(2, ReservationEntry.Count(), 'The reservation pair is unchanged.');
    end;

    /// <summary>Issue 347: an entry that is not a reservation keeps InvalidParameter and gets a next step.</summary>
    [Test]
    procedure Issue347_CancelSurplusEntry_HasNextStep()
    var
        Item: Record Item;
        TransferHeader: Record "Transfer Header";
        TransferLine: Record "Transfer Line";
        ReservationEntry: Record "Reservation Entry";
        EntryNo: Integer;
    begin
        DomainSetup.EnableReservations();
        CreateTransferLine(Item, TransferHeader, TransferLine, 10, 2);
        if ReservationEntry.FindLast() then
            EntryNo := ReservationEntry."Entry No.";
        EntryNo += 1;
        ReservationEntry.Init();
        ReservationEntry."Entry No." := EntryNo;
        ReservationEntry.Positive := true;
        ReservationEntry."Item No." := Item."No.";
        ReservationEntry."Reservation Status" := ReservationEntry."Reservation Status"::Surplus;
        ReservationEntry.Insert(false);
        VerifyCancelRefusal('{"entryNo":' + Format(EntryNo, 0, 9) + '}', 'InvalidParameter', Format(EntryNo, 0, 9));
        Assert.IsTrue(ReservationEntry.Get(EntryNo, true), 'The surplus entry is unchanged.');
    end;

    local procedure VerifyCancelRefusal(RequestText: Text; ExpectedCode: Text; ExpectedReceived: Text)
    begin
        Helper.VerifyRefusal("Message Type ori"::"Inventory.Reservation.Cancel", '', RequestText, ExpectedCode, 'entryNo', ExpectedReceived);
    end;
}
