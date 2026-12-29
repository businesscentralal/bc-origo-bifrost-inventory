namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Pricing.PriceList;
using Microsoft.Pricing.Source;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Pricing;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.Environment.Configuration;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issue 409: Price.List.Set names an unknown customer or vendor number and writes nothing.</summary>
codeunit 97960 "Price List Source Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Inventory: Codeunit "Library - Inventory";
        Library: Codeunit "Inventory Test Library ori";
        PriceFeature: Codeunit "Price Feature Handler ori";
        PriceFeatureBound: Boolean;

    /// <summary>AC01: an unknown customer on a new sales list.</summary>
    [Test]
    procedure Scenario_AC01_UnknownCustomer_IsRecordNotFound()
    var
        UnknownNo: Code[20];
    begin
        // Issue #409 AC01 | Time: independent | Risk: None.
        Initialize();
        UnknownNo := NewCode('NO');
        AssertRefusal(Call(SourceRequest(NewCode('PL'), 'Sales', 'Customer', UnknownNo, NewItemNo())), UnknownNo, "Price Source Type"::Customer);
    end;

    /// <summary>AC02: an unknown vendor on a new purchase list.</summary>
    [Test]
    procedure Scenario_AC02_UnknownVendor_IsRecordNotFound()
    var
        UnknownNo: Code[20];
    begin
        // Issue #409 AC02 | Time: independent | Risk: None.
        Initialize();
        UnknownNo := NewCode('NO');
        AssertRefusal(Call(SourceRequest(NewCode('PL'), 'Purchase', 'Vendor', UnknownNo, NewItemNo())), UnknownNo, "Price Source Type"::Vendor);
    end;

    /// <summary>AC03: the refusal of a new list leaves no price list.</summary>
    [Test]
    procedure Scenario_AC03_UnknownSource_CreatesNoList()
    var
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        ListCode: Code[20];
        UnknownNo: Code[20];
    begin
        // Issue #409 AC03 | Time: independent | Risk: None.
        Initialize();
        ListCode := NewCode('PL');
        UnknownNo := NewCode('NO');
        AssertRefusal(Call(SourceRequest(ListCode, 'Sales', 'Customer', UnknownNo, NewItemNo())), UnknownNo, "Price Source Type"::Customer);
        Assert.IsFalse(Header.Get(ListCode), 'No price list header is created.');
        Line.SetRange("Price List Code", ListCode);
        Assert.RecordIsEmpty(Line);
    end;

    /// <summary>AC04: a line without price and discount does not hide the unknown customer.</summary>
    [Test]
    procedure Scenario_AC04_LineWithoutPrice_IsRefused()
    var
        Header: Record "Price List Header";
        Request: JsonObject;
        ListCode: Code[20];
        UnknownNo: Code[20];
    begin
        // Issue #409 AC04 | Time: independent | Risk: None.
        Initialize();
        ListCode := NewCode('PL');
        UnknownNo := NewCode('NO');
        Request := RequestOf(ListCode, 'Sales', NewItemNo(), false);
        Request.Add('sourceType', 'Customer');
        Request.Add('sourceNo', UnknownNo);
        AssertRefusal(Call(Request), UnknownNo, "Price Source Type"::Customer);
        Assert.IsFalse(Header.Get(ListCode), 'No price list header is created.');
    end;

    /// <summary>AC05: without sourceType the type of the existing list is used.</summary>
    [Test]
    procedure Scenario_AC05_ExistingListWithoutType_UsesStoredType()
    var
        ItemNo: Code[20];
        ListCode: Code[20];
        UnknownNo: Code[20];
    begin
        // Issue #409 AC05 | Time: independent | Risk: None.
        Initialize();
        ItemNo := NewItemNo();
        ListCode := CreateCustomerList(NewCustomerNo(), ItemNo);
        UnknownNo := NewCode('NO');
        AssertRefusal(Call(SourceRequest(ListCode, 'Sales', '', UnknownNo, ItemNo)), UnknownNo, "Price Source Type"::Customer);
    end;

    /// <summary>AC06: the refusal leaves the stored header and line as they were.</summary>
    [Test]
    procedure Scenario_AC06_ExistingList_IsUnchanged()
    var
        Request: JsonObject;
        ItemNo: Code[20];
        ListCode: Code[20];
        UnknownNo: Code[20];
        Before: Text;
    begin
        // Issue #409 AC06 | Time: independent | Risk: None.
        Initialize();
        ItemNo := NewItemNo();
        ListCode := CreateCustomerList(NewCustomerNo(), ItemNo);
        Before := Snapshot(ListCode);
        UnknownNo := NewCode('NO');
        Request := SourceRequest(ListCode, 'Sales', '', UnknownNo, ItemNo);
        Request.Add('description', 'Must not be written');
        SetLinePrice(Request, 99);
        AssertRefusal(Call(Request), UnknownNo, "Price Source Type"::Customer);
        Assert.AreEqual(Before, Snapshot(ListCode), 'The header and the line are unchanged.');
    end;

    /// <summary>AC07: a source type that only the Price Lists page can set is checked too.</summary>
    [Test]
    procedure Scenario_AC07_StoredGroupType_IsRefused()
    var
        CustomerPriceGroup: Record "Customer Price Group";
        Header: Record "Price List Header";
        ListCode: Code[20];
        UnknownNo: Code[20];
    begin
        // Issue #409 AC07 | Time: independent | Risk: None.
        Initialize();
        CustomerPriceGroup.Code := CopyStr(NewCode('G'), 1, MaxStrLen(CustomerPriceGroup.Code));
        CustomerPriceGroup.Insert();
        ListCode := NewCode('PL');
        Header.Code := ListCode;
        Header."Price Type" := Header."Price Type"::Sale;
        Header.Validate("Source Type", Header."Source Type"::"Customer Price Group");
        Header.Validate("Source No.", CustomerPriceGroup.Code);
        Header.Insert();
        UnknownNo := CopyStr(NewCode('X'), 1, 10);
        AssertRefusal(Call(SourceRequest(ListCode, 'Sales', '', UnknownNo, NewItemNo())), UnknownNo, "Price Source Type"::"Customer Price Group");
        Header.Get(ListCode);
        Assert.AreEqual(CustomerPriceGroup.Code, Header."Source No.", 'The stored group is kept.');
    end;

    /// <summary>AC08: a request without sourceNo and sourceType keeps the stored customer.</summary>
    [Test]
    procedure Scenario_AC08_OmittedSourceNo_KeepsSource()
    var
        Header: Record "Price List Header";
        Request: JsonObject;
        CustomerNo: Code[20];
        ItemNo: Code[20];
        ListCode: Code[20];
    begin
        // Issue #409 AC08 | Time: independent | Risk: None.
        Initialize();
        ItemNo := NewItemNo();
        CustomerNo := NewCustomerNo();
        ListCode := CreateCustomerList(CustomerNo, ItemNo);
        Request := RequestOf(ListCode, 'Sales', ItemNo, true);
        Request.Add('description', 'Changed');
        AssertSuccess(Call(Request));
        Header.Get(ListCode);
        Assert.AreEqual('Changed', Header.Description, 'The call is written.');
        AssertSource(ListCode, "Price Source Type"::Customer, CustomerNo);
    end;

    /// <summary>AC09: the stored number in lower case is the same number.</summary>
    [Test]
    procedure Scenario_AC09_UnchangedSource_IsAccepted()
    var
        CustomerNo: Code[20];
        ItemNo: Code[20];
        ListCode: Code[20];
    begin
        // Issue #409 AC09 | Time: independent | Risk: None.
        Initialize();
        ItemNo := NewItemNo();
        CustomerNo := NewCustomerNo();
        ListCode := CreateCustomerList(CustomerNo, ItemNo);
        AssertSuccess(Call(SourceRequest(ListCode, 'Sales', 'Customer', LowerCase(CustomerNo), ItemNo)));
        AssertSource(ListCode, "Price Source Type"::Customer, CustomerNo);
    end;

    /// <summary>AC10: an existing customer is stored on a new list.</summary>
    [Test]
    procedure Scenario_AC10_KnownCustomer_IsStored()
    var
        CustomerNo: Code[20];
        ListCode: Code[20];
    begin
        // Issue #409 AC10 | Time: independent | Risk: None.
        Initialize();
        CustomerNo := NewCustomerNo();
        ListCode := NewCode('PL');
        AssertSuccess(Call(SourceRequest(ListCode, 'Sales', 'Customer', CustomerNo, NewItemNo())));
        AssertSource(ListCode, "Price Source Type"::Customer, CustomerNo);
    end;

    /// <summary>AC11: an existing vendor is stored on a new list.</summary>
    [Test]
    procedure Scenario_AC11_KnownVendor_IsStored()
    var
        Vendor: Record Vendor;
        ListCode: Code[20];
    begin
        // Issue #409 AC11 | Time: independent | Risk: None.
        Initialize();
        Vendor."No." := NewCode('V');
        Vendor.Insert();
        ListCode := NewCode('PL');
        AssertSuccess(Call(SourceRequest(ListCode, 'Purchase', 'Vendor', Vendor."No.", NewItemNo())));
        AssertSource(ListCode, "Price Source Type"::Vendor, Vendor."No.");
    end;

    /// <summary>AC12: the source is named before an unknown product.</summary>
    [Test]
    procedure Scenario_AC12_SourceIsCheckedBeforeProduct()
    var
        UnknownNo: Code[20];
    begin
        // Issue #409 AC12 | Time: independent | Risk: None.
        Initialize();
        UnknownNo := NewCode('NO');
        AssertRefusal(Call(SourceRequest(NewCode('PL'), 'Sales', 'Customer', UnknownNo, NewCode('NI'))), UnknownNo, "Price Source Type"::Customer);
    end;

    /// <summary>AC13: a blank number is left to Business Central.</summary>
    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC13_BlankNumber_IsNotUnknown()
    var
        Response: JsonObject;
        ItemNo: Code[20];
        ListCode: Code[20];
        Exists: Boolean;
        OriginalDomain: Boolean;
    begin
        // Issue #409 AC13 | Time: independent | Risk: explicit commits; owned fixture removed before assertions.
        OriginalDomain := ItemPriceDomain();
        Initialize();
        ItemNo := NewItemNo();
        ListCode := NewCode('PL');
        Commit();
        Response := Execute(SourceRequest(ListCode, 'Sales', 'Customer', '', ItemNo), false);
        Exists := RemoveFixture(ListCode, ItemNo, OriginalDomain);
        Assert.AreEqual('BusinessCentralError', TextField(Response, 'code'), Format(Response));
        Assert.IsFalse(Exists, 'The failed call rolls back the new list.');
    end;

    /// <summary>AC14: the refusal and its next step are translated and name the type in that language.</summary>
    [Test]
    procedure Scenario_AC14_EnglishAndIcelandic_AreDifferent()
    var
        ResponseEn: JsonObject;
        ResponseIs: JsonObject;
        UnknownNo: Code[20];
        ItemNo: Code[20];
    begin
        // Issue #409 AC14 | Time: independent | Risk: None.
        Initialize();
        ItemNo := NewItemNo();
        UnknownNo := NewCode('NO');
        ResponseEn := CallInLanguage(SourceRequest(NewCode('PL'), 'Sales', 'Customer', UnknownNo, ItemNo), 1033);
        ResponseIs := CallInLanguage(SourceRequest(NewCode('PL'), 'Sales', 'Customer', UnknownNo, ItemNo), 1039);
        AssertTexts(ResponseEn, UnknownNo, TypeName("Price Source Type"::Customer, 1033));
        AssertTexts(ResponseIs, UnknownNo, TypeName("Price Source Type"::Customer, 1039));
        Assert.AreNotEqual(TextField(ResponseEn, 'error'), TextField(ResponseIs, 'error'), 'The refusal is translated.');
        Assert.AreNotEqual(TextField(ResponseEn, 'nextStep'), TextField(ResponseIs, 'nextStep'), 'The next step is translated.');
    end;

    /// <summary>AC15: a caller who only reads customers gets the same refusal.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_AC15_RestrictedCaller_IsRefused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
        ItemNo: Code[20];
        UnknownNo: Code[20];
    begin
        // Issue #409 AC15 | Time: independent | Risk: effective native permissions, restored before assertions.
        LowerPermissions.SetOutsideO365Scope();
        Initialize();
        ItemNo := NewItemNo();
        UnknownNo := NewCode('NO');
        LowerRights(true);
        Response := Execute(SourceRequest(NewCode('PL'), 'Sales', 'Customer', UnknownNo, ItemNo), true);
        LowerPermissions.SetOutsideO365Scope();
        // The test library does not pass the session language on, so only the coded fields are compared.
        AssertCodedFields(Response, UnknownNo);
    end;

    /// <summary>AC16: a missing read right on Customer is a Business Central error, not an unknown number.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC16_NoReadPermission_IsNotUnknown()
    var
        Customer: Record Customer;
        Response: JsonObject;
        ErrorText: Text;
    begin
        // Issue #409 AC16 | Time: independent | Risk: explicit commits; owned fixture removed before assertions.
        CallWithoutCustomerRight(Response);
        Assert.AreEqual('BusinessCentralError', TextField(Response, 'code'), Format(Response));
        ErrorText := TextField(Response, 'error');
        Assert.IsTrue(ErrorText.Contains(Customer.TableCaption()) or ErrorText.Contains(Customer.TableName()), 'The error names the Customer table: ' + ErrorText);
    end;

    /// <summary>AC17: the Set help has an entry for the unknown source number.</summary>
    [Test]
    procedure Scenario_AC17_SetHelp_DescribesUnknownSource()
    var
        SetImpl: Codeunit "Price List Set Impl ori";
        Errors: JsonArray;
        Entry: JsonToken;
        Found: Boolean;
    begin
        // Issue #409 AC17 | Time: independent | Risk: None.
        SetImpl.GetErrors(Errors);
        foreach Entry in Errors do
            if TextField(Entry.AsObject(), 'code') = 'RecordNotFound' then
                if Format(Entry).Contains('sourceNo') then
                    Found := true;
        Assert.IsTrue(Found, 'A RecordNotFound entry names sourceNo.');
    end;

    /// <summary>AC18: the error of AC16 leaves no price list.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure Scenario_AC18_NoReadPermission_CreatesNoList()
    var
        Response: JsonObject;
        Exists: Boolean;
    begin
        // Issue #409 AC18 | Time: independent | Risk: explicit commits; owned fixture removed before assertions.
        Exists := CallWithoutCustomerRight(Response);
        Assert.AreEqual('Error', TextField(Response, 'status'), Format(Response));
        Assert.IsFalse(Exists, 'No price list header is created.');
    end;

    /// <summary>AC19: the stored number is accepted again after its customer is gone, as Business Central does.</summary>
    [Test]
    procedure Scenario_AC19_StoredSourceOfDeletedCustomer_IsAccepted()
    var
        Customer: Record Customer;
        CustomerNo: Code[20];
        ItemNo: Code[20];
        ListCode: Code[20];
    begin
        // Issue #409 AC19 | Time: independent | Risk: None.
        Initialize();
        ItemNo := NewItemNo();
        CustomerNo := NewCustomerNo();
        ListCode := CreateCustomerList(CustomerNo, ItemNo);
        Customer.Get(CustomerNo);
        // Without the trigger: Delete(true) also removes the price lists of the customer.
        Customer.Delete(false);
        AssertSuccess(Call(SourceRequest(ListCode, 'Sales', 'Customer', CustomerNo, ItemNo)));
        AssertSource(ListCode, "Price Source Type"::Customer, CustomerNo);
    end;

    local procedure Initialize()
    begin
        Library.Initialize();
        Library.EnableItemPrice();
        // The feature is one way (#392), so the tests never turn it on. One binding answers for it.
        if not PriceFeatureBound then
            PriceFeatureBound := BindSubscription(PriceFeature);
        PriceFeature.SetEnabled(true);
    end;

    /// <summary>Runs the request of AC01 in its own transaction without the read right on Customer; returns whether a list was left behind.</summary>
    local procedure CallWithoutCustomerRight(var Response: JsonObject) Exists: Boolean
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ItemNo: Code[20];
        ListCode: Code[20];
        OriginalDomain: Boolean;
    begin
        LowerPermissions.SetOutsideO365Scope();
        OriginalDomain := ItemPriceDomain();
        Initialize();
        ItemNo := NewItemNo();
        ListCode := NewCode('PL');
        LowerRights(false);
        Commit();
        Response := Execute(SourceRequest(ListCode, 'Sales', 'Customer', NewCode('NO'), ItemNo), false);
        LowerPermissions.SetOutsideO365Scope();
        Exists := RemoveFixture(ListCode, ItemNo, OriginalDomain);
    end;

    /// <summary>Gives the caller the rights to maintain price lists and proves them before the call.</summary>
    local procedure LowerRights(MayReadCustomer: Boolean)
    var
        Customer: Record Customer;
        FeatureStatus: Record "Feature Data Update Status";
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Price Prod User');
        LowerPermissions.AddPermissionSet('Inv Feature Status');
        if MayReadCustomer then
            LowerPermissions.AddPermissionSet('Inv Price Cust Read');
        Assert.IsTrue(FeatureStatus.ReadPermission(), 'The caller reads the feature status.');
        Assert.IsTrue(Header.WritePermission(), 'The caller maintains price list headers.');
        Assert.IsTrue(Line.WritePermission(), 'The caller maintains price list lines.');
        Assert.AreEqual(MayReadCustomer, Customer.ReadPermission(), 'The right to read customers.');
        Assert.IsFalse(Customer.WritePermission(), 'The caller cannot change customers.');
    end;

    local procedure ItemPriceDomain(): Boolean
    var
        Setup: Record "Inventory Setup ori";
    begin
        Setup.InsertIfNotExists();
        exit(Setup."Item Price");
    end;

    /// <summary>Removes the committed data of one test; returns whether the call left a price list.</summary>
    local procedure RemoveFixture(ListCode: Code[20]; ItemNo: Code[20]; OriginalDomain: Boolean) Exists: Boolean
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        Setup: Record "Inventory Setup ori";
    begin
        Exists := Header.Get(ListCode);
        Line.SetRange("Price List Code", ListCode);
        Line.DeleteAll(true);
        if Exists then
            Header.Delete(true);
        if Item.Get(ItemNo) then
            Item.Delete(true);
        Setup.Get('');
        Setup."Item Price" := OriginalDomain;
        Setup.Modify(true);
        Commit();
    end;

    local procedure NewCode(Prefix: Text): Code[20]
    begin
        exit(CopyStr(Prefix + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
    end;

    local procedure NewItemNo(): Code[20]
    var
        Item: Record Item;
    begin
        Inventory.CreateItem(Item);
        exit(Item."No.");
    end;

    local procedure NewCustomerNo(): Code[20]
    var
        Customer: Record Customer;
    begin
        Customer."No." := NewCode('C');
        Customer.Insert();
        exit(Customer."No.");
    end;

    local procedure CreateCustomerList(CustomerNo: Code[20]; ItemNo: Code[20]) ListCode: Code[20]
    begin
        ListCode := NewCode('PL');
        AssertSuccess(Call(SourceRequest(ListCode, 'Sales', 'Customer', CustomerNo, ItemNo)));
        AssertSource(ListCode, "Price Source Type"::Customer, CustomerNo);
    end;

    local procedure SourceRequest(ListCode: Code[20]; PriceType: Text; SourceType: Text; SourceNo: Text; ItemNo: Code[20]) Request: JsonObject
    begin
        Request := RequestOf(ListCode, PriceType, ItemNo, true);
        if SourceType <> '' then
            Request.Add('sourceType', SourceType);
        Request.Add('sourceNo', SourceNo);
    end;

    local procedure RequestOf(ListCode: Code[20]; PriceType: Text; ItemNo: Code[20]; WithPrice: Boolean) Request: JsonObject
    var
        Lines: JsonArray;
        LineRequest: JsonObject;
    begin
        LineRequest.Add('lineNo', 10000);
        LineRequest.Add('productNo', ItemNo);
        if WithPrice then
            LineRequest.Add('unitPrice', 10);
        Lines.Add(LineRequest);
        Request.Add('code', ListCode);
        Request.Add('priceType', PriceType);
        Request.Add('lines', Lines);
    end;

    local procedure SetLinePrice(Request: JsonObject; Price: Decimal)
    var
        LineToken: JsonToken;
        LinesToken: JsonToken;
    begin
        Request.Get('lines', LinesToken);
        LinesToken.AsArray().Get(0, LineToken);
        LineToken.AsObject().Replace('unitPrice', Price);
    end;

    local procedure Call(Request: JsonObject): JsonObject
    begin
        exit(CallInLanguage(Request, GlobalLanguage()));
    end;

    local procedure Execute(Request: JsonObject; OmitCommit: Boolean): JsonObject
    begin
        exit(Library.ExecuteType("Message Type ori"::"Price.List.Set", '', Request, OmitCommit));
    end;

    local procedure CallInLanguage(Request: JsonObject; LanguageId: Integer) Response: JsonObject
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

    /// <summary>The name of the type as Format gives it in one language.</summary>
    local procedure TypeName(SourceType: Enum "Price Source Type"; LanguageId: Integer) Name: Text
    var
        CurrentLanguage: Integer;
    begin
        CurrentLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Name := Format(SourceType);
        GlobalLanguage(CurrentLanguage);
    end;

    /// <summary>All stored values of the list and its lines, with their modification times.</summary>
    local procedure Snapshot(ListCode: Code[20]) Result: Text
    var
        Header: Record "Price List Header";
        Line: Record "Price List Line";
    begin
        Header.Get(ListCode);
        Result := Format(Header) + Format(Header.SystemModifiedAt, 0, 9);
        Line.SetRange("Price List Code", ListCode);
        Line.FindSet();
        repeat
            Result += '|' + Format(Line) + Format(Line.SystemModifiedAt, 0, 9);
        until Line.Next() = 0;
    end;

    local procedure AssertSource(ListCode: Code[20]; SourceType: Enum "Price Source Type"; SourceNo: Code[20])
    var
        Header: Record "Price List Header";
    begin
        Header.Get(ListCode);
        Assert.AreEqual(SourceType, Header."Source Type", 'The source type of the list.');
        Assert.AreEqual(SourceNo, Header."Source No.", 'The source number of the list.');
    end;

    local procedure AssertSuccess(Response: JsonObject)
    begin
        Assert.AreEqual('Success', TextField(Response, 'status'), Format(Response));
    end;

    local procedure AssertRefusal(Response: JsonObject; UnknownNo: Code[20]; SourceType: Enum "Price Source Type")
    begin
        AssertTexts(Response, UnknownNo, Format(SourceType));
    end;

    local procedure AssertTexts(Response: JsonObject; UnknownNo: Code[20]; SourceTypeName: Text)
    var
        ErrorText: Text;
        NextStep: Text;
    begin
        AssertCodedFields(Response, UnknownNo);
        ErrorText := TextField(Response, 'error');
        Assert.IsTrue(ErrorText.Contains(SourceTypeName + ' ' + UnknownNo), 'The text names the type and the number: ' + ErrorText);
        NextStep := TextField(Response, 'nextStep');
        Assert.IsTrue(NextStep.Contains(SourceTypeName), 'The next step names the type: ' + NextStep);
        Assert.IsTrue(NextStep.Contains('sourceNo'), 'The next step names the parameter: ' + NextStep);
    end;

    local procedure AssertCodedFields(Response: JsonObject; UnknownNo: Code[20])
    begin
        Assert.AreEqual('Error', TextField(Response, 'status'), Format(Response));
        Assert.AreEqual('RecordNotFound', TextField(Response, 'code'), Format(Response));
        Assert.AreEqual('sourceNo', TextField(Response, 'parameter'), Format(Response));
        Assert.AreEqual(UnknownNo, TextField(Response, 'received'), Format(Response));
    end;

    local procedure TextField(Response: JsonObject; ParameterName: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(ParameterName, Token), 'The response must include ' + ParameterName);
        exit(Token.AsValue().AsText());
    end;
}
