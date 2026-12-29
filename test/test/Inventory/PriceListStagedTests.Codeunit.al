namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.Currency;
using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Pricing.PriceList;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>
/// Tests of stagingId and output on Price.List.Set (#417). Every item, list and staged file is made by the test, and every
/// assertion filters on the list of the test.
/// </summary>
codeunit 97957 "Price List Staged Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Inventory Test Library ori";
        Inventory: Codeunit "Library - Inventory";
        PriceFeature: Codeunit "Price Feature Handler ori";
        PriceFeatureBound: Boolean;

    /// <summary>AC1 and AC4: 1,000 records are written in one call, the file is gone, and a second call is refused.</summary>
    [Test]
    procedure Staged1000_AreWrittenAndTheFileIsUsed()
    var
        Item: Record Item;
        Line: Record "Price List Line";
        Second: JsonObject;
        Records: JsonArray;
        ListCode: Code[20];
        RecordIndex: Integer;
        StagingId: Text;
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        for RecordIndex := 1 to 1000 do
            AddRecord(Records, PriceRecord(RecordIndex * 10, Item."No.", RecordIndex));
        StagingId := Stage(Records);
        AssertSuccess(CallStaged(ListCode, 'Sales', StagingId), true, 1000);
        Line.SetRange("Price List Code", ListCode);
        Assert.RecordCount(Line, 1000);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(1000, Line."Unit Price", 'The last record is written with its own price.');
        Assert.IsFalse(IsStaged(StagingId), 'The file is gone.');
        Second := CallStaged(ListCode, 'Sales', StagingId);
        AssertRefusal(Second, 'RecordNotFound', 'stagingId');
        Assert.RecordCount(Line, 1000);
    end;

    /// <summary>AC2 and AC9: one file adds a line and changes a line, and sets a variant, which the array does not offer.</summary>
    [Test]
    procedure NewAndExistingLines_AreAddedAndChanged()
    var
        Item: Record Item;
        OtherItem: Record Item;
        ItemVariant: Record "Item Variant";
        Line: Record "Price List Line";
        RecordFields: JsonObject;
        Records: JsonArray;
        ListCode: Code[20];
        FilesBefore: Integer;
    begin
        Initialize();
        Inventory.CreateItem(Item);
        Inventory.CreateItem(OtherItem);
        Inventory.CreateItemVariant(ItemVariant, Item."No.");
        ListCode := CreateList('Sales', Item."No.");
        FilesBefore := CountStagedFiles();
        RecordFields := PriceRecord(20000, Item."No.", 35);
        RecordFields.Add('VariantCode', ItemVariant.Code);
        AddRecord(Records, RecordFields);
        AddRecord(Records, PriceRecord(30000, OtherItem."No.", 45));
        AssertSuccess(CallStaged(ListCode, 'Sales', Stage(Records)), false, 2);
        Line.SetRange("Price List Code", ListCode);
        Assert.RecordCount(Line, 3);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(10, Line."Unit Price", 'A line that is not in the file is kept.');
        Line.Get(ListCode, 20000);
        Assert.AreEqual(35, Line."Unit Price", 'The existing line is changed.');
        Assert.AreEqual(ItemVariant.Code, Line."Variant Code", 'The variant is set from the record.');
        Line.Get(ListCode, 30000);
        Assert.AreEqual(OtherItem."No.", Line."Product No.", 'The new line has its product.');
        Assert.AreEqual(45, Line."Unit Price", 'The new line has its price.');
        Assert.AreEqual(FilesBefore, CountStagedFiles(), 'No staged file from this call remains, also no working copy.');
    end;

    /// <summary>AC9: a repeated product keeps every value that is not sent, exactly as on the array path.</summary>
    [Test]
    procedure RepeatedProduct_KeepsOmittedValues_AsTheArray()
    var
        Item: Record Item;
        ItemVariant: Record "Item Variant";
        Line: Record "Price List Line";
        LineRequest: JsonObject;
        RecordFields: JsonObject;
        Lines: JsonArray;
        Records: JsonArray;
        ArrayList: Code[20];
        StagedList: Code[20];
        UnitCode: Code[10];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        Inventory.CreateItemVariant(ItemVariant, Item."No.");
        UnitCode := CreateItemUnit(Item."No.");
        ArrayList := CreateList('Sales', Item."No.");
        StagedList := CreateList('Sales', Item."No.");
        FillLine(ArrayList, ItemVariant.Code, UnitCode);
        FillLine(StagedList, ItemVariant.Code, UnitCode);
        LineRequest.Add('lineNo', 10000);
        LineRequest.Add('assetType', 'Item');
        LineRequest.Add('productNo', LowerCase(Item."No."));
        LineRequest.Add('lineDiscountPercent', 5);
        Lines.Add(LineRequest);
        AssertSuccess(Call(LinesRequest(ArrayList, 'Sales', Lines), GlobalLanguage()), false, 1);
        RecordFields.Add('LineNo_', 10000);
        RecordFields.Add('AssetType', 'Item');
        RecordFields.Add('ProductNo_', LowerCase(Item."No."));
        RecordFields.Add('LineDiscount_', 5);
        AddRecord(Records, RecordFields);
        AssertSuccess(CallStaged(StagedList, 'Sales', Stage(Records)), false, 1);
        Line.Get(StagedList, 10000);
        Assert.AreEqual(UnitCode, Line."Unit of Measure Code", 'The unit is kept.');
        Assert.AreEqual(ItemVariant.Code, Line."Variant Code", 'The variant is kept.');
        Assert.AreEqual(20260201D, Line."Starting Date", 'The starting date is kept.');
        Assert.AreEqual(20261130D, Line."Ending Date", 'The ending date is kept.');
        Assert.AreEqual(10, Line."Unit Price", 'The price is kept.');
        Assert.AreEqual(5, Line."Line Discount %", 'The discount is changed.');
        AssertSameLine(ArrayList, StagedList);
    end;

    /// <summary>AC9: a changed product on an existing line and a new line with every array field give the line of the array path.</summary>
    [Test]
    procedure ChangedProductAndNewLine_EqualTheArray()
    var
        Item: Record Item;
        OtherItem: Record Item;
        Line: Record "Price List Line";
        LineRequest: JsonObject;
        RecordFields: JsonObject;
        Lines: JsonArray;
        Records: JsonArray;
        ArrayList: Code[20];
        StagedList: Code[20];
        UnitCode: Code[10];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        Inventory.CreateItem(OtherItem);
        UnitCode := CreateItemUnit(OtherItem."No.");
        ArrayList := CreateList('Purchase', Item."No.");
        StagedList := CreateList('Purchase', Item."No.");
        LineRequest.Add('lineNo', 10000);
        LineRequest.Add('productNo', OtherItem."No.");
        Lines.Add(LineRequest);
        Clear(LineRequest);
        LineRequest.Add('lineNo', 40000);
        LineRequest.Add('assetType', 'Item');
        LineRequest.Add('productNo', OtherItem."No.");
        LineRequest.Add('unitOfMeasureCode', UnitCode);
        LineRequest.Add('minimumQuantity', 3);
        LineRequest.Add('unitPrice', 12.5);
        LineRequest.Add('lineDiscountPercent', 7);
        LineRequest.Add('startingDate', '2026-03-01');
        LineRequest.Add('endingDate', '2026-10-31');
        Lines.Add(LineRequest);
        AssertSuccess(Call(LinesRequest(ArrayList, 'Purchase', Lines), GlobalLanguage()), false, 2);
        RecordFields.Add('LineNo_', 10000);
        RecordFields.Add('ProductNo_', OtherItem."No.");
        AddRecord(Records, RecordFields);
        Clear(RecordFields);
        // Another order than the one Business Central needs.
        RecordFields.Add('LineDiscount_', 7);
        RecordFields.Add('DirectUnitCost', 12.5);
        RecordFields.Add('EndingDate', '2026-10-31');
        RecordFields.Add('StartingDate', '2026-03-01');
        RecordFields.Add('MinimumQuantity', 3);
        RecordFields.Add('UnitofMeasureCode', UnitCode);
        RecordFields.Add('ProductNo_', OtherItem."No.");
        RecordFields.Add('AssetType', 'Item');
        RecordFields.Add('LineNo_', 40000);
        AddRecord(Records, RecordFields);
        AssertSuccess(CallStaged(StagedList, 'Purchase', Stage(Records)), false, 2);
        Line.Get(StagedList, 40000);
        Assert.AreEqual(12.5, Line."Direct Unit Cost", 'The cost is written.');
        Assert.AreEqual(UnitCode, Line."Unit of Measure Code", 'The unit is written after the product.');
        AssertSameLine(ArrayList, StagedList);
    end;

    /// <summary>The product of an existing line is not looked up again when it does not change.</summary>
    [Test]
    procedure UnchangedProductThatNoLongerExists_IsAccepted()
    var
        Item: Record Item;
        Line: Record "Price List Line";
        Records: JsonArray;
        ListCode: Code[20];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := CreateList('Sales', Item."No.");
        Item.Delete(false);
        AddRecord(Records, PriceRecord(10000, Item."No.", 15));
        AssertSuccess(CallStaged(ListCode, 'Sales', Stage(Records)), false, 1);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(15, Line."Unit Price", 'The price is changed.');
    end;

    /// <summary>A changed amount type clears the value that it excludes, as on the page.</summary>
    [Test]
    procedure ChangedAmountType_ClearsTheExcludedValue()
    var
        Item: Record Item;
        Line: Record "Price List Line";
        RecordFields: JsonObject;
        Records: JsonArray;
        ListCode: Code[20];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := CreateList('Sales', Item."No.");
        RecordFields.Add('LineNo_', 10000);
        RecordFields.Add('ProductNo_', Item."No.");
        RecordFields.Add('LineDiscount_', 12);
        RecordFields.Add('AmountType', 'Discount');
        AddRecord(Records, RecordFields);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(10, Line."Unit Price", 'The line has a price before the call.');
        AssertSuccess(CallStaged(ListCode, 'Sales', Stage(Records)), false, 1);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Line."Amount Type"::Discount, Line."Amount Type", 'The amount type is changed.');
        Assert.AreEqual(0, Line."Unit Price", 'A discount line has no price.');
        Assert.AreEqual(12, Line."Line Discount %", 'The discount is written.');
        // Back to Price: the discount is cleared, and a sent switch wins over the value of the list.
        Clear(Records);
        RecordFields.Remove('LineDiscount_');
        RecordFields.Replace('AmountType', 'Price');
        RecordFields.Add('AllowLineDisc_', false);
        RecordFields.Add('UnitPrice', 8);
        AddRecord(Records, RecordFields);
        AssertSuccess(CallStaged(ListCode, 'Sales', Stage(Records)), false, 1);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(0, Line."Line Discount %", 'A price line has no discount.');
        Assert.AreEqual(8, Line."Unit Price", 'The price is written.');
        Assert.IsFalse(Line."Allow Line Disc.", 'The sent switch is kept.');
    end;

    /// <summary>AC3: every problem of every record is answered together and named; nothing is written and the file is kept.</summary>
    [Test]
    procedure BadRecords_AreAllNamedAndNothingIsWritten()
    var
        Item: Record Item;
        Response: JsonObject;
        RecordFields: JsonObject;
        Records: JsonArray;
        ListCode: Code[20];
        Before: Text;
        StagingId: Text;
        UnknownNo: Code[20];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := CreateList('Sales', Item."No.");
        UnknownNo := NewCode();
        AddRecord(Records, PriceRecord(10000, Item."No.", 99)); // 1: correct
        RecordFields.Add('UnitPrice', 1);
        AddRecord(Records, RecordFields); // 2: no line number and no product
        AddRecord(Records, PriceRecord(10000, Item."No.", 98)); // 3: the line number of record 1
        AddRecord(Records, PriceRecord(0, Item."No.", 1)); // 4
        AddRecord(Records, PriceRecord(50000, UnknownNo, 1)); // 5
        AddRecord(Records, PriceRecord(60000, ' ', -1)); // 6
        RecordFields := PriceRecord(70000, Item."No.", 1);
        RecordFields.Add('AssetType', ' ');
        RecordFields.Add('LineDiscount_', 101);
        RecordFields.Add('MinimumQuantity', -2);
        AddRecord(Records, RecordFields); // 7
        RecordFields := PriceRecord(80000, Item."No.", 1);
        RecordFields.Add('NoSuchField', 1);
        AddRecord(Records, RecordFields); // 8
        Before := Snapshot(ListCode);
        StagingId := Stage(Records);
        Response := CallStaged(ListCode, 'Sales', StagingId);
        Assert.AreEqual('InvalidLine', TextField(Response, 'code'), AsText(Response));
        AssertProblem(Response, 'stagingId[2].fields.LineNo_', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[2].fields.ProductNo_', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[3].fields.LineNo_', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[4].fields.LineNo_', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[5].fields.ProductNo_', 'RecordNotFound');
        AssertProblem(Response, 'stagingId[6].fields.ProductNo_', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[6].fields.UnitPrice', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[7].fields.AssetType', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[7].fields.LineDiscount_', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[7].fields.MinimumQuantity', 'InvalidParameter');
        AssertProblem(Response, 'stagingId[8].fields.NoSuchField', 'InvalidParameter');
        Assert.AreEqual(11, ProblemCount(Response), AsText(Response));
        Assert.AreEqual(Before, Snapshot(ListCode), 'Nothing is written.');
        Assert.IsTrue(IsStaged(StagingId), 'The file is kept.');
    end;

    /// <summary>One bad record alone is the answer, on a new list that is then not created, in English and Icelandic.</summary>
    [Test]
    procedure OneBadRecord_IsTheAnswerInBothLanguages()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        English: JsonObject;
        Icelandic: JsonObject;
        Records: JsonArray;
        ListCode: Code[20];
        StagingId: Text;
        UnknownNo: Code[20];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        UnknownNo := NewCode();
        AddRecord(Records, PriceRecord(10000, Item."No.", 1));
        AddRecord(Records, PriceRecord(20000, UnknownNo, 1));
        StagingId := Stage(Records);
        English := Call(StagedRequest(ListCode, 'Sales', StagingId, ''), 1033);
        Icelandic := Call(StagedRequest(ListCode, 'Sales', StagingId, ''), 1039);
        AssertRefusal(English, 'RecordNotFound', 'stagingId[2].fields.ProductNo_');
        AssertRefusal(Icelandic, 'RecordNotFound', 'stagingId[2].fields.ProductNo_');
        Assert.AreEqual(UnknownNo, TextField(English, 'received'), AsText(English));
        Assert.AreNotEqual(TextField(English, 'error'), TextField(Icelandic, 'error'), 'The error is translated.');
        Assert.AreNotEqual(TextField(English, 'nextStep'), TextField(Icelandic, 'nextStep'), 'The next step is translated.');
        Assert.IsFalse(Header.Get(ListCode), 'The list is not created.');
        Assert.IsTrue(IsStaged(StagingId), 'The file is kept.');
    end;

    /// <summary>A value that its field cannot hold gives one problem, not two.</summary>
    [Test]
    procedure UnreadableValue_GivesOneProblem()
    var
        Item: Record Item;
        RecordFields: JsonObject;
        NullValue: JsonValue;
    begin
        Initialize();
        Inventory.CreateItem(Item);
        NullValue.SetValueToNull();
        RecordFields := PriceRecord(10000, Item."No.", 1);
        RecordFields.Replace('LineNo_', 'x');
        AssertOneProblem(RecordFields, 'LineNo_');
        RecordFields.Replace('LineNo_', 1.5);
        AssertOneProblem(RecordFields, 'LineNo_');
        RecordFields.Replace('LineNo_', NullValue);
        AssertOneProblem(RecordFields, 'LineNo_');
        RecordFields := PriceRecord(10000, Item."No.", 1);
        RecordFields.Replace('ProductNo_', NullValue);
        AssertOneProblem(RecordFields, 'ProductNo_');
        RecordFields.Replace('ProductNo_', 'A2345678901234567890X');
        AssertOneProblem(RecordFields, 'ProductNo_');
        RecordFields := PriceRecord(10000, Item."No.", 1);
        RecordFields.Add('AssetType', 'NoSuchType');
        AssertOneProblem(RecordFields, 'AssetType');
        RecordFields.Replace('AssetType', 10);
        AssertOneProblem(RecordFields, 'AssetType');
        RecordFields := PriceRecord(10000, Item."No.", 1);
        RecordFields.Replace('UnitPrice', 'x');
        AssertOneProblem(RecordFields, 'UnitPrice');
    end;

    /// <summary>Scope 4 and ruling 3: a record may not send a field of the list, a second name, or the price field of the other price type.</summary>
    [Test]
    procedure RefusedFields_AreNamed()
    var
        StagedInput: Codeunit "Price List Staged ori";
        FieldName: Text;
    begin
        Initialize();
        AssertFieldRefused('Sales', 'PriceListCode', 'X');
        foreach FieldName in StagedInput.GetHeaderFieldNames() do
            AssertFieldRefused('Sales', FieldName, SampleValue(FieldName));
        foreach FieldName in StagedInput.GetSecondNames().Keys() do
            AssertFieldRefused('Sales', FieldName, SampleValue(FieldName));
        AssertFieldRefused('Sales', 'DirectUnitCost', '1');
        AssertFieldRefused('Sales', 'UnitCost', '1');
        AssertFieldRefused('Purchase', 'UnitPrice', '1');
    end;

    /// <summary>AC5: stagingId with lines is refused, and so is a request with neither.</summary>
    [Test]
    procedure BothOrNeither_AreRefused()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Request: JsonObject;
        Response: JsonObject;
        Lines: JsonArray;
        Records: JsonArray;
        ListCode: Code[20];
        StagingId: Text;
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        AddRecord(Records, PriceRecord(10000, Item."No.", 1));
        StagingId := Stage(Records);
        Request := StagedRequest(ListCode, 'Sales', StagingId, '');
        Request.Add('lines', Lines);
        AssertRefusal(Call(Request, GlobalLanguage()), 'InvalidParameter', 'stagingId');
        Assert.IsTrue(IsStaged(StagingId), 'The file is kept.');
        Request.Remove('stagingId');
        Request.Remove('lines');
        Response := Call(Request, GlobalLanguage());
        AssertRefusal(Response, 'InvalidParameter', 'lines');
        Assert.IsTrue(TextField(Response, 'nextStep').Contains('stagingId'), 'The next step names both ways.');
        Assert.IsFalse(Header.Get(ListCode), 'The list is not created.');
    end;

    /// <summary>A refusal about the list keeps its code and parameter, and the file is kept.</summary>
    [Test]
    procedure ListRefusals_AreTheSameAsForTheArray()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Records: JsonArray;
        ListCode: Code[20];
        StagingId: Text;
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := CreateList('Sales', Item."No.");
        AddRecord(Records, PriceRecord(10000, Item."No.", 1));
        StagingId := Stage(Records);
        AssertRefusal(CallStaged(ListCode, 'Purchase', StagingId), 'InvalidParameter', 'priceType (existing list)');
        Header.Get(ListCode);
        Header.Status := Header.Status::Active;
        Header.Modify(false);
        AssertRefusal(CallStaged(ListCode, 'Sales', StagingId), 'PreconditionFailed', 'code');
        PriceFeature.SetEnabled(false);
        Assert.AreEqual('PreconditionFailed', TextField(CallStaged(ListCode, 'Sales', StagingId), 'code'), 'The feature is off.');
        Assert.IsTrue(IsStaged(StagingId), 'The file is kept.');
    end;

    /// <summary>Output staged stores one entry for each written line, for a staged file and for lines; without it nothing is added.</summary>
    [Test]
    procedure OutputStaged_StoresTheWrittenLines()
    var
        Item: Record Item;
        Request: JsonObject;
        Response: JsonObject;
        LineRequest: JsonObject;
        Lines: JsonArray;
        Records: JsonArray;
        ListCode: Code[20];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := CreateList('Sales', Item."No.");
        AddRecord(Records, PriceRecord(30000, Item."No.", 1));
        AddRecord(Records, PriceRecord(10000, Item."No.", 2));
        Response := Call(StagedRequest(ListCode, 'Sales', Stage(Records), 'staged'), GlobalLanguage());
        AssertSuccess(Response, false, 2);
        Assert.AreEqual('[{"lineNo":30000,"created":true},{"lineNo":10000,"created":false}]', TakeOutput(Response), 'The lines in the order of the file.');
        LineRequest.Add('lineNo', 40000);
        LineRequest.Add('productNo', Item."No.");
        Lines.Add(LineRequest);
        Request := LinesRequest(ListCode, 'Sales', Lines);
        Request.Add('output', 'staged');
        Response := Call(Request, GlobalLanguage());
        AssertSuccess(Response, false, 1);
        Assert.AreEqual('[{"lineNo":40000,"created":true}]', TakeOutput(Response), 'The lines of the array.');
        Request.Replace('output', 'inline');
        Response := Call(Request, GlobalLanguage());
        AssertSuccess(Response, false, 1);
        Assert.IsFalse(Response.Contains('staged') or Response.Contains('stagingId'), AsText(Response));
        Assert.AreEqual(6, Response.Keys().Count(), 'The answer of the array path has no new property.');
        Request.Replace('output', 'other');
        AssertRefusal(Call(Request, GlobalLanguage()), 'InvalidParameter', 'output');
    end;

    /// <summary>AC3: an error of Business Central in a late record rolls everything back, names the record and the field, and keeps the file.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure LateNativeError_RollsBackAndNamesRecordAndField()
    begin
        AssertNativeErrorRollsBack(40000, 'UnitofMeasureCode', 'NOSUCHUNIT', false);
    end;

    /// <summary>Business Central checks the currency of a line against a list that does not allow other defaults.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure NewLineWithOtherCurrencyThanTheList_IsRefused()
    begin
        AssertNativeErrorRollsBack(40000, 'CurrencyCode', 'XQ417', true);
    end;

    /// <summary>The same check for a line that exists.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure ExistingLineWithOtherCurrencyThanTheList_IsRefused()
    begin
        AssertNativeErrorRollsBack(20000, 'CurrencyCode', 'XQ417', true);
    end;

    /// <summary>AC6: without write on Price List Header both paths give the same refusal, and the file is kept.</summary>
    [Test]
    procedure NoHeaderWrite_BothPathsAreRefused()
    begin
        AssertPermissionRefused('Inv Ref2 Price', false, true);
    end;

    /// <summary>AC6: without write on Price List Line both paths give the same refusal, and the file is kept.</summary>
    [Test]
    procedure NoLineWrite_BothPathsAreRefused()
    begin
        AssertPermissionRefused('Inv Stg No Price Ln', true, false);
    end;

    /// <summary>A caller with rights to the price lists only, and none of their own to the staged files, can use a staged file.</summary>
    [Test]
    procedure RestrictedCaller_WritesFromAStagedFile()
    var
        Item: Record Item;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
        Records: JsonArray;
        ListCode: Code[20];
        MayWriteItem: Boolean;
    begin
        LowerPermissions.SetOutsideO365Scope();
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := CreateList('Sales', Item."No.");
        AddRecord(Records, PriceRecord(10000, Item."No.", 7));
        AddRecord(Records, PriceRecord(30000, Item."No.", 8));
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Price Prod User');
        LowerPermissions.AddPermissionSet('Inv Feature Status');
        MayWriteItem := Item.WritePermission();
        Response := CallStaged(ListCode, 'Sales', Stage(Records));
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsFalse(MayWriteItem, 'The caller only reads items.');
        AssertSuccess(Response, false, 2);
    end;

    /// <summary>AC8: the help documents the parameters, the answer, the refusals and the refused fields.</summary>
    [Test]
    procedure Help_DocumentsStagedInput()
    var
        StagedInput: Codeunit "Price List Staged ori";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Parameter: JsonObject;
        Token: JsonToken;
        FieldName: Text;
        Description: Text;
        Examples: Text;
        Errors: Text;
    begin
        Initialize();
        Assert.IsTrue(ContractMgt.GetContract("Message Type ori"::"Price.List.Set", Contract), 'The contract.');
        Contract.Get('parameters', Token);
        Parameter := FindNamed(Token.AsArray(), 'lines');
        Parameter.Get('required', Token);
        Assert.IsFalse(Token.AsValue().AsBoolean(), 'lines is not required.');
        Contract.Get('parameters', Token);
        Assert.IsTrue(TextField(FindNamed(Token.AsArray(), 'output'), 'description').Contains('price-list-lines.json'), 'The output of this type.');
        Description := TextField(FindNamed(Token.AsArray(), 'stagingId'), 'description');
        Assert.IsTrue(Description.Contains('LineNo_'), Description);
        foreach FieldName in StagedInput.GetHeaderFieldNames() do
            Assert.IsTrue(Description.Contains(FieldName), FieldName);
        foreach FieldName in StagedInput.GetSecondNames().Keys() do
            Assert.IsTrue(Description.Contains(FieldName), FieldName);
        Contract.SelectToken('response.fields', Token);
        FindNamed(Token.AsArray(), 'staged');
        FindNamed(Token.AsArray(), 'stagingId');
        Contract.Get('errors', Token);
        Token.WriteTo(Errors);
        Assert.IsTrue(Errors.Contains('stagingId[n].fields.'), Errors);
        Contract.Get('examples', Token);
        Token.WriteTo(Examples);
        Assert.IsTrue(Examples.Contains('stagingId'), Examples);
        Assert.IsTrue(TextField(Contract, 'notes').Contains('does not reset the line'), TextField(Contract, 'notes'));
    end;

    local procedure AssertNativeErrorRollsBack(LineNo: Integer; FieldName: Text; Value: Text; FixedDefaults: Boolean)
    var
        Header: Record "Price List Header";
        Item: Record Item;
        Line: Record "Price List Line";
        Setup: Record "Inventory Setup ori";
        Currency: Record Currency;
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        RecordFields: JsonObject;
        Response: JsonObject;
        Records: JsonArray;
        ListCode: Code[20];
        FilesAfter: Integer;
        FilesBefore: Integer;
        FileKept: Boolean;
        OriginalDomain: Boolean;
        After: Text;
        Before: Text;
        StagingId: Text;
    begin
        // Explicit commits: the fixture is removed and the switch restored before the assertions.
        Setup.InsertIfNotExists();
        OriginalDomain := Setup."Item Price";
        Initialize();
        Item.Init();
        Item."No." := NewCode();
        Item.Description := 'Staged price list rollback';
        Item.Insert(true);
        Currency.Init();
        Currency.Code := 'XQ417';
        Currency.Insert(false);
        ListCode := CreateList('Sales', Item."No.");
        Header.Get(ListCode);
        Header."Allow Updating Defaults" := not FixedDefaults;
        Header.Modify(false);
        AddRecord(Records, PriceRecord(10000, Item."No.", 77));
        AddRecord(Records, PriceRecord(30000, Item."No.", 78));
        RecordFields := PriceRecord(LineNo, Item."No.", 79);
        RecordFields.Add(FieldName, Value);
        AddRecord(Records, RecordFields);
        StagingId := Stage(Records);
        Commit();
        Before := Snapshot(ListCode);
        FilesBefore := CountStagedFiles();
        Response := CallRefusedByBusinessCentral(StagedRequest(ListCode, 'Sales', StagingId, ''));
        After := Snapshot(ListCode);
        FilesAfter := CountStagedFiles();
        FileKept := BlobStaging.Take(StagingId, TempBlob);
        Line.SetRange("Price List Code", ListCode);
        Line.DeleteAll(true);
        if Header.Get(ListCode) then
            Header.Delete(true);
        Item.Delete(true);
        Currency.Delete(false);
        Setup.Get('');
        Setup."Item Price" := OriginalDomain;
        Setup.Modify(true);
        Commit();
        Assert.AreEqual('Error', TextField(Response, 'status'), AsText(Response));
        Assert.AreEqual('BusinessCentralError', TextField(Response, 'code'), AsText(Response));
        Assert.AreEqual('stagingId[3].fields.' + FieldName, TextField(Response, 'parameter'), AsText(Response));
        AssertSameText(Before, After);
        Assert.IsTrue(FileKept, 'The file is kept.');
        Assert.AreEqual(FilesBefore, FilesAfter, 'No working copy remains.');
    end;

    local procedure AssertPermissionRefused(PermissionSetId: Code[20]; HeaderWrite: Boolean; LineWrite: Boolean)
    var
        Header: Record "Price List Header";
        Item: Record Item;
        Line: Record "Price List Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ArrayResponse: JsonObject;
        StagedResponse: JsonObject;
        Lines: JsonArray;
        Records: JsonArray;
        ListCode: Code[20];
        MayWriteHeader: Boolean;
        MayWriteLine: Boolean;
        StagingId: Text;
    begin
        LowerPermissions.SetOutsideO365Scope();
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        Lines.ReadFrom('[{"lineNo":10000,"productNo":"' + Item."No." + '"}]');
        AddRecord(Records, PriceRecord(10000, Item."No.", 1));
        StagingId := Stage(Records);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet(PermissionSetId);
        MayWriteHeader := Header.WritePermission();
        MayWriteLine := Line.WritePermission();
        ArrayResponse := Execute(LinesRequest(ListCode, 'Sales', Lines));
        StagedResponse := Execute(StagedRequest(ListCode, 'Sales', StagingId, ''));
        LowerPermissions.SetOutsideO365Scope();
        Assert.AreEqual(HeaderWrite, MayWriteHeader, 'Write on Price List Header.');
        Assert.AreEqual(LineWrite, MayWriteLine, 'Write on Price List Line.');
        Assert.AreEqual('PermissionDenied', TextField(ArrayResponse, 'code'), AsText(ArrayResponse));
        Assert.AreEqual(AsText(ArrayResponse), AsText(StagedResponse), 'Both paths give the same answer.');
        Assert.IsFalse(Header.Get(ListCode), 'The list is not created.');
        Assert.IsTrue(IsStaged(StagingId), 'The file is kept.');
    end;

    local procedure AssertFieldRefused(PriceType: Text; FieldName: Text; Value: Text)
    var
        Header: Record "Price List Header";
        RecordFields: JsonObject;
        Response: JsonObject;
        Records: JsonArray;
        ListCode: Code[20];
    begin
        ListCode := NewCode();
        RecordFields.Add('LineNo_', 10000);
        RecordFields.Add('ProductNo_', AnyItemNo());
        RecordFields.Add(FieldName, Value);
        AddRecord(Records, RecordFields);
        Response := CallStaged(ListCode, PriceType, Stage(Records));
        AssertRefusal(Response, 'InvalidParameter', 'stagingId[1].fields.' + FieldName);
        Assert.IsFalse(Header.Get(ListCode), FieldName);
    end;

    local procedure AssertOneProblem(RecordFields: JsonObject; FieldName: Text)
    var
        Response: JsonObject;
        Records: JsonArray;
    begin
        AddRecord(Records, RecordFields);
        Response := CallStaged(NewCode(), 'Sales', Stage(Records));
        Assert.AreEqual('Error', TextField(Response, 'status'), AsText(Response));
        Assert.IsFalse(Response.Contains('errors'), AsText(Response));
        Assert.AreEqual('stagingId[1].fields.' + FieldName, TextField(Response, 'parameter'), AsText(Response));
    end;

    local procedure AnyItemNo(): Code[20]
    var
        Item: Record Item;
    begin
        Item.FindFirst();
        exit(Item."No.");
    end;

    local procedure SampleValue(FieldName: Text): Text
    begin
        case FieldName of
            'PriceType':
                exit('Purchase');
            'SourceGroup':
                exit('Vendor');
            'SourceType':
                exit('Customer');
            'SourceID', 'AssetID':
                exit(Format(CreateGuid(), 0, 4));
            'Status':
                exit('Active');
        end;
        exit('X');
    end;

    local procedure Initialize()
    begin
        Library.Initialize();
        Library.EnableItemPrice();
        // The feature is one way, so the tests never turn it on. One binding answers for it in the whole codeunit.
        if not PriceFeatureBound then
            PriceFeatureBound := BindSubscription(PriceFeature);
        PriceFeature.SetEnabled(true);
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('PS' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
    end;

    /// <summary>A Draft list with the lines 10000 and 20000 for the item, both with price 10.</summary>
    local procedure CreateList(PriceType: Text; ItemNo: Code[20]) ListCode: Code[20]
    var
        Lines: JsonArray;
    begin
        ListCode := NewCode();
        Lines.ReadFrom('[{"lineNo":10000,"productNo":"' + ItemNo + '","unitPrice":10},{"lineNo":20000,"productNo":"' + ItemNo + '","unitPrice":10,"minimumQuantity":5}]');
        AssertSuccess(Call(LinesRequest(ListCode, PriceType, Lines), GlobalLanguage()), true, 2);
    end;

    local procedure CreateItemUnit(ItemNo: Code[20]): Code[10]
    var
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        UnitOfMeasure: Record "Unit of Measure";
    begin
        Inventory.CreateUnitOfMeasureCode(UnitOfMeasure);
        Inventory.CreateItemUnitOfMeasure(ItemUnitOfMeasure, ItemNo, UnitOfMeasure.Code, 10);
        exit(UnitOfMeasure.Code);
    end;

    local procedure FillLine(ListCode: Code[20]; VariantCode: Code[10]; UnitCode: Code[10])
    var
        Line: Record "Price List Line";
    begin
        Line.Get(ListCode, 10000);
        Line.Validate("Variant Code", VariantCode);
        Line.Validate("Unit of Measure Code", UnitCode);
        Line.Validate("Ending Date", 20261130D);
        Line.Validate("Starting Date", 20260201D);
        Line.Modify(true);
    end;

    local procedure PriceRecord(LineNo: Integer; ProductNo: Text; Price: Decimal) RecordFields: JsonObject
    begin
        RecordFields.Add('LineNo_', LineNo);
        RecordFields.Add('ProductNo_', ProductNo);
        RecordFields.Add('UnitPrice', Price);
    end;

    local procedure AddRecord(var Records: JsonArray; RecordFields: JsonObject)
    var
        RecordJson: JsonObject;
    begin
        RecordJson.Add('fields', RecordFields.Clone().AsObject());
        Records.Add(RecordJson);
    end;

    local procedure LinesRequest(ListCode: Code[20]; PriceType: Text; Lines: JsonArray) Request: JsonObject
    begin
        Request.Add('code', ListCode);
        Request.Add('priceType', PriceType);
        Request.Add('lines', Lines);
    end;

    local procedure StagedRequest(ListCode: Code[20]; PriceType: Text; StagingId: Text; Output: Text) Request: JsonObject
    begin
        Request.Add('code', ListCode);
        Request.Add('priceType', PriceType);
        Request.Add('stagingId', StagingId);
        if Output <> '' then
            Request.Add('output', Output);
    end;

    local procedure CallStaged(ListCode: Code[20]; PriceType: Text; StagingId: Text): JsonObject
    begin
        exit(Call(StagedRequest(ListCode, PriceType, StagingId, ''), GlobalLanguage()));
    end;

    local procedure Call(Request: JsonObject; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseStream: InStream;
        RequestText: Text;
        ResponseText: Text;
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseType: Text[100];
        ResponseTime: Duration;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Price.List.Set", "Message Version ori"::"1.0", '', '', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseBlob, ResponseType, ResponseTime, true);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    // Sends a request that Business Central refuses during the write, and returns the answer a real caller gets. The dispatcher
    // stores and commits the message and then lets the error through. The stored message is then processed as the API and the
    // task scheduler do it: Message Task ori, and Message Error ori after an error. Both are internal to Foundation.
    local procedure CallRefusedByBusinessCentral(Request: JsonObject) Response: JsonObject
    var
        TempBlob: Codeunit "Temp Blob";
        MessageRef: RecordRef;
        ResponseInStream: InStream;
        MessageVariant: Variant;
        SavedLanguage: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        asserterror Library.ExecuteType("Message Type ori"::"Price.List.Set", '', Request, false);
        MessageRef.Open(10077897); // Message ori
        MessageRef.SetView('SORTING(SystemCreatedAt) ORDER(Descending)');
        MessageRef.FindFirst();
        MessageVariant := MessageRef;
        Assert.IsFalse(Codeunit.Run(10078251, MessageVariant), 'The write is refused.'); // Message Task ori
        Codeunit.Run(10078249, MessageVariant); // Message Error ori
        // Foundation processes the message in its own language.
        GlobalLanguage(SavedLanguage);
        MessageRef.Find();
        TempBlob.FromRecordRef(MessageRef, 9); // Response Data
        TempBlob.CreateInStream(ResponseInStream, TextEncoding::UTF8);
        Assert.IsTrue(Response.ReadFrom(ResponseInStream), 'The answer is JSON.');
    end;

    // Runs the type itself: the dispatcher does not offer it to a caller without the right.
    local procedure Execute(Request: JsonObject): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Interface "Msg Interface ori";
    begin
        Impl := "Message Type ori"::"Price.List.Set";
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
        RecordInStream: InStream;
        RecordOutStream: OutStream;
    begin
        TempBlob.CreateOutStream(RecordOutStream, TextEncoding::UTF8);
        Records.WriteTo(RecordOutStream);
        TempBlob.CreateInStream(RecordInStream, TextEncoding::UTF8);
        exit(LowerCase(Format(BlobStaging.Create(RecordInStream, 'lines.json', 'application/json', 'Price List Staged Tests'), 0, 4)));
    end;

    local procedure IsStaged(StagingId: Text): Boolean
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
    begin
        exit(BlobStaging.Read(StagingId, TempBlob));
    end;

    local procedure TakeOutput(Response: JsonObject) Content: Text
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        ContentInStream: InStream;
        ContentType: Text;
        FileName: Text;
    begin
        Assert.IsTrue(BlobStaging.Take(TextField(Response, 'stagingId'), TempBlob, ContentType, FileName), 'The new file exists.');
        Assert.AreEqual('price-list-lines.json', FileName, 'The name of the new file.');
        TempBlob.CreateInStream(ContentInStream, TextEncoding::UTF8);
        ContentInStream.Read(Content);
    end;

    local procedure CountStagedFiles(): Integer
    var
        StagingRef: RecordRef;
    begin
        StagingRef.Open(10078382); // Blob Staging ori, internal to Foundation
        StagingRef.Field(StagingRef.SystemCreatedByNo()).SetRange(UserSecurityId());
        exit(StagingRef.Count());
    end;

    /// <summary>All stored values of a list and its lines, and when they were changed.</summary>
    local procedure Snapshot(ListCode: Code[20]) Result: Text
    var
        Header: Record "Price List Header";
        Line: Record "Price List Line";
    begin
        if Header.Get(ListCode) then
            Result := Format(Header) + Format(Header.SystemModifiedAt, 0, 9);
        Line.SetRange("Price List Code", ListCode);
        if Line.FindSet() then
            repeat
                Result += '|' + Format(Line) + Format(Line.SystemModifiedAt, 0, 9);
            until Line.Next() = 0;
    end;

    /// <summary>Fails with the text around the first difference.</summary>
    local procedure AssertSameText(Expected: Text; Actual: Text)
    var
        Position: Integer;
    begin
        if Expected = Actual then
            exit;
        Position := 1;
        while (Position < StrLen(Expected)) and (CopyStr(Expected, 1, Position) = CopyStr(Actual, 1, Position)) do
            Position += 1;
        if Position > 40 then
            Position -= 40
        else
            Position := 1;
        Assert.AreEqual(CopyStr(Expected, Position, 90), CopyStr(Actual, Position, 90), 'The list and its lines are as before.');
        Assert.Fail('The list and its lines are not as before.');
    end;

    /// <summary>Compares every line of two lists, field by field, without the list code and the system fields.</summary>
    local procedure AssertSameLine(ExpectedList: Code[20]; ActualList: Code[20])
    var
        ActualLine: Record "Price List Line";
        ExpectedLine: Record "Price List Line";
        ActualRef: RecordRef;
        ExpectedRef: RecordRef;
        FieldIndex: Integer;
    begin
        ExpectedLine.SetRange("Price List Code", ExpectedList);
        ActualLine.SetRange("Price List Code", ActualList);
        Assert.AreEqual(ExpectedLine.Count(), ActualLine.Count(), 'The number of lines.');
        ExpectedLine.FindSet();
        repeat
            ActualLine.Get(ActualList, ExpectedLine."Line No.");
            ExpectedRef.GetTable(ExpectedLine);
            ActualRef.GetTable(ActualLine);
            for FieldIndex := 1 to ExpectedRef.FieldCount() do
                if (ExpectedRef.FieldIndex(FieldIndex).Number() <> ExpectedLine.FieldNo("Price List Code")) and (ExpectedRef.FieldIndex(FieldIndex).Number() < 2000000000) then
                    Assert.AreEqual(Format(ExpectedRef.FieldIndex(FieldIndex).Value()), Format(ActualRef.FieldIndex(FieldIndex).Value()), ExpectedRef.FieldIndex(FieldIndex).Name());
        until ExpectedLine.Next() = 0;
    end;

    local procedure AssertSuccess(Response: JsonObject; Created: Boolean; LinesWritten: Integer)
    begin
        Assert.AreEqual('Success', TextField(Response, 'status'), AsText(Response));
        Assert.AreEqual(Format(LinesWritten, 0, 9), TextField(Response, 'linesWritten'), AsText(Response));
        Assert.AreEqual(Format(Created, 0, 9), TextField(Response, 'created').ToLower(), AsText(Response));
        Library.AssertResponseContract("Message Type ori"::"Price.List.Set", Response);
    end;

    local procedure AssertRefusal(Response: JsonObject; ExpectedCode: Text; Parameter: Text)
    begin
        Assert.AreEqual('Error', TextField(Response, 'status'), AsText(Response));
        Assert.AreEqual(ExpectedCode, TextField(Response, 'code'), AsText(Response));
        Assert.AreEqual(Parameter, TextField(Response, 'parameter'), AsText(Response));
        Assert.AreNotEqual('', TextField(Response, 'nextStep'), AsText(Response));
    end;

    local procedure AssertProblem(Response: JsonObject; Parameter: Text; ExpectedCode: Text)
    var
        Entry: JsonToken;
        Errors: JsonToken;
    begin
        Assert.IsTrue(Response.Get('errors', Errors), AsText(Response));
        foreach Entry in Errors.AsArray() do
            if TextField(Entry.AsObject(), 'parameter') = Parameter then begin
                Assert.AreEqual(ExpectedCode, TextField(Entry.AsObject(), 'code'), AsText(Entry.AsObject()));
                Assert.AreNotEqual('', TextField(Entry.AsObject(), 'nextStep'), AsText(Entry.AsObject()));
                exit;
            end;
        Assert.Fail(Parameter + ' is not in ' + AsText(Response));
    end;

    local procedure ProblemCount(Response: JsonObject): Integer
    var
        Errors: JsonToken;
    begin
        Response.Get('errors', Errors);
        exit(Errors.AsArray().Count());
    end;

    local procedure FindNamed(Entries: JsonArray; Name: Text): JsonObject
    var
        Entry: JsonToken;
    begin
        foreach Entry in Entries do
            if TextField(Entry.AsObject(), 'name') = Name then
                exit(Entry.AsObject());
        Assert.Fail(Name + ' is not in the help.');
    end;

    local procedure TextField(Source: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Source.Get(Name, Token), Name + ' is not in ' + AsText(Source));
        exit(Token.AsValue().AsText());
    end;

    local procedure AsText(Source: JsonObject) SourceText: Text
    begin
        Source.WriteTo(SourceText);
    end;
}
