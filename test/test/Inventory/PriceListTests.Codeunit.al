namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Pricing.PriceList;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issue 135: native sales/purchase prices, verified activation, guardrails and bilingual contracts.</summary>
codeunit 96987 "Price List Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Inventory Test Library ori";
        Inventory: Codeunit "Library - Inventory";
        PriceFeature: Codeunit "Price Feature Handler ori";
        PriceFeatureBound: Boolean;

    /// <summary>AC01: Sales Price And Dates Are Stored Natively.</summary>
    [Test]
    procedure Scenario_AC01_SalesPriceAndDates_AreStoredNatively()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        Request: JsonObject;
        Response: JsonObject;
        LineJson: JsonObject;
        Lines: JsonArray;
        ListCode: Code[20];
    begin
        // Story #135 AC01 | Time: fixed validity dates, WorkDate ignored | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        LineJson := LineRequest(Item."No.", 10000, 25.5);
        LineJson.Add('unitOfMeasureCode', Item."Base Unit of Measure");
        LineJson.Add('minimumQuantity', 2);
        LineJson.Add('lineDiscountPercent', 7.5);
        LineJson.Add('startingDate', '2026-01-01');
        LineJson.Add('endingDate', '2026-12-31');
        Lines.Add(LineJson);
        Request := SetRequest(ListCode, 'Sales', Lines);
        Request.Add('description', 'Bifrost price-list test');
        Response := CallSet(Request);
        AssertSuccess(Response, "Message Type ori"::"Price.List.Set");
        Header.Get(ListCode);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Header.Status::Draft, Header.Status, 'Set leaves list Draft.');
        Assert.AreEqual('Bifrost price-list test', Header.Description, 'Native description.');
        Assert.AreEqual(Item."No.", Line."Asset No.", 'Native product.');
        Assert.AreEqual(Item."Base Unit of Measure", Line."Unit of Measure Code", 'Native unit.');
        Assert.AreEqual(2, Line."Minimum Quantity", 'Native quantity break.');
        Assert.AreEqual(25.5, Line."Unit Price", 'Native sales price.');
        Assert.AreEqual(7.5, Line."Line Discount %", 'Native line discount.');
        Assert.AreEqual(20260101D, Line."Starting Date", 'Native start date.');
        Assert.AreEqual(20261231D, Line."Ending Date", 'Native end date.');
    end;

    /// <summary>AC01: Purchase Price Maps To Direct Unit Cost.</summary>
    [Test]
    procedure Scenario_AC01_PurchasePrice_MapsToDirectUnitCost()
    var
        Item: Record Item;
        Line: Record "Price List Line";
        Lines: JsonArray;
        ListCode: Code[20];
    begin
        // Story #135 AC01 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        Lines.Add(LineRequest(Item."No.", 10000, 19.25));
        AssertSuccess(CallSet(SetRequest(ListCode, 'Purchase', Lines)), "Message Type ori"::"Price.List.Set");
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Line."Price Type"::Purchase, Line."Price Type", 'Purchase list.');
        Assert.AreEqual(19.25, Line."Direct Unit Cost", 'Purchase uses Direct Unit Cost.');
    end;

    /// <summary>AC01: Upsert Preserves Other Lines And Omitted Price.</summary>
    [Test]
    procedure Scenario_AC01_Upsert_PreservesOtherLinesAndOmittedPrice()
    var
        Item: Record Item;
        Line: Record "Price List Line";
        UnitOfMeasure: Record "Unit of Measure";
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        LineJson: JsonObject;
        Lines: JsonArray;
        ListCode: Code[20];
    begin
        // Story #135 AC01 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        UnitOfMeasure.Init();
        UnitOfMeasure.Code := CopyStr(NewCode(), 1, MaxStrLen(UnitOfMeasure.Code));
        UnitOfMeasure.Insert(true);
        ItemUnitOfMeasure.Init();
        ItemUnitOfMeasure.Validate("Item No.", Item."No.");
        ItemUnitOfMeasure.Validate(Code, UnitOfMeasure.Code);
        ItemUnitOfMeasure.Validate("Qty. per Unit of Measure", 10);
        ItemUnitOfMeasure.Insert(true);
        ListCode := NewCode();
        LineJson := LineRequest(Item."No.", 10000, 20);
        LineJson.Add('unitOfMeasureCode', UnitOfMeasure.Code);
        Lines.Add(LineJson);
        Clear(LineJson);
        Lines.Add(LineRequest(Item."No.", 20000, 30));
        AssertSuccess(CallSet(SetRequest(ListCode, 'Sales', Lines)), "Message Type ori"::"Price.List.Set");
        Clear(Lines);
        LineJson.Add('lineNo', 10000);
        LineJson.Add('assetType', 'Item');
        LineJson.Add('productNo', Item."No.");
        LineJson.Add('lineDiscountPercent', 5);
        Lines.Add(LineJson);
        AssertSuccess(CallSet(SetRequest(ListCode, 'Sales', Lines)), "Message Type ori"::"Price.List.Set");
        Line.Get(ListCode, 10000);
        Assert.AreEqual(UnitOfMeasure.Code, Line."Unit of Measure Code", 'Repeating the unchanged asset type preserves an omitted non-base unit.');
        Assert.AreEqual(20, Line."Unit Price", 'Omitted price preserved.');
        Assert.AreEqual(5, Line."Line Discount %", 'Discount updated.');
        Line.Get(ListCode, 20000);
        Assert.AreEqual(30, Line."Unit Price", 'Omitted line preserved.');
    end;

    /// <summary>AC02: Valid Sales List Activates Header And Lines.</summary>
    [Test]
    [HandlerFunctions('ConfirmActivation')]
    procedure Scenario_AC02_ValidSalesList_ActivatesHeaderAndLines()
    begin
        // Story #135 AC02 | Time: independent | Risk: None.
        VerifyActivation('Sales');
    end;

    /// <summary>AC02: Valid Purchase List Activates Header And Lines.</summary>
    [Test]
    [HandlerFunctions('ConfirmActivation')]
    procedure Scenario_AC02_ValidPurchaseList_ActivatesHeaderAndLines()
    begin
        // Story #135 AC02 | Time: independent | Risk: None.
        VerifyActivation('Purchase');
    end;

    /// <summary>AC02: Duplicate Lines Refuses And Names Both Lines.</summary>
    [Test]
    procedure Scenario_AC02_DuplicateLines_RefusesAndNamesBothLines()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        Lines: JsonArray;
        Response: JsonObject;
        Token: JsonToken;
        ListCode: Code[20];
    begin
        // Story #135 AC02 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        Lines.Add(LineRequest(Item."No.", 10000, 20));
        Lines.Add(LineRequest(Item."No.", 20000, 30));
        AssertSuccess(CallSet(SetRequest(ListCode, 'Sales', Lines)), "Message Type ori"::"Price.List.Set");
        Response := CallActivate(ListCode);
        AssertRefusal(Response, 'PreconditionFailed');
        Assert.IsTrue(Response.Get('conflicts', Token), 'Conflict lines returned.');
        Assert.AreEqual(2, Token.AsArray().Count(), 'Both conflicting lines named.');
        Header.Get(ListCode);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Header.Status::Draft, Header.Status, 'Refusal leaves header Draft.');
        Assert.AreEqual(Line.Status::Draft, Line.Status, 'Refusal leaves lines Draft.');
    end;

    /// <summary>AC02: Conflict With Active List Names Foreign List.</summary>
    [Test]
    [HandlerFunctions('ConfirmActivation')]
    procedure Scenario_AC02_ConflictWithActiveList_NamesForeignList()
    var
        Item: Record Item;
        Lines: JsonArray;
        FirstCode: Code[20];
        SecondCode: Code[20];
        Response: JsonObject;
        Token: JsonToken;
        Conflict: JsonToken;
        FoundFirst: Boolean;
    begin
        // Story #135 AC02 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        FirstCode := NewCode();
        SecondCode := NewCode();
        Lines.Add(LineRequest(Item."No.", 10000, 20));
        AssertSuccess(CallSet(SetRequest(FirstCode, 'Sales', Lines)), "Message Type ori"::"Price.List.Set");
        AssertSuccess(CallActivate(FirstCode), "Message Type ori"::"Price.List.Activate");
        AssertSuccess(CallSet(SetRequest(SecondCode, 'Sales', Lines)), "Message Type ori"::"Price.List.Set");
        Response := CallActivate(SecondCode);
        AssertRefusal(Response, 'PreconditionFailed');
        Response.Get('conflicts', Token);
        foreach Conflict in Token.AsArray() do begin
            Conflict.AsObject().Get('code', Token);
            FoundFirst := FoundFirst or (Token.AsValue().AsText() = FirstCode);
        end;
        Assert.IsTrue(FoundFirst, 'Response names the foreign active price list.');
    end;

    /// <summary>AC02: Active List Refuses Set And Repeated Activation.</summary>
    [Test]
    [HandlerFunctions('ConfirmActivation')]
    procedure Scenario_AC02_ActiveList_RefusesSetAndRepeatedActivation()
    var
        Item: Record Item;
        Lines: JsonArray;
        Request: JsonObject;
        ListCode: Code[20];
    begin
        // Story #135 AC02 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        Lines.Add(LineRequest(Item."No.", 10000, 20));
        Request := SetRequest(ListCode, 'Sales', Lines);
        AssertSuccess(CallSet(Request), "Message Type ori"::"Price.List.Set");
        AssertSuccess(CallActivate(ListCode), "Message Type ori"::"Price.List.Activate");
        AssertRefusal(CallSet(Request), 'PreconditionFailed');
        AssertRefusal(CallActivate(ListCode), 'PreconditionFailed');
    end;

    /// <summary>AC02: Missing Or Empty List Refuses With Next Step.</summary>
    [Test]
    procedure Scenario_AC02_MissingOrEmptyList_RefusesWithNextStep()
    var
        Header: Record "Price List Header";
    begin
        // Story #135 AC02 | Time: independent | Risk: None.
        Initialize();
        AssertRefusal(CallActivate(NewCode()), 'RecordNotFound');
        Header.Init();
        Header.Code := NewCode();
        Header.Insert(false);
        AssertRefusal(CallActivate(Header.Code), 'PreconditionFailed');
    end;

    /// <summary>AC03: Generic Writes Blocked Reads Remain Allowed.</summary>
    [Test]
    procedure Scenario_AC03_GenericWritesBlocked_ReadsRemainAllowed()
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        // Story #135 AC03 | Time: independent | Risk: None.
        Initialize();
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Price List Header", false), 'Header write restricted.');
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Price List Line", false), 'Line write restricted.');
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Price List Header", true), 'Force cannot reopen the header.');
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Price List Line", true), 'Force cannot reopen the lines.');
        Assert.AreEqual('Price.List.Set / Price.List.Activate', TempArgument.GetDedicatedMessageTypeHintForWrite(Database::"Price List Line"), 'Dedicated maintenance hint.');
        Assert.IsFalse(TempArgument.IsTableReadRestrictedForDataRecords(Database::"Price List Header"), 'Header reads allowed.');
        Assert.IsFalse(TempArgument.IsTableReadRestrictedForDataRecords(Database::"Price List Line"), 'Line reads allowed.');
    end;

    /// <summary>AC04: Malformed And Unknown Keys Refuse Without Writes.</summary>
    [Test]
    procedure Scenario_AC04_MalformedAndUnknownKeys_RefuseWithoutWrites()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Lines: JsonArray;
        Request: JsonObject;
        ListCode: Code[20];
    begin
        // Story #135 AC04 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        Lines.Add(LineRequest(Item."No.", 10000, 20));
        Request := SetRequest(ListCode, 'Sales', Lines);
        Request.Add('deleteLines', true);
        AssertRefusal(CallSet(Request), 'UnknownParameter');
        Assert.IsFalse(Header.Get(ListCode), 'Unknown key changes nothing.');
        Request.Remove('deleteLines');
        Request.Replace('code', true);
        AssertRefusal(CallSet(Request), 'InvalidParameter');
        Request.Replace('code', '123456789012345678901');
        AssertRefusal(CallSet(Request), 'InvalidParameter');
        Request.Replace('code', ListCode);
        Request.Replace('lines', 'not an array');
        AssertRefusal(CallSet(Request), 'InvalidParameter');
        Assert.IsFalse(Header.Get(ListCode), 'Malformed scalar changes nothing.');
    end;

    /// <summary>AC04: Own validation preserves unknown-key errors across Foundation versions.</summary>
    [Test]
    procedure Scenario_AC04_OwnValidator_RejectsUnknownKeys()
    var
        Lines: JsonArray;
        Line: JsonObject;
        Request: JsonObject;
    begin
        // Story #135 AC04 | Time: independent | Risk: None.
        // Direct validation proves the fallback even when Foundation rejects top-level keys first.
        Lines.Add(LineRequest('XUNKNOWNKEY', 10000, 20));
        Request := SetRequest('XUNKNOWNKEY', 'Sales', Lines);
        Request.Add('deleteLines', true);
        AssertUnknownKey(Request, false);
        Request.Remove('deleteLines');
        Clear(Lines);
        Line := LineRequest('XUNKNOWNKEY', 10000, 20);
        Line.Add('deleteLine', true);
        Lines.Add(Line);
        Request.Replace('lines', Lines);
        AssertUnknownKey(Request, false);
        Clear(Request);
        Request.Add('code', 'XUNKNOWNKEY');
        Request.Add('deleteLines', true);
        AssertUnknownKey(Request, true);
    end;

    local procedure AssertUnknownKey(Request: JsonObject; Activating: Boolean)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Process: Codeunit "Price List Process ori";
    begin
        TempArgument.ID := CreateGuid();
        TempArgument.Insert();
        TempArgument.SetRequestJson(Request);
        Assert.IsFalse(Process.ValidateRequest(TempArgument, Activating), 'Unknown keys must be refused before writes.');
        AssertRefusal(TempArgument.GetResponseJson(), 'UnknownParameter');
    end;

    /// <summary>AC04: Duplicate Line Numbers And Invalid Numbers Refuse.</summary>
    [Test]
    procedure Scenario_AC04_DuplicateLineNumbersAndInvalidNumbers_Refuse()
    var
        Item: Record Item;
        Lines: JsonArray;
        Line: JsonObject;
        Request: JsonObject;
        ListCode: Code[20];
    begin
        // Story #135 AC04 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        Lines.Add(LineRequest(Item."No.", 10000, 20));
        Lines.Add(LineRequest(Item."No.", 10000, 30));
        AssertRefusal(CallSet(SetRequest(ListCode, 'Sales', Lines)), 'InvalidParameter');
        Clear(Lines);
        Line := LineRequest(Item."No.", 10000, 20);
        Line.Replace('unitPrice', '20');
        Lines.Add(Line);
        AssertRefusal(CallSet(SetRequest(ListCode, 'Sales', Lines)), 'InvalidParameter');
        Clear(Lines);
        Line.Replace('unitPrice', -1);
        Lines.Add(Line);
        AssertRefusal(CallSet(SetRequest(ListCode, 'Sales', Lines)), 'InvalidParameter');
        Clear(Lines);
        Line.Replace('unitPrice', 0);
        Line.Add('lineDiscountPercent', 101);
        Lines.Add(Line);
        Request := SetRequest(ListCode, 'Sales', Lines);
        AssertRefusal(CallSet(Request), 'InvalidParameter');
    end;

    /// <summary>AC04: English And Icelandic Help And Errors Localize.</summary>
    [Test]
    procedure Scenario_AC04_EnglishAndIcelandic_HelpAndErrorsLocalize()
    var
        SetImpl: Codeunit "Price List Set Impl ori";
        ActivateImpl: Codeunit "Price List Activate Impl ori";
        EnglishDescription: Text;
        EnglishNotes: Text;
        IcelandicNotes: Text;
        SavedLanguage: Integer;
        ResponseEn: JsonObject;
        ResponseIs: JsonObject;
        MissingCode: Code[20];
    begin
        // Story #135 AC04 | Time: independent | Risk: GlobalLanguage restored before assertions.
        Initialize();
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        EnglishDescription := SetImpl.GetDescription();
        ActivateImpl.GetNotes(EnglishNotes);
        MissingCode := NewCode();
        ResponseEn := CallActivateInLanguage(MissingCode, 1033);
        GlobalLanguage(1039);
        ActivateImpl.GetNotes(IcelandicNotes);
        ResponseIs := CallActivateInLanguage(MissingCode, 1039);
        GlobalLanguage(SavedLanguage);
        Assert.AreNotEqual(EnglishDescription, LocalizedSetDescription(1039), 'Set discovery translated.');
        Assert.AreNotEqual(EnglishNotes, IcelandicNotes, 'Activation guidance translated.');
        AssertRefusal(ResponseEn, 'RecordNotFound');
        AssertRefusal(ResponseIs, 'RecordNotFound');
        Assert.AreNotEqual(TextField(ResponseEn, 'error'), TextField(ResponseIs, 'error'), 'Refusal translated.');
        Assert.AreNotEqual(TextField(ResponseEn, 'nextStep'), TextField(ResponseIs, 'nextStep'), 'Recovery translated.');
    end;

    /// <summary>AC05: Contracts Declare Three Part Names And Write Effect.</summary>
    [Test]
    procedure Scenario_AC05_Contracts_DeclareThreePartNamesAndWriteEffect()
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        SetType: Enum "Message Type ori";
        Help: JsonObject;
        Token: JsonToken;
        Effect: JsonToken;
        Name: Text;
        Names: List of [Text];
        MessageNames: List of [Text];
    begin
        // Story #135 AC05 | Time: independent | Risk: None.
        Initialize();
        MessageNames.Add('Price.List.Set');
        MessageNames.Add('Price.List.Activate');
        foreach Name in MessageNames do begin
            Names := Name.Split('.');
            Assert.AreEqual(3, Names.Count(), 'Exactly three name segments.');
            if Name = 'Price.List.Set' then
                SetType := SetType::"Price.List.Set"
            else
                SetType := SetType::"Price.List.Activate";
            Contract.GetContract(SetType, Help);
            Help.Get('effect', Effect);
            Effect.AsObject().Get('effect', Token);
            Assert.AreEqual('write', Token.AsValue().AsText(), 'Real native maintenance effect.');
        end;
    end;

    /// <summary>AC04: Later Native Failure Rolls Back Header And Earlier Line.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC04_LaterNativeFailure_RollsBackHeaderAndEarlierLine()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        Setup: Record "Inventory Setup ori";
        Lines: JsonArray;
        LineJson: JsonObject;
        Request: JsonObject;
        Response: JsonObject;
        ListCode: Code[20];
        HeaderRemains: Boolean;
        LineRemains: Boolean;
        OriginalDomain: Boolean;
    begin
        // Story #135 AC04 | Time: independent | Risk: explicit commits; owned fixture removed before assertions.
        Setup.InsertIfNotExists();
        OriginalDomain := Setup."Item Price";
        Initialize();
        Item.Init();
        Item."No." := NewCode();
        Item.Description := 'Price-list rollback fixture';
        Item.Insert(true);
        ListCode := NewCode();
        Lines.Add(LineRequest(Item."No.", 10000, 10));
        LineJson := LineRequest(Item."No.", 20000, 20);
        LineJson.Add('unitOfMeasureCode', CopyStr(NewCode(), 1, 10));
        Lines.Add(LineJson);
        Request := SetRequest(ListCode, 'Sales', Lines);
        Commit();
        Response := Library.ExecuteType("Message Type ori"::"Price.List.Set", '', Request, false);
        HeaderRemains := Header.Get(ListCode);
        Line.SetRange("Price List Code", ListCode);
        LineRemains := not Line.IsEmpty();
        // Cleanup precedes assertions, including the unexpected-success case.
        Line.DeleteAll(true);
        if HeaderRemains then
            Header.Delete(true);
        Item.Delete(true);
        Setup.Get('');
        Setup."Item Price" := OriginalDomain;
        Setup.Modify(true);
        Commit();
        AssertRefusal(Response, 'BusinessCentralError');
        Assert.IsFalse(HeaderRemains, 'Failed native second line rolls back the new header.');
        Assert.IsFalse(LineRemains, 'Failed native second line rolls back the valid first line.');
    end;

    /// <summary>Issue 392 AC1: feature off, Set refuses new sales and purchase lists and creates nothing.</summary>
    [Test]
    procedure Issue392_AC1_FeatureOff_SetCreatesNothing()
    var
        Item: Record Item;
        Lines: JsonArray;
        ListCode: Code[20];
        PriceType: Text;
        PriceTypes: List of [Text];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        Lines.Add(LineRequest(Item."No.", 10000, 77.25));
        PriceFeature.SetEnabled(false);
        PriceTypes.AddRange('Sales', 'Purchase');
        foreach PriceType in PriceTypes do begin
            ListCode := NewCode();
            AssertFeatureRefusal(CallSet(SetRequest(ListCode, PriceType, Lines)));
            Assert.AreEqual('', Snapshot(ListCode), PriceType + ': no header and no line is created.');
        end;
    end;

    /// <summary>Issue 392 AC1: feature off, Set refuses an existing Draft list and changes nothing on it.</summary>
    [Test]
    procedure Issue392_AC1_FeatureOff_SetChangesNothingOnDraftList()
    var
        Item: Record Item;
        Lines: JsonArray;
        Request: JsonObject;
        ListCode: Code[20];
        Before: Text;
        PriceType: Text;
        PriceTypes: List of [Text];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        PriceTypes.AddRange('Sales', 'Purchase');
        foreach PriceType in PriceTypes do begin
            ListCode := CreateDraftList(Item."No.", PriceType, 20);
            Before := Snapshot(ListCode);
            Assert.AreNotEqual('', Before, 'The Draft list exists.');
            Clear(Lines);
            Lines.Add(LineRequest(Item."No.", 10000, 77.25));
            Lines.Add(LineRequest(Item."No.", 20000, 88));
            Clear(Request);
            Request := SetRequest(ListCode, PriceType, Lines);
            Request.Add('description', 'Changed while the feature is off');
            PriceFeature.SetEnabled(false);
            AssertFeatureRefusal(CallSet(Request));
            Assert.AreEqual(Before, Snapshot(ListCode), PriceType + ': header, line and status are unchanged.');
            PriceFeature.SetEnabled(true);
        end;
    end;

    /// <summary>Issue 392 AC2: feature off, Activate refuses a Draft, an Active and a missing list with the same answer.</summary>
    [Test]
    [HandlerFunctions('ConfirmActivation')]
    procedure Issue392_AC2_FeatureOff_ActivateChangesNothing()
    var
        Item: Record Item;
        ActiveCode: Code[20];
        DraftCode: Code[20];
        PurchaseCode: Code[20];
        ActiveBefore: Text;
        DraftBefore: Text;
        PurchaseBefore: Text;
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ActiveCode := CreateDraftList(Item."No.", 'Sales', 20);
        AssertSuccess(CallActivate(ActiveCode), "Message Type ori"::"Price.List.Activate");
        PurchaseCode := CreateDraftList(Item."No.", 'Purchase', 20);
        Inventory.CreateItem(Item);
        DraftCode := CreateDraftList(Item."No.", 'Sales', 20);
        ActiveBefore := Snapshot(ActiveCode);
        DraftBefore := Snapshot(DraftCode);
        PurchaseBefore := Snapshot(PurchaseCode);
        PriceFeature.SetEnabled(false);
        AssertFeatureRefusal(CallActivate(DraftCode));
        AssertFeatureRefusal(CallActivate(PurchaseCode));
        AssertFeatureRefusal(CallActivate(ActiveCode));
        AssertFeatureRefusal(CallActivate(NewCode()));
        Assert.AreEqual(DraftBefore, Snapshot(DraftCode), 'The Draft sales list is unchanged.');
        Assert.AreEqual(PurchaseBefore, Snapshot(PurchaseCode), 'The Draft purchase list is unchanged.');
        Assert.AreEqual(ActiveBefore, Snapshot(ActiveCode), 'The Active list is unchanged.');
    end;

    /// <summary>Issue 392: request errors are still reported before the feature is checked.</summary>
    [Test]
    procedure Issue392_FeatureOff_RequestErrorsComeFirst()
    var
        Lines: JsonArray;
    begin
        Initialize();
        PriceFeature.SetEnabled(false);
        AssertRefusal(CallActivate(''), 'InvalidParameter');
        AssertRefusal(CallSet(SetRequest(NewCode(), 'Sales', Lines)), 'InvalidParameter');
    end;

    /// <summary>Issue 392 AC3: feature on, a new sales order line gets the price only after the list is activated.</summary>
    [Test]
    [HandlerFunctions('ConfirmActivation')]
    procedure Issue392_AC3_FeatureOn_OrderLineGetsActivatedPrice()
    var
        Customer: Record Customer;
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        LibrarySales: Codeunit "Library - Sales";
        ListCode: Code[20];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        Item.Validate("Unit Price", 100);
        Item.Modify(true);
        LibrarySales.CreateCustomer(Customer);
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Order, Customer."No.");
        ListCode := CreateDraftList(Item."No.", 'Sales', 77.25);
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, Item."No.", 1);
        Assert.AreEqual(100, SalesLine."Unit Price", 'A Draft list does not change the price.');
        AssertSuccess(CallActivate(ListCode), "Message Type ori"::"Price.List.Activate");
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, Item."No.", 1);
        Assert.AreEqual(77.25, SalesLine."Unit Price", 'The activated list gives the price.');
    end;

    /// <summary>Issue 392 AC4: error and next step are in English and Icelandic and name the page as each language shows it.</summary>
    [Test]
    procedure Issue392_AC4_FeatureOff_RefusalIsTranslated()
    var
        Lines: JsonArray;
        ActivateRequest: JsonObject;
        ListRequest: JsonObject;
    begin
        Initialize();
        PriceFeature.SetEnabled(false);
        Lines.Add(LineRequest('ANY', 10000, 77.25));
        ListRequest := SetRequest(NewCode(), 'Sales', Lines);
        ActivateRequest.Add('code', NewCode());
        AssertRefusalInBothLanguages("Message Type ori"::"Price.List.Set", ListRequest);
        AssertRefusalInBothLanguages("Message Type ori"::"Price.List.Activate", ActivateRequest);
    end;

    /// <summary>Issue 392 AC5: the help of both types names the feature in the preconditions and in the PreconditionFailed entry.</summary>
    [Test]
    procedure Issue392_AC5_Help_NamesFeatureAsPrecondition()
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Help: JsonObject;
        Entry: JsonToken;
        Token: JsonToken;
        MessageType: Enum "Message Type ori";
        MessageTypes: List of [Enum "Message Type ori"];
        InErrors: Boolean;
        InPreconditions: Boolean;
    begin
        Initialize();
        MessageTypes.Add("Message Type ori"::"Price.List.Set");
        MessageTypes.Add("Message Type ori"::"Price.List.Activate");
        foreach MessageType in MessageTypes do begin
            InErrors := false;
            InPreconditions := false;
            Contract.GetContract(MessageType, Help);
            Help.SelectToken('effect.preconditions', Token);
            foreach Entry in Token.AsArray() do
                InPreconditions := InPreconditions or NamesFeature(Entry.AsValue().AsText());
            Help.SelectToken('errors', Token);
            foreach Entry in Token.AsArray() do
                if TextField(Entry.AsObject(), 'code') = 'PreconditionFailed' then
                    InErrors := InErrors or NamesFeature(TextField(Entry.AsObject(), 'when'));
            Assert.IsTrue(InPreconditions, Format(MessageType) + ': precondition names the feature.');
            Assert.IsTrue(InErrors, Format(MessageType) + ': PreconditionFailed names the feature.');
        end;
    end;

    /// <summary>Issue 392: a call that commits itself gets the refusal, and a failed feature read is not reported as a feature that is off.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Issue392_CommittingCall_RefusesAndReportsFailedRead()
    var
        Setup: Record "Inventory Setup ori";
        Lines: JsonArray;
        FailedRead: JsonObject;
        Refused: JsonObject;
        ListCode: Code[20];
        OriginalDomain: Boolean;
        Remains: Text;
    begin
        // Explicit commits; the switch is restored before assertions.
        Setup.InsertIfNotExists();
        OriginalDomain := Setup."Item Price";
        Initialize();
        Commit();
        ListCode := NewCode();
        Lines.Add(LineRequest('ANY', 10000, 77.25));
        PriceFeature.SetEnabled(false);
        Refused := Library.ExecuteType("Message Type ori"::"Price.List.Set", '', SetRequest(ListCode, 'Sales', Lines), false);
        PriceFeature.SetFailedRead();
        FailedRead := Library.ExecuteType("Message Type ori"::"Price.List.Set", '', SetRequest(ListCode, 'Sales', Lines), false);
        Remains := Snapshot(ListCode);
        Setup.Get('');
        Setup."Item Price" := OriginalDomain;
        Setup.Modify(true);
        Commit();
        AssertFeatureRefusal(Refused);
        AssertRefusal(FailedRead, 'BusinessCentralError');
        Assert.IsTrue(TextField(FailedRead, 'error').Contains(PriceFeature.GetFailedReadText()), 'The read error reaches the caller.');
        Assert.AreEqual('', Remains, 'Nothing is written.');
    end;

    local procedure AssertRefusalInBothLanguages(MessageType: Enum "Message Type ori"; Request: JsonObject)
    var
        English: JsonObject;
        Icelandic: JsonObject;
    begin
        English := CallInLanguage(MessageType, Request, 1033);
        Icelandic := CallInLanguage(MessageType, Request, 1039);
        AssertFeatureRefusal(English);
        AssertFeatureRefusal(Icelandic);
        Assert.IsTrue(TextField(English, 'nextStep').Contains('Feature Management'), 'English next step names the page.');
        Assert.IsTrue(TextField(Icelandic, 'nextStep').Contains('Eiginleikastjórnun'), 'Icelandic next step names the page.');
        Assert.AreNotEqual(TextField(English, 'error'), TextField(Icelandic, 'error'), 'The error is translated.');
    end;

    local procedure AssertFeatureRefusal(Response: JsonObject)
    begin
        AssertRefusal(Response, 'PreconditionFailed');
        Assert.IsTrue(NamesFeature(TextField(Response, 'error')), 'The error names the feature.');
        Assert.IsTrue(NamesFeature(TextField(Response, 'nextStep')), 'The next step names the feature.');
    end;

    local procedure NamesFeature(Value: Text): Boolean
    begin
        exit(Value.Contains('New sales pricing experience'));
    end;

    local procedure CreateDraftList(ItemNo: Code[20]; PriceType: Text; Price: Decimal) ListCode: Code[20]
    var
        Lines: JsonArray;
    begin
        ListCode := NewCode();
        Lines.Add(LineRequest(ItemNo, 10000, Price));
        AssertSuccess(CallSet(SetRequest(ListCode, PriceType, Lines)), "Message Type ori"::"Price.List.Set");
    end;

    /// <summary>All stored values of a list, its lines and their modification times; empty when nothing is stored.</summary>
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

    local procedure VerifyActivation(PriceType: Text)
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        Lines: JsonArray;
        ListCode: Code[20];
    begin
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode();
        Lines.Add(LineRequest(Item."No.", 10000, 0));
        AssertSuccess(CallSet(SetRequest(ListCode, PriceType, Lines)), "Message Type ori"::"Price.List.Set");
        AssertSuccess(CallActivate(ListCode), "Message Type ori"::"Price.List.Activate");
        Header.Get(ListCode);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Header.Status::Active, Header.Status, 'Header activated natively.');
        Assert.AreEqual(Line.Status::Active, Line.Status, 'Line activated natively.');
    end;

    /// <summary>Accepts native status-change confirmation only in activation tests.</summary>
    [ConfirmHandler]
    procedure ConfirmActivation(Question: Text[1024]; var Reply: Boolean)
    begin
        Reply := true;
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
        exit(CopyStr('PL' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
    end;

    local procedure LineRequest(ProductNo: Code[20]; LineNo: Integer; Price: Decimal) Request: JsonObject
    begin
        Request.Add('lineNo', LineNo);
        Request.Add('productNo', ProductNo);
        Request.Add('unitPrice', Price);
    end;

    local procedure SetRequest(ListCode: Code[20]; PriceType: Text; Lines: JsonArray) Request: JsonObject
    begin
        Request.Add('code', ListCode);
        Request.Add('priceType', PriceType);
        Request.Add('lines', Lines);
    end;

    local procedure CallSet(Request: JsonObject): JsonObject
    begin
        exit(Library.ExecuteType("Message Type ori"::"Price.List.Set", '', Request, true));
    end;

    local procedure CallActivate(ListCode: Code[20]): JsonObject
    var
        Request: JsonObject;
    begin
        Request.Add('code', ListCode);
        exit(Library.ExecuteType("Message Type ori"::"Price.List.Activate", '', Request, true));
    end;

    local procedure CallActivateInLanguage(ListCode: Code[20]; LanguageId: Integer): JsonObject
    var
        Request: JsonObject;
    begin
        Request.Add('code', ListCode);
        exit(CallInLanguage("Message Type ori"::"Price.List.Activate", Request, LanguageId));
    end;

    local procedure CallInLanguage(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer) Response: JsonObject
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
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", '', '', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseBlob, ResponseType, ResponseTime, true);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure AssertSuccess(Response: JsonObject; MessageType: Enum "Message Type ori")
    begin
        Assert.AreEqual('Success', TextField(Response, 'status'), 'Native operation succeeds.');
        Library.AssertResponseContract(MessageType, Response);
    end;

    local procedure AssertRefusal(Response: JsonObject; ExpectedCode: Text)
    begin
        Assert.AreEqual('Error', TextField(Response, 'status'), 'Expected coded refusal.');
        Assert.AreEqual(ExpectedCode, TextField(Response, 'code'), 'Expected Bifrost error code.');
        Assert.AreNotEqual('', TextField(Response, 'nextStep'), 'Every refusal has recovery guidance.');
    end;

    local procedure TextField(Response: JsonObject; ParameterName: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(ParameterName, Token), 'Response must include ' + ParameterName);
        exit(Token.AsValue().AsText());
    end;

    local procedure LocalizedSetDescription(LanguageId: Integer) Description: Text
    var
        Impl: Codeunit "Price List Set Impl ori";
        SavedLanguage: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Description := Impl.GetDescription();
        GlobalLanguage(SavedLanguage);
    end;
}
