namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.Dimension;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Transfer;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Tests of stagingId and output on Inventory.TransferOrder.Create (#416). Every record, order and staged file is made by the
/// test; assertions filter on the created order or on the test's own locations.
/// </summary>
codeunit 97953 "Transfer Create Staged Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        InTransitLocation: Record Location;
        Item: Record Item;
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Transfer Order Test Helper";
        LibraryInventory: Codeunit "Library - Inventory";

    /// <summary>AC1 and AC4: 1,000 records in one call, inline answer; the file is gone and cannot be used again.</summary>
    [Test]
    procedure Staged1000_Inline_CreatesEveryLineAndUsesTheFile()
    var
        TransferLine: Record "Transfer Line";
        Request: JsonObject;
        Response: JsonObject;
        StagingId: Text;
    begin
        Initialize();
        StagingId := Stage(ItemRecords(1000));
        Request := StagedRequest(StagingId, '');
        Response := Send(Request, 1033);
        AssertSuccess(Response);
        TransferLine.SetRange("Document No.", CopyStr(GetText(Response, 'documentNo'), 1, 20));
        Assert.AreEqual(1000, TransferLine.Count(), 'stored lines');
        TransferLine.CalcSums(Quantity);
        Assert.AreEqual(500500, TransferLine.Quantity, 'stored quantity: 1 + 2 + ... + 1000');
        TransferLine.FindLast();
        Assert.AreEqual(10000000, TransferLine."Line No.", 'last line number');
        Assert.AreEqual(1000, GetArray(Response, 'lines').Count(), 'lines in the answer');
        Assert.AreEqual('1000', GetText(Response, 'noOfLines'), 'noOfLines');
        Assert.AreEqual('true', GetText(Response, 'stagingConsumed').ToLower(), 'stagingConsumed');
        Assert.IsFalse(Response.Contains('staged'), 'an inline answer has no staged');
        AssertTotal(Response, 500500);
        Assert.IsFalse(IsStaged(StagingId), 'the staged file is gone');

        Response := Send(Request, 1033);
        AssertProblem(Response, 'stagingId', 'RecordNotFound');
        Assert.AreEqual(1, CountOrders(), 'the second call creates no order');
    end;

    /// <summary>AC1: 1,000 records in one call with output staged.</summary>
    [Test]
    procedure Staged1000_OutputStaged_StoresTheCreatedLines()
    var
        TransferLine: Record "Transfer Line";
        Response: JsonObject;
        StagedLinesArray: JsonArray;
        LineToken: JsonToken;
        StagingId: Text;
        FileName: Text;
    begin
        Initialize();
        StagingId := Stage(ItemRecords(1000));
        Response := Send(StagedRequest(StagingId, 'Staged'), 1033);
        AssertSuccess(Response);
        TransferLine.SetRange("Document No.", CopyStr(GetText(Response, 'documentNo'), 1, 20));
        Assert.AreEqual(1000, TransferLine.Count(), 'stored lines');
        Assert.IsFalse(Response.Contains('lines'), 'the lines are not in the answer');
        Assert.AreEqual('true', GetText(Response, 'staged').ToLower(), 'staged');
        Assert.AreEqual('1000', GetText(Response, 'noOfLines'), 'noOfLines');
        Assert.AreEqual('true', GetText(Response, 'stagingConsumed').ToLower(), 'stagingConsumed');
        Assert.AreEqual('Open', GetText(Response, 'statusAfter'), 'the header fields stay');
        AssertTotal(Response, 500500);
        Assert.AreNotEqual(StagingId, GetText(Response, 'stagingId'), 'the answer names the new file');
        Assert.IsFalse(IsStaged(StagingId), 'the sent file is gone');
        StagedLinesArray := TakeStaged(GetText(Response, 'stagingId'), FileName);
        Assert.AreEqual('transfer-order-lines.json', FileName, 'file name');
        Assert.AreEqual(1000, StagedLinesArray.Count(), 'lines in the new file');
        StagedLinesArray.Get(999, LineToken);
        Assert.AreEqual('10000000', GetText(LineToken.AsObject(), 'lineNo'), 'lineNo of the last line');
        Assert.AreEqual(Item."No.", GetText(LineToken.AsObject(), 'itemNo'), 'itemNo of the last line');
    end;

    /// <summary>AC2: fields that the lines array does not offer are stored from the record.</summary>
    [Test]
    procedure Staged_FieldsOutsideTheArray_AreStored()
    var
        DimensionValue: Record "Dimension Value";
        GeneralLedgerSetup: Record "General Ledger Setup";
        ItemVariant: Record "Item Variant";
        TransferLine: Record "Transfer Line";
        LibraryDimension: Codeunit "Library - Dimension";
        Fields: JsonObject;
        Records: JsonArray;
        Response: JsonObject;
    begin
        Initialize();
        LibraryInventory.CreateItemVariant(ItemVariant, Item."No.");
        GeneralLedgerSetup.Get();
        LibraryDimension.CreateDimensionValue(DimensionValue, GeneralLedgerSetup."Global Dimension 1 Code");
        Fields := ItemFields(Item."No.", 3);
        Fields.Add('VariantCode', ItemVariant.Code);
        Fields.Add('Description2', 'Bretti 7 þæö');
        Fields.Add('ShortcutDimension1Code', DimensionValue.Code);
        AddRecord(Records, Fields);
        Response := Send(StagedRequest(Stage(Records), ''), 1033);
        AssertSuccess(Response);
        TransferLine.Get(CopyStr(GetText(Response, 'documentNo'), 1, 20), 10000);
        Assert.AreEqual('Bretti 7 þæö', TransferLine."Description 2", 'Description 2');
        Assert.AreEqual(ItemVariant.Code, TransferLine."Variant Code", 'Variant Code');
        Assert.AreEqual(DimensionValue.Code, TransferLine."Shortcut Dimension 1 Code", 'Shortcut Dimension 1 Code');
    end;

    /// <summary>The same values give the same line from the array and from a staged file.</summary>
    [Test]
    procedure StagedLine_EqualsArrayLine()
    var
        ArrayLine: Record "Transfer Line";
        StagedLine: Record "Transfer Line";
        UnitOfMeasure: Record "Item Unit of Measure";
        ArrayRef: RecordRef;
        StagedRef: RecordRef;
        ArrayField: FieldRef;
        Line: JsonObject;
        Lines: JsonArray;
        Fields: JsonObject;
        Records: JsonArray;
        Request: JsonObject;
        ArrayResponse: JsonObject;
        StagedResponse: JsonObject;
        ArrayText: Text;
        StagedText: Text;
        FieldIndex: Integer;
    begin
        Initialize();
        LibraryInventory.CreateItemUnitOfMeasureCode(UnitOfMeasure, Item."No.", 12);
        Line.Add('itemNo', Item."No.");
        Line.Add('quantity', 2.5);
        Line.Add('unitOfMeasureCode', UnitOfMeasure.Code);
        Line.Add('shipmentDate', Format(WorkDate() + 3, 0, 9));
        Line.Add('description', 'Same line');
        Lines.Add(Line);
        Request := HeaderRequest();
        Request.Add('lines', Lines);
        ArrayResponse := Send(Request, 1033);
        AssertSuccess(ArrayResponse);

        // The record sends the fields in another order; the fixed order decides.
        Fields.Add('Description', 'Same line');
        Fields.Add('ShipmentDate', Format(WorkDate() + 3, 0, 9));
        Fields.Add('Quantity', '2.5');
        Fields.Add('UnitofMeasureCode', UnitOfMeasure.Code);
        Fields.Add('ItemNo_', Item."No.");
        AddRecord(Records, Fields);
        StagedResponse := Send(StagedRequest(Stage(Records), ''), 1033);
        AssertSuccess(StagedResponse);

        ArrayLine.Get(CopyStr(GetText(ArrayResponse, 'documentNo'), 1, 20), 10000);
        StagedLine.Get(CopyStr(GetText(StagedResponse, 'documentNo'), 1, 20), 10000);
        ArrayRef.GetTable(ArrayLine);
        StagedRef.GetTable(StagedLine);
        for FieldIndex := 1 to ArrayRef.FieldCount() do begin
            ArrayField := ArrayRef.FieldIndex(FieldIndex);
            if (ArrayField.Class = FieldClass::Normal) and (ArrayField.Number < 2000000000) and (ArrayField.Number <> ArrayLine.FieldNo("Document No.")) then
                Assert.AreEqual(Format(ArrayField.Value(), 0, 9), Format(StagedRef.Field(ArrayField.Number).Value(), 0, 9), ArrayField.Name);
        end;
        GetArray(ArrayResponse, 'lines').WriteTo(ArrayText);
        GetArray(StagedResponse, 'lines').WriteTo(StagedText);
        Assert.AreEqual(ArrayText, StagedText, 'lines in the answer');
    end;

    /// <summary>AC3: every problem of every record is answered with its parameter and code, and nothing is written.</summary>
    [Test]
    procedure Staged_BadValues_NameRecordAndField()
    var
        BlockedItem: Record Item;
        Fields: JsonObject;
        Records: JsonArray;
        Response: JsonObject;
        EnglishText: Text;
        StagingId: Text;
        LanguageId: Integer;
    begin
        Initialize();
        LibraryInventory.CreateItem(BlockedItem);
        BlockedItem.Validate(Blocked, true);
        BlockedItem.Modify(true);
        AddRecord(Records, ItemFields(Item."No.", 1));
        AddRecord(Records, ItemFields('X416-MISSING', 1));
        AddRecord(Records, ItemFields(BlockedItem."No.", 1));
        Fields.Add('Description', 'no item and no quantity');
        AddRecord(Records, Fields);
        Clear(Fields);
        Fields.Add('ItemNo_', '');
        Fields.Add('Quantity', 1);
        AddRecord(Records, Fields);
        Fields := ItemFields(Item."No.", 1);
        Fields.Add('VariantCode', 'X416');
        Fields.Add('UnitofMeasureCode', 'X416');
        AddRecord(Records, Fields);
        StagingId := Stage(Records);
        foreach LanguageId in SupportedLanguages() do begin
            Response := Send(StagedRequest(StagingId, ''), LanguageId);
            Assert.AreEqual('InvalidLine', GetText(Response, 'code'), 'code of several problems');
            Assert.AreEqual(7, GetArray(Response, 'errors').Count(), AsText(Response));
            AssertProblem(Response, 'stagingId[2].fields.ItemNo_', 'RecordNotFound');
            AssertProblem(Response, 'stagingId[3].fields.ItemNo_', 'PreconditionFailed');
            AssertProblem(Response, 'stagingId[4].fields.ItemNo_', 'MissingParameter');
            AssertProblem(Response, 'stagingId[4].fields.Quantity', 'MissingParameter');
            AssertProblem(Response, 'stagingId[5].fields.ItemNo_', 'MissingParameter');
            AssertProblem(Response, 'stagingId[6].fields.VariantCode', 'RecordNotFound');
            AssertProblem(Response, 'stagingId[6].fields.UnitofMeasureCode', 'RecordNotFound');
            AssertTranslated(Response, LanguageId, EnglishText);
            AssertNothingWritten(StagingId);
        end;
    end;

    /// <summary>AC3: a value that cannot be read, and an unknown field, are refused before the header is created.</summary>
    [Test]
    procedure Staged_UnreadableValue_Refused()
    var
        Fields: JsonObject;
        Records: JsonArray;
        Response: JsonObject;
        StagingId: Text;
    begin
        Initialize();
        AddRecord(Records, ItemFields(Item."No.", 1));
        Fields.Add('ItemNo_', Item."No.");
        Fields.Add('Quantity', 'abc');
        Fields.Add('NoSuchField', '1');
        AddRecord(Records, Fields);
        StagingId := Stage(Records);
        Response := Send(StagedRequest(StagingId, ''), 1033);
        AssertProblem(Response, 'stagingId[2].fields.Quantity', 'InvalidParameterFormat');
        AssertProblem(Response, 'stagingId[2].fields.NoSuchField', 'InvalidParameter');
        AssertNothingWritten(StagingId);
    end;

    /// <summary>AC3: Business Central refuses the second line after the header and the first line exist; all is rolled back.</summary>
    [Test]
    procedure Staged_LateBusinessCentralError_RollsBackEverything()
    var
        Fields: JsonObject;
        Records: JsonArray;
        Response: JsonObject;
        StagingId: Text;
        LanguageId: Integer;
    begin
        Initialize();
        AddRecord(Records, ItemFields(Item."No.", 1));
        Fields := ItemFields(Item."No.", 1);
        Fields.Add('Qty_toShip', 5);
        AddRecord(Records, Fields);
        StagingId := Stage(Records);
        foreach LanguageId in SupportedLanguages() do begin
            Response := SendRefusedByBusinessCentral(StagedRequest(StagingId, ''), LanguageId);
            Assert.AreEqual('BusinessCentralError', GetText(Response, 'code'), AsText(Response));
            Assert.AreEqual('stagingId[2].fields.Qty_toShip', GetText(Response, 'parameter'), AsText(Response));
            Assert.AreNotEqual('', GetText(Response, 'error'), AsText(Response));
            AssertNothingWritten(StagingId);
        end;
    end;

    /// <summary>A quantity of 0 and a blank variant or unit of measure are accepted, as on the array path.</summary>
    [Test]
    procedure Staged_ZeroQuantityAndBlankCodes_Accepted()
    var
        TransferLine: Record "Transfer Line";
        Fields: JsonObject;
        Records: JsonArray;
        Response: JsonObject;
    begin
        Initialize();
        Fields := ItemFields(Item."No.", 0);
        Fields.Add('VariantCode', '');
        AddRecord(Records, Fields);
        Response := Send(StagedRequest(Stage(Records), ''), 1033);
        AssertSuccess(Response);
        TransferLine.Get(CopyStr(GetText(Response, 'documentNo'), 1, 20), 10000);
        Assert.AreEqual(0, TransferLine.Quantity, 'quantity');
        Assert.AreEqual(Item."Base Unit of Measure", TransferLine."Unit of Measure Code", 'the unit of measure of the item');
    end;

    /// <summary>AC5: stagingId with lines is refused, also when lines is empty.</summary>
    [Test]
    procedure StagingIdWithLines_Refused()
    var
        Request: JsonObject;
        Response: JsonObject;
        EmptyLines: JsonArray;
        Lines: JsonArray;
        Line: JsonObject;
        EnglishText: Text;
        StagingId: Text;
        LanguageId: Integer;
    begin
        Initialize();
        StagingId := Stage(ItemRecords(1));
        Line.Add('itemNo', Item."No.");
        Line.Add('quantity', 1);
        Lines.Add(Line);
        foreach LanguageId in SupportedLanguages() do begin
            Request := StagedRequest(StagingId, '');
            Request.Add('lines', Lines);
            Response := Send(Request, LanguageId);
            AssertProblem(Response, 'stagingId', 'InvalidParameter');
            AssertTranslated(Response, LanguageId, EnglishText);
            Request.Replace('lines', EmptyLines);
            AssertProblem(Send(Request, LanguageId), 'stagingId', 'InvalidParameter');
            AssertNothingWritten(StagingId);
        end;
    end;

    /// <summary>Copies of the header are refused with InvalidParameter, also when they equal the header; key fields too.</summary>
    [Test]
    procedure Staged_HeaderFields_Refused()
    var
        Fields: JsonObject;
        Records: JsonArray;
        Response: JsonObject;
        EnglishText: Text;
        StagingId: Text;
        LanguageId: Integer;
    begin
        Initialize();
        Fields := ItemFields(Item."No.", 1);
        Fields.Add('TransferfromCode', FromLocation.Code);
        Fields.Add('TransfertoCode', ToLocation.Code);
        Fields.Add('InTransitCode', InTransitLocation.Code);
        Fields.Add('DirectTransfer', false);
        Fields.Add('Status', 'Open');
        AddRecord(Records, Fields);
        StagingId := Stage(Records);
        foreach LanguageId in SupportedLanguages() do begin
            Response := Send(StagedRequest(StagingId, ''), LanguageId);
            Assert.AreEqual(5, GetArray(Response, 'errors').Count(), AsText(Response));
            AssertProblem(Response, 'stagingId[1].fields.TransferfromCode', 'InvalidParameter');
            AssertProblem(Response, 'stagingId[1].fields.TransfertoCode', 'InvalidParameter');
            AssertProblem(Response, 'stagingId[1].fields.InTransitCode', 'InvalidParameter');
            AssertProblem(Response, 'stagingId[1].fields.DirectTransfer', 'InvalidParameter');
            AssertProblem(Response, 'stagingId[1].fields.Status', 'InvalidParameter');
            AssertTranslated(Response, LanguageId, EnglishText);
            AssertNothingWritten(StagingId);
        end;

        Clear(Records);
        Fields := ItemFields(Item."No.", 1);
        Fields.Add('DocumentNo_', 'X416');
        Fields.Add('LineNo_', 10000);
        AddRecord(Records, Fields);
        StagingId := Stage(Records);
        Response := Send(StagedRequest(StagingId, ''), 1033);
        AssertProblem(Response, 'stagingId[1].fields.DocumentNo_', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[1].fields.LineNo_', 'InvalidParameter');
        AssertNothingWritten(StagingId);
    end;

    /// <summary>Fields that Business Central maintains are refused with PermissionDenied. Every name on the list is a field of the table.</summary>
    [Test]
    procedure Staged_MaintainedFields_Refused()
    var
        StagedInput: Codeunit "Transfer Create Staged ori";
        Fields: JsonObject;
        Records: JsonArray;
        Response: JsonObject;
        FieldNames: List of [Text];
        FieldName: Text;
        EnglishText: Text;
        StagingId: Text;
        LanguageId: Integer;
    begin
        Initialize();
        FieldNames := StagedInput.GetMaintainedFieldNames();
        AssertRuledFields(FieldNames);
        Fields := ItemFields(Item."No.", 1);
        foreach FieldName in FieldNames do
            if FieldName in ['CompletelyShipped', 'CompletelyReceived'] then
                Fields.Add(FieldName, true)
            else
                Fields.Add(FieldName, 1);
        AddRecord(Records, Fields);
        StagingId := Stage(Records);
        foreach LanguageId in SupportedLanguages() do begin
            Response := Send(StagedRequest(StagingId, ''), LanguageId);
            Assert.AreEqual(FieldNames.Count(), GetArray(Response, 'errors').Count(), AsText(Response));
            foreach FieldName in FieldNames do
                AssertProblem(Response, 'stagingId[1].fields.' + FieldName, 'PermissionDenied');
            AssertTranslated(Response, LanguageId, EnglishText);
            AssertNothingWritten(StagingId);
        end;
    end;

    /// <summary>Output: another value and output staged without lines are refused; the array path accepts output staged.</summary>
    [Test]
    procedure Output_OnTheArrayPath()
    var
        Request: JsonObject;
        Response: JsonObject;
        EmptyLines: JsonArray;
        Lines: JsonArray;
        Line: JsonObject;
        EnglishText: Text;
        FileName: Text;
        LanguageId: Integer;
    begin
        Initialize();
        Request := HeaderRequest();
        Request.Add('output', 'file');
        AssertProblem(Send(Request, 1033), 'output', 'InvalidParameter');
        Request.Replace('output', 'staged');
        foreach LanguageId in SupportedLanguages() do begin
            Response := Send(Request, LanguageId);
            AssertProblem(Response, 'output', 'InvalidParameter');
            AssertTranslated(Response, LanguageId, EnglishText);
        end;
        Request.Add('lines', EmptyLines);
        AssertProblem(Send(Request, 1033), 'output', 'InvalidParameter');
        Assert.AreEqual(0, CountOrders(), 'no order after a refusal');

        Line.Add('itemNo', Item."No.");
        Line.Add('quantity', 4);
        Lines.Add(Line);
        Request.Replace('lines', Lines);
        Response := Send(Request, 1033);
        AssertSuccess(Response);
        Assert.IsFalse(Response.Contains('lines'), 'the lines are in the staged file');
        Assert.AreEqual('1', GetText(Response, 'noOfLines'), 'noOfLines');
        Assert.IsFalse(Response.Contains('stagingConsumed'), 'no staged file was sent');
        AssertTotal(Response, 4);
        Assert.AreEqual(1, TakeStaged(GetText(Response, 'stagingId'), FileName).Count(), 'lines in the new file');
    end;

    /// <summary>AC7: without stagingId and output the answer has no new field.</summary>
    [Test]
    procedure WithoutNewParameters_AnswerIsUnchanged()
    var
        Request: JsonObject;
        Response: JsonObject;
        Lines: JsonArray;
        Line: JsonObject;
        FieldName: Text;
        NewFields: List of [Text];
    begin
        Initialize();
        NewFields.AddRange('noOfLines', 'staged', 'stagingId', 'stagingConsumed');
        AssertNoFields(Send(HeaderRequest(), 1033), NewFields);
        Line.Add('itemNo', Item."No.");
        Line.Add('quantity', 4);
        Lines.Add(Line);
        Request := HeaderRequest();
        Request.Add('lines', Lines);
        Response := Send(Request, 1033);
        AssertNoFields(Response, NewFields);
        foreach FieldName in Response.Keys() do
            Assert.IsTrue(FieldName in ['status', 'documentNo', 'systemId', 'transferFromCode', 'transferToCode', 'inTransitCode', 'directTransfer', 'postingDate', 'shipmentDate', 'receiptDate', 'externalDocumentNo', 'statusAfter', 'lines', 'totals', 'warnings'], FieldName);
    end;

    /// <summary>A problem in the header and problems in the records are answered together.</summary>
    [Test]
    procedure HeaderAndRecordProblems_AnsweredTogether()
    var
        Request: JsonObject;
        Records: JsonArray;
        Response: JsonObject;
        StagingId: Text;
    begin
        Initialize();
        AddRecord(Records, ItemFields('X416-MISSING', 1));
        StagingId := Stage(Records);
        Request := StagedRequest(StagingId, '');
        Request.Replace('transferToCode', 'X416');
        Response := Send(Request, 1033);
        Assert.AreEqual('MultipleErrors', GetText(Response, 'code'), AsText(Response));
        AssertProblem(Response, 'transferToCode', 'RecordNotFound');
        AssertProblem(Response, 'stagingId[1].fields.ItemNo_', 'RecordNotFound');
        AssertNothingWritten(StagingId);
    end;

    /// <summary>A caller with Bifrost Full Access and the native business user permissions creates the order.</summary>
    [Test]
    procedure RestrictedCaller_CreatesFromStagedFile()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
        StagingId: Text;
    begin
        Initialize();
        StagingId := Stage(ItemRecords(2));
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        Response := Send(StagedRequest(StagingId, 'staged'), 1033);
        LowerPermissions.SetOutsideO365Scope();
        AssertSuccess(Response);
        Assert.AreEqual('2', GetText(Response, 'noOfLines'), 'noOfLines');
        Assert.IsFalse(IsStaged(StagingId), 'the staged file is gone');
    end;

    /// <summary>AC6: without write on Transfer Header both paths are refused alike, before the file is read.</summary>
    [Test]
    procedure NoTransferHeaderWrite_BothPathsRefused()
    var
        TransferHeader: Record "Transfer Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ArrayResponse: JsonObject;
        StagedResponse: JsonObject;
        UnknownFileResponse: JsonObject;
        StagingId: Text;
    begin
        Initialize();
        StagingId := Stage(ItemRecords(1));
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Stg No Head');
        Assert.IsFalse(TransferHeader.WritePermission(), 'the caller lacks write on Transfer Header');
        ArrayResponse := Execute(ArrayRequest());
        StagedResponse := Execute(StagedRequest(StagingId, ''));
        UnknownFileResponse := Execute(StagedRequest(LowerCase(Format(CreateGuid(), 0, 4)), ''));
        LowerPermissions.SetOutsideO365Scope();
        Assert.AreEqual('PermissionDenied', GetText(ArrayResponse, 'code'), AsText(ArrayResponse));
        Assert.AreEqual(AsText(ArrayResponse), AsText(StagedResponse), 'the staged path answers as the array path');
        Assert.AreEqual(AsText(ArrayResponse), AsText(UnknownFileResponse), 'the file is not looked up');
        AssertNothingWritten(StagingId);
    end;

    /// <summary>AC6: without insert on Transfer Line both paths get the error of Business Central, and the header is rolled back.</summary>
    [Test]
    procedure NoTransferLineInsert_BothPathsRefused()
    var
        TransferHeader: Record "Transfer Header";
        TransferLine: Record "Transfer Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ArrayResponse: JsonObject;
        StagedResponse: JsonObject;
        StagingId: Text;
    begin
        Initialize();
        StagingId := Stage(ItemRecords(1));
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Stg No Line');
        Assert.IsTrue(TransferHeader.WritePermission(), 'the caller has write on Transfer Header');
        Assert.IsFalse(TransferLine.WritePermission(), 'the caller lacks write on Transfer Line');
        ArrayResponse := Send(ArrayRequest(), 1033);
        StagedResponse := SendRefusedByBusinessCentral(StagedRequest(StagingId, ''), 1033);
        LowerPermissions.SetOutsideO365Scope();
        Assert.AreEqual('Error', GetText(ArrayResponse, 'status'), AsText(ArrayResponse));
        Assert.AreEqual('Error', GetText(StagedResponse, 'status'), AsText(StagedResponse));
        Assert.AreNotEqual('', GetText(ArrayResponse, 'code'), AsText(ArrayResponse));
        Assert.AreEqual(GetText(ArrayResponse, 'code'), GetText(StagedResponse, 'code'), AsText(StagedResponse));
        Assert.IsTrue(AsText(StagedResponse).Contains(TransferLine.TableName()), AsText(StagedResponse));
        AssertNothingWritten(StagingId);
    end;

    /// <summary>AC8: the help documents the parameters, the answer, the refusals, both field groups and an example.</summary>
    [Test]
    procedure Help_DocumentsStagedInput()
    var
        StagedInput: Codeunit "Transfer Create Staged ori";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Notes: Text;
        Examples: Text;
        FieldName: Text;
    begin
        Assert.IsTrue(ContractMgt.GetContract("Message Type ori"::"Inventory.TransferOrder.Create", Contract), 'contract');
        AssertNamed(GetArray(Contract, 'parameters'), 'stagingId');
        AssertNamed(GetArray(Contract, 'parameters'), 'output');
        AssertNamed(GetArray(GetObject(Contract, 'response'), 'fields'), 'staged');
        AssertNamed(GetArray(GetObject(Contract, 'response'), 'fields'), 'stagingId');
        AssertNamed(GetArray(GetObject(Contract, 'response'), 'fields'), 'noOfLines');
        AssertNamed(GetArray(GetObject(Contract, 'response'), 'fields'), 'stagingConsumed');
        Notes := GetText(Contract, 'notes');
        foreach FieldName in StagedInput.GetHeaderFieldNames() do
            Assert.IsTrue(Notes.Contains(FieldName), FieldName);
        foreach FieldName in StagedInput.GetMaintainedFieldNames() do
            Assert.IsTrue(Notes.Contains(FieldName), FieldName);
        Assert.IsTrue(Notes.Contains('not to stagingId'), Notes);
        AssertRelated(GetArray(Contract, 'related'), 'Data.Content.Convert');
        GetArray(Contract, 'examples').WriteTo(Examples);
        Assert.IsTrue(Examples.Contains('stagingConsumed'), Examples);
    end;

    local procedure Initialize()
    begin
        Clear(FromLocation);
        Clear(ToLocation);
        Clear(InTransitLocation);
        Clear(Item);
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 0);
    end;

    // The fields that the ruling on #416 names, so that none can leave the list unnoticed.
    local procedure AssertRuledFields(FieldNames: List of [Text])
    var
        Ruled: List of [Text];
        FieldName: Text;
    begin
        Ruled.AddRange('QuantityShipped', 'QuantityReceived', 'Qty_inTransit', 'OutstandingQuantity', 'QuantityBase', 'OutstandingQty_Base', 'Qty_toShipBase', 'Qty_ShippedBase');
        Ruled.AddRange('Qty_toReceiveBase', 'Qty_ReceivedBase', 'Qty_inTransitBase', 'CompletelyShipped', 'CompletelyReceived', 'DerivedFromLineNo_', 'PostedShippedTotalCO2e');
        foreach FieldName in Ruled do
            Assert.IsTrue(FieldNames.Contains(FieldName), FieldName);
    end;

    local procedure HeaderRequest() Request: JsonObject
    begin
        Request.Add('transferFromCode', FromLocation.Code);
        Request.Add('transferToCode', ToLocation.Code);
        Request.Add('inTransitCode', InTransitLocation.Code);
    end;

    local procedure ArrayRequest() Request: JsonObject
    var
        Lines: JsonArray;
        Line: JsonObject;
    begin
        Line.Add('itemNo', Item."No.");
        Line.Add('quantity', 1);
        Lines.Add(Line);
        Request := HeaderRequest();
        Request.Add('lines', Lines);
    end;

    local procedure StagedRequest(StagingId: Text; OutputText: Text) Request: JsonObject
    begin
        Request := HeaderRequest();
        Request.Add('stagingId', StagingId);
        if OutputText <> '' then
            Request.Add('output', OutputText);
    end;

    local procedure ItemRecords(NoOfRecords: Integer) Records: JsonArray
    var
        RecordIndex: Integer;
    begin
        for RecordIndex := 1 to NoOfRecords do
            AddRecord(Records, ItemFields(Item."No.", RecordIndex));
    end;

    local procedure ItemFields(ItemNo: Code[20]; Quantity: Decimal) Fields: JsonObject
    begin
        Fields.Add('ItemNo_', ItemNo);
        Fields.Add('Quantity', Quantity);
    end;

    local procedure AddRecord(var Records: JsonArray; Fields: JsonObject)
    var
        Entry: JsonObject;
    begin
        Entry.Add('fields', Fields.Clone());
        Records.Add(Entry);
    end;

    local procedure Send(Request: JsonObject; LanguageId: Integer) Response: JsonObject
    begin
        Helper.ProcessMessage("Message Type ori"::"Inventory.TransferOrder.Create", Request, LanguageId, Response);
    end;

    // Sends a request that Business Central refuses during the write, and returns the answer a real caller gets. The dispatcher
    // stores and commits the message and then lets the error through. The stored message is then processed as the API and the
    // task scheduler do it: Message Task ori, and Message Error ori after an error. Both are internal to Foundation.
    local procedure SendRefusedByBusinessCentral(Request: JsonObject; LanguageId: Integer) Response: JsonObject
    var
        TempBlob: Codeunit "Temp Blob";
        MessageRef: RecordRef;
        MessageVariant: Variant;
        InStr: InStream;
    begin
        asserterror Send(Request, LanguageId);
        MessageRef.Open(10077897); // Message ori
        MessageRef.SetView('SORTING(SystemCreatedAt) ORDER(Descending)');
        MessageRef.FindFirst();
        MessageVariant := MessageRef;
        Assert.IsFalse(Codeunit.Run(10078251, MessageVariant), 'the write is refused'); // Message Task ori
        Codeunit.Run(10078249, MessageVariant); // Message Error ori
        MessageRef.Find();
        TempBlob.FromRecordRef(MessageRef, 9); // Response Data
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        Assert.IsTrue(Response.ReadFrom(InStr), 'the answer is JSON');
    end;

    // Runs the type itself: the dispatcher does not offer it to a caller without the right.
    local procedure Execute(Request: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Interface "Msg Interface ori";
    begin
        Impl := "Message Type ori"::"Inventory.TransferOrder.Create";
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
        Impl.ExecuteBifrostTask(TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure Stage(Records: JsonArray): Text
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
        ContentText: Text;
    begin
        Records.WriteTo(ContentText);
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(ContentText);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        exit(LowerCase(Format(BlobStaging.Create(InStr, 'lines.json', 'application/json', 'Transfer Create Staged Tests'), 0, 4)));
    end;

    local procedure IsStaged(StagingId: Text): Boolean
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
    begin
        exit(BlobStaging.Read(StagingId, TempBlob));
    end;

    local procedure TakeStaged(StagingId: Text; var FileName: Text) Content: JsonArray
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        ContentType: Text;
    begin
        Assert.IsTrue(BlobStaging.Take(StagingId, TempBlob, ContentType, FileName), 'the staged file can be taken');
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        Assert.IsTrue(Content.ReadFrom(InStr), 'a JSON array');
    end;

    local procedure CountOrders(): Integer
    var
        TransferHeader: Record "Transfer Header";
    begin
        TransferHeader.SetRange("Transfer-from Code", FromLocation.Code);
        exit(TransferHeader.Count());
    end;

    local procedure AssertNothingWritten(StagingId: Text)
    var
        TransferLine: Record "Transfer Line";
    begin
        TransferLine.SetRange("Item No.", Item."No.");
        Assert.AreEqual(0, CountOrders(), 'no order');
        Assert.IsTrue(TransferLine.IsEmpty(), 'no line');
        Assert.IsTrue(IsStaged(StagingId), 'the staged file is kept');
    end;

    local procedure AssertSuccess(Response: JsonObject)
    begin
        Assert.AreEqual('Success', GetText(Response, 'status'), AsText(Response).Substring(1, MinLength(AsText(Response))));
    end;

    local procedure MinLength(Value: Text): Integer
    begin
        if StrLen(Value) < 1000 then
            exit(StrLen(Value));
        exit(1000);
    end;

    local procedure AssertTotal(Response: JsonObject; Expected: Decimal)
    var
        Token: JsonToken;
    begin
        GetObject(Response, 'totals').Get('quantity', Token);
        Assert.AreEqual(Expected, Token.AsValue().AsDecimal(), 'totals.quantity');
    end;

    local procedure AssertNoFields(Response: JsonObject; FieldNames: List of [Text])
    var
        FieldName: Text;
    begin
        AssertSuccess(Response);
        foreach FieldName in FieldNames do
            Assert.IsFalse(Response.Contains(FieldName), FieldName);
    end;

    local procedure AssertNamed(Entries: JsonArray; Name: Text)
    var
        Entry: JsonToken;
    begin
        foreach Entry in Entries do
            if GetText(Entry.AsObject(), 'name') = Name then
                exit;
        Assert.Fail(Name);
    end;

    local procedure AssertProblem(Response: JsonObject; Parameter: Text; ExpectedCode: Text)
    var
        Problem: JsonObject;
    begin
        Assert.AreEqual('Error', GetText(Response, 'status'), AsText(Response));
        Assert.IsTrue(FindProblem(Response, Parameter, Problem), Parameter + ' ' + AsText(Response));
        Assert.AreEqual(ExpectedCode, GetText(Problem, 'code'), Parameter);
        Assert.AreNotEqual('', GetText(Problem, 'error'), Parameter);
        Assert.AreNotEqual('', GetText(Problem, 'nextStep'), Parameter);
    end;

    local procedure AssertRelated(Entries: JsonArray; MessageType: Text)
    var
        EntriesText: Text;
    begin
        Entries.WriteTo(EntriesText);
        Assert.IsTrue(EntriesText.Contains('"' + MessageType + '"'), EntriesText);
    end;

    // One problem is the answer itself, several are in errors.
    local procedure FindProblem(Response: JsonObject; Parameter: Text; var Problem: JsonObject): Boolean
    var
        Entry: JsonToken;
    begin
        Problem := Response;
        if not Response.Contains('errors') then
            exit(GetText(Response, 'parameter') = Parameter);
        foreach Entry in GetArray(Response, 'errors') do
            if GetText(Entry.AsObject(), 'parameter') = Parameter then begin
                Problem := Entry.AsObject();
                exit(true);
            end;
        exit(false);
    end;

    // The refusal in Icelandic is another text than in English.
    local procedure AssertTranslated(Response: JsonObject; LanguageId: Integer; var EnglishText: Text)
    var
        Entry: JsonToken;
        AnswerText: Text;
    begin
        AnswerText := GetText(Response, 'error') + GetText(Response, 'nextStep');
        if Response.Contains('errors') then
            foreach Entry in GetArray(Response, 'errors') do
                AnswerText += GetText(Entry.AsObject(), 'error') + GetText(Entry.AsObject(), 'nextStep');
        if LanguageId = 1033 then
            EnglishText := AnswerText
        else
            Assert.AreNotEqual(EnglishText, AnswerText, 'the refusal is translated');
    end;

    local procedure SupportedLanguages() Languages: List of [Integer]
    begin
        Languages.Add(1033);
        Languages.Add(1039);
    end;

    local procedure AsText(Response: JsonObject) ResponseText: Text
    begin
        Response.WriteTo(ResponseText);
    end;

    local procedure GetText(Source: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Source.Get(Name, Token) then
            if Token.IsValue() then
                exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure GetArray(Source: JsonObject; Name: Text): JsonArray
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Source.Get(Name, Token), Name);
        exit(Token.AsArray());
    end;

    local procedure GetObject(Source: JsonObject; Name: Text): JsonObject
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Source.Get(Name, Token), Name);
        exit(Token.AsObject());
    end;
}
