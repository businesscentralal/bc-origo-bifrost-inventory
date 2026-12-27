namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Transfer;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>
/// Unit tests for Inventory.TransferOrder.Create message type.
/// </summary>
codeunit 96913 "Transfer Order Create Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Transfer Order Test Helper";
        IsInitialized: Boolean;
        SessionLanguageId: Integer;

    local procedure Initialize()
    begin
        if IsInitialized then exit;
        IsInitialized := true;
    end;

    [Test]
    procedure Create_AllRequiredFields_ReturnsSuccess()
    var
        FromLocation, ToLocation, InTransitLocation : Record Location;
        Item: Record Item;
        TransferHeader: Record "Transfer Header";
        RequestJson, ResponseJson : JsonObject;
        DocumentNoToken, StatusToken : JsonToken;
    begin
        InitializeLanguage();
        // [SCENARIO] Create a transfer order with all required fields
        Initialize();

        // [GIVEN] Locations and an item exist
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);

        // [GIVEN] A Create message with all required fields
        RequestJson.Add('transferFromCode', FromLocation.Code);
        RequestJson.Add('transferToCode', ToLocation.Code);
        RequestJson.Add('inTransitCode', InTransitLocation.Code);

        // [WHEN] Task runs
        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", RequestJson, ResponseJson);

        // [THEN] Response is Success and a Transfer Header exists
        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Success', StatusToken.AsValue().AsText(), 'Status should be Success');
        Assert.IsTrue(ResponseJson.Get('documentNo', DocumentNoToken), 'documentNo missing');
        Assert.IsTrue(TransferHeader.Get(DocumentNoToken.AsValue().AsCode()), 'Transfer Header should exist');
        Assert.AreEqual(FromLocation.Code, TransferHeader."Transfer-from Code", 'From location mismatch');
        Assert.AreEqual(ToLocation.Code, TransferHeader."Transfer-to Code", 'To location mismatch');
    end;

    [Test]
    procedure Create_MissingFromCode_ReturnsError()
    var
        FromLocation, ToLocation, InTransitLocation : Record Location;
        Item: Record Item;
        RequestJson, ResponseJson : JsonObject;
        StatusToken: JsonToken;
    begin
        InitializeLanguage();
        // [SCENARIO] Missing transferFromCode produces an Error response
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);

        RequestJson.Add('transferToCode', ToLocation.Code);
        RequestJson.Add('inTransitCode', InTransitLocation.Code);

        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", RequestJson, ResponseJson);

        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Error', StatusToken.AsValue().AsText(), 'Status should be Error');
        Assert.IsTrue(ResponseJson.Get('code', StatusToken), 'code missing');
        Assert.AreEqual('MissingParameter', StatusToken.AsValue().AsText(), 'code');
        Assert.IsTrue(ResponseJson.Get('parameter', StatusToken), 'parameter missing');
        Assert.AreEqual('transferFromCode', StatusToken.AsValue().AsText(), 'parameter');
    end;

    [Test]
    procedure Create_WithItemLine_ReturnsLineAndQuantityTotal()
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        InTransitLocation: Record Location;
        Item: Record Item;
        TransferLine: Record "Transfer Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Lines: JsonArray;
        LineJson: JsonObject;
        LinesToken: JsonToken;
        LineToken: JsonToken;
        ValueToken: JsonToken;
        TotalsToken: JsonToken;
        TotalsObject: JsonObject;
        LinesArray: JsonArray;
        DocumentNo: Code[20];
    begin
        InitializeLanguage();
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        LineJson.Add('itemNo', Item."No.");
        LineJson.Add('quantity', 4);
        Lines.Add(LineJson);
        RequestJson.Add('transferFromCode', FromLocation.Code);
        RequestJson.Add('transferToCode', ToLocation.Code);
        RequestJson.Add('inTransitCode', InTransitLocation.Code);
        RequestJson.Add('lines', Lines);
        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", RequestJson, ResponseJson);
        Assert.IsTrue(ResponseJson.Get('lines', LinesToken), 'Response should contain lines');
        LinesArray := LinesToken.AsArray();
        LinesArray.Get(0, LineToken);
        LineToken.AsObject().Get('lineNo', ValueToken);
        Assert.AreEqual(10000, ValueToken.AsValue().AsInteger(), 'Line number');
        LineToken.AsObject().Get('itemNo', ValueToken);
        Assert.AreEqual(Item."No.", ValueToken.AsValue().AsText(), 'Item no.');
        LineToken.AsObject().Get('description', ValueToken);
        Assert.AreEqual(Item.Description, ValueToken.AsValue().AsText(), 'Description from the item');
        Assert.IsTrue(ResponseJson.Get('totals', TotalsToken), 'Response should contain totals');
        TotalsObject := TotalsToken.AsObject();
        TotalsObject.Get('quantity', ValueToken);
        Assert.AreEqual(4, ValueToken.AsValue().AsDecimal(), 'Quantity total');
        ResponseJson.Get('documentNo', ValueToken);
        DocumentNo := CopyStr(ValueToken.AsValue().AsCode(), 1, MaxStrLen(DocumentNo));
        TransferLine.SetRange("Document No.", DocumentNo);
        Assert.AreEqual(1, TransferLine.Count(), 'One transfer line stored');
    end;

    [Test]
    procedure Create_BadLines_ReturnsEveryProblemAndNoHeader()
    var
        TransferHeader: Record "Transfer Header";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Lines: JsonArray;
        Line1: JsonObject;
        Line2: JsonObject;
        ErrorToken: JsonToken;
        ErrorText: Text;
        HeaderCount: Integer;
    begin
        InitializeLanguage();
        Initialize();
        HeaderCount := TransferHeader.Count();
        Line1.Add('itemNo', 'NO-SUCH-ITEM');
        Line1.Add('quantity', 1);
        Line2.Add('itemNo', 'ALSO-MISSING');
        Line2.Add('quantity', 'abc');
        Lines.Add(Line1);
        Lines.Add(Line2);
        RequestJson.Add('transferFromCode', 'FROM');
        RequestJson.Add('transferToCode', 'TO');
        RequestJson.Add('inTransitCode', 'TRANSIT');
        RequestJson.Add('lines', Lines);
        GlobalLanguage(1033);
        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", RequestJson, ResponseJson);
        GlobalLanguage(SessionLanguageId);
        ResponseJson.Get('error', ErrorToken);
        ResponseJson.WriteTo(ErrorText); // lines[n] is the "parameter" of each entry
        Assert.IsTrue(StrPos(ErrorText, 'lines[1].itemNo') > 0, ErrorText);
        Assert.IsTrue(StrPos(ErrorText, 'lines[2].quantity') > 0, ErrorText);
        Assert.IsTrue(StrPos(ErrorText, 'is not a number') > 0, ErrorText);
        Assert.AreEqual(HeaderCount, TransferHeader.Count(), 'No transfer header created');
    end;

    [Test]
    procedure Create_WithoutLines_OmitsLinesFromResponse()
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        InTransitLocation: Record Location;
        Item: Record Item;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        StatusToken: JsonToken;
    begin
        InitializeLanguage();
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        RequestJson.Add('transferFromCode', FromLocation.Code);
        RequestJson.Add('transferToCode', ToLocation.Code);
        RequestJson.Add('inTransitCode', InTransitLocation.Code);
        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", RequestJson, ResponseJson);
        ResponseJson.Get('status', StatusToken);
        Assert.AreEqual('Success', StatusToken.AsValue().AsText(), 'Status');
        Assert.IsFalse(ResponseJson.Contains('lines'), 'Header-only response has no lines');
    end;

    [Test]
    procedure TransferOrderCreateHelp_DocumentsLinesContract()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        ContractText: Text;
    begin
        InitializeLanguage();
        MessageType := "Message Type ori"::"Inventory.TransferOrder.Create";
        Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'Transfer order create declares a contract');
        Assert.IsTrue(Contract.Contains('notes'), 'Contract has notes');
        Assert.IsTrue(Contract.Contains('parameters'), 'Contract has parameters');
        Assert.IsTrue(Contract.Contains('errors'), 'Contract has errors');
        Contract.WriteTo(ContractText);
        Assert.AreEqual(0, StrPos(ContractText, 'SetUpNewLine'), 'Contract has no SetUpNewLine wording');
        Assert.AreEqual(0, StrPos(ContractText, 'SetupNewLine'), 'Contract names no SetupNewLine type');
        Assert.IsTrue(StrPos(ContractText, 'all-or-nothing') > 0, 'Contract names all-or-nothing');
        Assert.IsTrue(StrPos(ContractText, '200') > 0, 'Contract names the 200 line cap');
        Assert.IsTrue(StrPos(ContractText, 'lines') > 0, 'Contract mentions lines');
    end;

    /// <summary>Typed reader migration refuses a malformed Boolean before creating a document.</summary>
    [Test]
    procedure Create_InvalidBoolean_ReturnsErrorWithoutHeader()
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        InTransitLocation: Record Location;
        Item: Record Item;
        TransferHeader: Record "Transfer Header";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
        HeaderCount: Integer;
    begin
        InitializeLanguage();
        // PR #29 B2 | Time: WorkDate defaults; no date input | Risk: None
        // [GIVEN] A valid route with a malformed typed option. The public surface is message dispatch.
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        TransferHeader.SetRange("Transfer-from Code", FromLocation.Code);
        HeaderCount := TransferHeader.Count();
        RequestJson.Add('transferFromCode', FromLocation.Code);
        RequestJson.Add('transferToCode', ToLocation.Code);
        RequestJson.Add('inTransitCode', InTransitLocation.Code);
        RequestJson.Add('directTransfer', 'not-a-boolean');
        // [WHEN] Dispatch through the migrated production reader.
        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", RequestJson, ResponseJson);
        // [THEN] The typed error names the input and leaves no header behind.
        Assert.IsTrue(ResponseJson.Get('status', Token), 'status missing');
        Assert.AreEqual('Error', Token.AsValue().AsText(), 'Malformed Boolean must fail');
        Assert.IsTrue(ResponseJson.Get('parameter', Token), 'parameter missing');
        Assert.AreEqual('directTransfer', Token.AsValue().AsText(), 'Malformed input must be named');
        Assert.AreEqual(HeaderCount, TransferHeader.Count(), 'Rejected input must not create a header');
    end;

    [Test]
    procedure Issue348_DirectWithoutRoute_CreatesDirectOrder()
    var
        FromLocation, ToLocation, InTransitLocation : Record Location;
        Item: Record Item;
        LanguageId: Integer;
    begin
        InitializeLanguage();
        // [SCENARIO] Issue348 AC1 | Time: WorkDate default | Risk: the location validation resets Direct Transfer when there is no route.
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        foreach LanguageId in SupportedLanguages() do
            VerifyCreatedOrder(CreateRequest(FromLocation.Code, ToLocation.Code, '', true), LanguageId, true, '');
    end;

    [Test]
    procedure Issue348_DirectWithoutRoute_WithLine_CreatesDirectOrder()
    var
        FromLocation, ToLocation, InTransitLocation : Record Location;
        Item: Record Item;
        TransferLine: Record "Transfer Line";
        LanguageId: Integer;
    begin
        InitializeLanguage();
        // [SCENARIO] Issue348 AC1 | Time: WorkDate default | Risk: the line was refused because the in-transit code was missing.
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        foreach LanguageId in SupportedLanguages() do begin
            TransferLine.SetRange("Document No.", VerifyCreatedOrder(CreateRequestWithLine(FromLocation.Code, ToLocation.Code, Item."No."), LanguageId, true, ''));
            Assert.AreEqual(1, TransferLine.Count(), 'One transfer line stored');
            TransferLine.FindFirst();
            Assert.AreEqual(Item."No.", TransferLine."Item No.", 'Item on the line');
            Assert.AreEqual(3, TransferLine.Quantity, 'Quantity on the line');
        end;
    end;

    [Test]
    procedure Issue348_DirectAgainstInTransitRoute_RequestWins()
    var
        FromLocation, ToLocation, InTransitLocation : Record Location;
        Item: Record Item;
    begin
        InitializeLanguage();
        // [SCENARIO] Issue348 AC3 (a) | Time: WorkDate default | Risk: the route decides instead of the request.
        // [GIVEN] A route with an in-transit code and a request for a direct transfer
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        CreateRoute(FromLocation.Code, ToLocation.Code, InTransitLocation.Code, false);
        // [THEN] The order is direct and has no in-transit code, also when the request names one
        VerifyCreatedOrder(CreateRequest(FromLocation.Code, ToLocation.Code, '', true), GlobalLanguage(), true, '');
        VerifyCreatedOrder(CreateRequest(FromLocation.Code, ToLocation.Code, InTransitLocation.Code, true), GlobalLanguage(), true, '');
    end;

    [Test]
    procedure Issue348_NonDirectAgainstDirectRoute_RequestWins()
    var
        FromLocation, ToLocation, InTransitLocation, RouteInTransitLocation : Record Location;
        Item: Record Item;
        RequestJson: JsonObject;
    begin
        InitializeLanguage();
        // [SCENARIO] Issue348 AC2, AC3 (b) | Time: WorkDate default | Risk: a direct order that also has an in-transit code.
        // [GIVEN] A route with another in-transit code, direct where the platform has that route field (BC 29)
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        Helper.CreateLocationWithPostingSetup(RouteInTransitLocation, true);
        CreateRoute(FromLocation.Code, ToLocation.Code, RouteInTransitLocation.Code, true);
        // [THEN] directTransfer false and an omitted directTransfer both give a non-direct order with the in-transit code sent
        RequestJson := CreateRequest(FromLocation.Code, ToLocation.Code, InTransitLocation.Code, false);
        VerifyCreatedOrder(RequestJson, GlobalLanguage(), false, InTransitLocation.Code);
        RequestJson.Remove('directTransfer');
        VerifyCreatedOrder(RequestJson, GlobalLanguage(), false, InTransitLocation.Code);
    end;

    [Test]
    procedure Issue348_OmittedDirectTransferOnDirectRoute_StillNeedsInTransitCode()
    var
        FromLocation, ToLocation, InTransitLocation : Record Location;
        Item: Record Item;
        TransferHeader: Record "Transfer Header";
        RequestJson, ResponseJson : JsonObject;
        Token: JsonToken;
    begin
        InitializeLanguage();
        // [SCENARIO] Issue348 AC2 refusal | Time: none | Risk: a direct route stands in for the missing request value.
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        CreateRoute(FromLocation.Code, ToLocation.Code, InTransitLocation.Code, true);
        RequestJson.Add('transferFromCode', FromLocation.Code);
        RequestJson.Add('transferToCode', ToLocation.Code);
        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", RequestJson, ResponseJson);
        Assert.IsTrue(ResponseJson.Get('code', Token), 'code missing');
        Assert.AreEqual('MissingParameter', Token.AsValue().AsText(), 'code');
        Assert.IsTrue(ResponseJson.Get('parameter', Token), 'parameter missing');
        Assert.AreEqual('inTransitCode', Token.AsValue().AsText(), 'parameter');
        TransferHeader.SetRange("Transfer-from Code", FromLocation.Code);
        Assert.IsTrue(TransferHeader.IsEmpty(), 'A refused request creates no header');
    end;

    [Test]
    procedure Issue348_NonDirectToWarehouseLocation_StillCreatesOrder()
    var
        FromLocation, ToLocation, InTransitLocation, WarehouseLocation : Record Location;
        Item: Record Item;
        LibraryWarehouse: Codeunit "Library - Warehouse";
    begin
        InitializeLanguage();
        // [SCENARIO] Issue348 AC2 | Time: WorkDate default | Risk: validating Direct Transfer as false checks the receiving location for warehouse handling.
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        LibraryWarehouse.CreateLocationWMS(WarehouseLocation, false, true, false, true, false);
        VerifyCreatedOrder(CreateRequest(FromLocation.Code, WarehouseLocation.Code, InTransitLocation.Code, false), GlobalLanguage(), false, InTransitLocation.Code);
    end;

    [Test]
    procedure Issue348_RestrictedCaller_CreatesDirectOrder()
    var
        FromLocation, ToLocation, InTransitLocation : Record Location;
        Item: Record Item;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        RequestJson, ResponseJson : JsonObject;
    begin
        InitializeLanguage();
        // [SCENARIO] Issue348 AC1 | Time: WorkDate default | Risk: a caller with Bifrost Full Access and the native business user permissions, not SUPER.
        Initialize();
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
        RequestJson := CreateRequestWithLine(FromLocation.Code, ToLocation.Code, Item."No.");
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", RequestJson, ResponseJson);
        LowerPermissions.SetOutsideO365Scope();
        VerifyResponseAndHeader(ResponseJson, true, '');
    end;

    local procedure SupportedLanguages() Languages: List of [Integer]
    begin
        Languages.Add(1033);
        Languages.Add(1039);
    end;

    local procedure CreateRequest(FromCode: Code[10]; ToCode: Code[10]; InTransitCode: Code[10]; DirectTransfer: Boolean) RequestJson: JsonObject
    begin
        RequestJson.Add('transferFromCode', FromCode);
        RequestJson.Add('transferToCode', ToCode);
        RequestJson.Add('directTransfer', DirectTransfer);
        if InTransitCode <> '' then
            RequestJson.Add('inTransitCode', InTransitCode);
    end;

    local procedure CreateRequestWithLine(FromCode: Code[10]; ToCode: Code[10]; ItemNo: Code[20]) RequestJson: JsonObject
    var
        LineJson: JsonObject;
        Lines: JsonArray;
    begin
        RequestJson := CreateRequest(FromCode, ToCode, '', true);
        LineJson.Add('itemNo', ItemNo);
        LineJson.Add('quantity', 3);
        Lines.Add(LineJson);
        RequestJson.Add('lines', Lines);
    end;

    /// <summary>Creates a transfer route. Direct is set through its field trigger when the platform has the field: BC 29 does, BC 28 does not.</summary>
    local procedure CreateRoute(FromCode: Code[10]; ToCode: Code[10]; InTransitCode: Code[10]; Direct: Boolean)
    var
        TransferRoute: Record "Transfer Route";
        RouteReference: RecordRef;
        DirectTransferField: FieldRef;
    begin
        TransferRoute.Validate("Transfer-from Code", FromCode);
        TransferRoute.Validate("Transfer-to Code", ToCode);
        TransferRoute.Validate("In-Transit Code", InTransitCode);
        TransferRoute.Insert(true);
        if not Direct then
            exit;
        RouteReference.GetTable(TransferRoute);
        if not RouteReference.FieldExist(7) then
            exit;
        DirectTransferField := RouteReference.Field(7);
        DirectTransferField.Validate(true);
        RouteReference.Modify(true);
    end;

    /// <summary>Sends the request and checks the answer and the stored header.</summary>
    local procedure VerifyCreatedOrder(RequestJson: JsonObject; LanguageId: Integer; ExpectedDirect: Boolean; ExpectedInTransitCode: Code[10]): Code[20]
    var
        ResponseJson: JsonObject;
    begin
        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", RequestJson, LanguageId, ResponseJson);
        exit(VerifyResponseAndHeader(ResponseJson, ExpectedDirect, ExpectedInTransitCode));
    end;

    local procedure VerifyResponseAndHeader(ResponseJson: JsonObject; ExpectedDirect: Boolean; ExpectedInTransitCode: Code[10]): Code[20]
    var
        TransferHeader: Record "Transfer Header";
        Token: JsonToken;
        ResponseText: Text;
    begin
        ResponseJson.WriteTo(ResponseText);
        Assert.IsTrue(ResponseJson.Get('status', Token), ResponseText);
        Assert.AreEqual('Success', Token.AsValue().AsText(), ResponseText);
        Assert.IsTrue(ResponseJson.Get('directTransfer', Token), ResponseText);
        Assert.AreEqual(ExpectedDirect, Token.AsValue().AsBoolean(), 'directTransfer in the answer');
        Assert.IsTrue(ResponseJson.Get('inTransitCode', Token), ResponseText);
        Assert.AreEqual(ExpectedInTransitCode, Token.AsValue().AsText(), 'inTransitCode in the answer');
        Assert.IsTrue(ResponseJson.Get('documentNo', Token), ResponseText);
        TransferHeader.Get(Token.AsValue().AsCode());
        Assert.AreEqual(ExpectedDirect, TransferHeader."Direct Transfer", 'Direct Transfer on the stored header');
        Assert.AreEqual(ExpectedInTransitCode, TransferHeader."In-Transit Code", 'In-Transit Code on the stored header');
        exit(TransferHeader."No.");
    end;

    local procedure InitializeLanguage()
    begin
        // A failed test skips its own restore, so every test starts in the language of the test session.
        if SessionLanguageId = 0 then
            SessionLanguageId := GlobalLanguage();
        GlobalLanguage(SessionLanguageId);
    end;
}
